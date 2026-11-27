import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'api/driver_service.dart';
import 'api/http_client.dart';
import 'api_client.dart';
import '../contracts/trip_status.dart';
import '../core/direccion_corta.dart';
import 'logger_service.dart';

// En release (AOT) el servicio nativo llama a [onStart] por reflexión: la
// clase también debe estar anotada o el isolate no arranca y Android cierra
// la app (ForegroundServiceDidNotStartInTimeException).
@pragma('vm:entry-point')
class BackgroundLocationService {
  static final BackgroundLocationService instance = BackgroundLocationService._();
  BackgroundLocationService._();

  bool _isRunning = false;

  Future<void> initialize() async {
    try {
      final service = FlutterBackgroundService();

      await service.configure(
        iosConfiguration: IosConfiguration(
          autoStart: false,
          onForeground: onStart,
          onBackground: onIosBackground,
        ),
        androidConfiguration: AndroidConfiguration(
          onStart: onStart,
          autoStart: false,
          // Sólo arranca cuando el conductor se conecta con la app abierta:
          // tras reiniciar el teléfono no hay permiso para iniciarlo.
          autoStartOnBoot: false,
          isForegroundMode: true,
          notificationChannelId: 'location_service',
          initialNotificationTitle: 'Central GV',
          initialNotificationContent: 'Enviando ubicaci\u00f3n en segundo plano',
          foregroundServiceNotificationId: 888,
          // Android 14+ exige el tipo del servicio en primer plano (debe
          // coincidir con android:foregroundServiceType del manifiesto).
          foregroundServiceTypes: [AndroidForegroundType.location],
        ),
      );
    } catch (e) {
      LoggerService.instance.error('BackgroundLocationService.initialize error', e);
    }
  }

  /// Punto de entrada del isolate del servicio en segundo plano. Este isolate
  /// NO comparte memoria con la app: hay que registrar los plugins y cargar la
  /// sesión desde SharedPreferences. Nunca renueva tokens (los refresh tokens
  /// son de un solo uso y los rota el isolate principal): ante 401 HttpClient
  /// relee los tokens y reintenta una vez.
  @pragma('vm:entry-point')
  static Future<void> onStart(ServiceInstance service) async {
    DartPluginRegistrant.ensureInitialized();
    HttpClient.isBackgroundIsolate = true;
    try {
      await ApiClient.instance.init();
    } catch (e) {
      LoggerService.instance.error('BackgroundLocationService: ApiClient init error', e);
    }

    Timer? timer;
    service.on('stopService').listen((_) {
      timer?.cancel();
      service.stopSelf();
    });

    if (service is AndroidServiceInstance) {
      service.on('setForegroundText').listen((event) {
        final title = event?['title']?.toString() ?? 'Central GV';
        final content = event?['content']?.toString() ??
            'Enviando ubicación en segundo plano';
        service.setForegroundNotificationInfo(title: title, content: content);
      });
    }

    var busy = false;
    timer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (busy) return;
      busy = true;
      try {
        if (ApiClient.instance.token == null) {
          // El usuario pudo iniciar sesión (o renovar) en la app principal.
          await ApiClient.instance.reloadTokens();
          if (ApiClient.instance.token == null) return;
        }
        final pos = await Geolocator.getCurrentPosition(
          // Con límite: sin señal GPS la llamada nunca terminaría.
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
        );
        await DriverService.updateLocation(pos.latitude, pos.longitude);
      } on ApiException catch (e) {
        if (e.code == 'CUENTA_SUSPENDIDA') {
          LoggerService.instance.warning('BackgroundLocationService: cuenta suspendida, deteniendo');
          timer?.cancel();
          service.stopSelf();
        } else {
          LoggerService.instance.error('BackgroundLocationService.onStart api error', e);
        }
      } catch (e) {
        LoggerService.instance.error('BackgroundLocationService.onStart location error', e);
      } finally {
        busy = false;
      }
    });
  }

  @pragma('vm:entry-point')
  static Future<bool> onIosBackground(ServiceInstance service) async {
    return true;
  }

  /// Inicia el servicio sólo con la app en pantalla: Android 14+ no permite
  /// arrancar un servicio de ubicación desde segundo plano sin el permiso
  /// "todo el tiempo" y, si se intenta, cierra la app.
  Future<void> start() async {
    if (_isRunning) return;
    final estado = WidgetsBinding.instance.lifecycleState;
    if (estado == AppLifecycleState.paused || estado == AppLifecycleState.hidden) {
      LoggerService.instance.warning('BackgroundLocationService: app en segundo plano, no se inicia el servicio');
      return;
    }
    _isRunning = true;
    try {
      final service = FlutterBackgroundService();
      await service.startService();
    } catch (e) {
      _isRunning = false;
      LoggerService.instance.error('BackgroundLocationService.start error', e);
    }
  }

  /// Detiene el servicio (y con él la alarma "watchdog" del plugin) al
  /// desconectarse o cerrar sesión: sin esto seguía enviando ubicación.
  Future<void> stop() async {
    _isRunning = false;
    try {
      final service = FlutterBackgroundService();
      service.invoke('stopService');
    } catch (e) {
      LoggerService.instance.error('BackgroundLocationService.stop error', e);
    }
  }

  String? _ultimoTexto;

  /// Actualiza la notificación fija según el estado del conductor. Sin texto
  /// (desconectado) no hace nada; repetir el mismo texto tampoco.
  Future<void> actualizarNotificacion(EstadoConductor estado, {String? direccion}) async {
    final t = textoNotificacion(estado, direccion: direccion);
    if (t == null || t.contenido == _ultimoTexto) return;
    _ultimoTexto = t.contenido;
    try {
      FlutterBackgroundService().invoke('setForegroundText', {'title': t.titulo, 'content': t.contenido});
    } catch (e) {
      LoggerService.instance.error('BackgroundLocationService.actualizarNotificacion error', e);
    }
  }
}

enum EstadoConductor { enLinea, viajeTerminado, vaARecoger, llevandoCarga, entregaEnviada, enRevision, desconectado }

/// Estado del conductor a partir del estado del viaje (null = sin viaje).
EstadoConductor estadoConductorDe(String? estadoViaje) {
  switch (estadoViaje) {
    case TripStatus.aceptado:
    case TripStatus.enCamino:
    case TripStatus.llegada:
      return EstadoConductor.vaARecoger;
    case TripStatus.enCurso:
    case TripStatus.sos:
      return EstadoConductor.llevandoCarga;
    case TripStatus.pendienteConfirmacion:
    case TripStatus.esperaConfirmacion:
    case TripStatus.entregado:
      return EstadoConductor.entregaEnviada;
    case TripStatus.cierreEnRevision:
    case TripStatus.disputa:
    case TripStatus.enDisputa:
      return EstadoConductor.enRevision;
    case TripStatus.finalizado:
      return EstadoConductor.viajeTerminado;
    default:
      return EstadoConductor.enLinea;
  }
}

({String titulo, String contenido})? textoNotificacion(EstadoConductor e, {String? direccion}) {
  final d = (direccion == null || direccion.trim().isEmpty) ? null : direccionCorta(direccion);
  switch (e) {
    case EstadoConductor.enLinea:
      return (titulo: 'Central GV', contenido: 'En línea');
    case EstadoConductor.viajeTerminado:
      return (titulo: 'Central GV', contenido: 'Pedido terminado');
    case EstadoConductor.vaARecoger:
      return (titulo: 'Vas a recoger la carga', contenido: d ?? 'Vas a recoger la carga');
    case EstadoConductor.llevandoCarga:
      return (titulo: 'Llevando la carga', contenido: d ?? 'Llevando la carga');
    case EstadoConductor.entregaEnviada:
      return (titulo: 'Central GV', contenido: 'Entrega enviada');
    case EstadoConductor.enRevision:
      return (titulo: 'Central GV', contenido: 'Pedido en revisión');
    case EstadoConductor.desconectado:
      return null;
  }
}
