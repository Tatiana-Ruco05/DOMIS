import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../contracts/solicitud.dart' show idDeViaje;
import '../../contracts/trip_status.dart';
import '../shared/chat_disputa.dart' show BurbujaChatDisputa;
import '../../contracts/socket_events.dart';
import '../../widgets/carga_express_bottom_nav.dart';
import '../../widgets/solicitud_viaje_sheet.dart';
import '../../models/trip.dart';
import '../../services/api_client.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../../services/cache_service.dart';
import '../../services/notification_service.dart';
import '../../services/socket_service_client.dart';
import '../../services/driver_location_service.dart';
import '../../services/background_location_service.dart';
import '../../services/solicitudes_disponibles_service.dart';
import '../../services/api/driver_service.dart';
import '../../services/map_config.dart';
import '../../services/reactivacion_conductor.dart';
import 'trip_in_progress_screen.dart';
import 'earnings_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'documents_screen.dart';
import 'trip_history_screen.dart';
import 'solicitudes_disponibles_screen.dart';
import 'solicitudes_disponibles_section.dart';
import 'aviso_cuenta_pago.dart';
import 'celebracion.dart';
import '../shared/tickets/nuevo_ticket_screen.dart';
import '../shared/ui_compartida.dart' show TarjetaBlanca, ColoresApp, ChipEstado, cifrasTabulares;
import '../shared/cuenta_no_activa_dialog.dart' show CuentaNoActivaDialog;
import '../shared/accesos_perfil.dart' show avisarSinContactoEmergencia, esSinContactoEmergencia;
import '../shared/tutorial_inicio.dart';
import '../shared/aviso_viaje_cancelado.dart';
import '../../core/formato_dinero.dart';
import '../../core/modo_domicilios.dart';
import 'mi_cuota_screen.dart';
import '../../widgets/vehiculo_mapa.dart' show VehiculoMapa, nombreVehiculoSiHay, tipoVehiculoMapaDe;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _bottomIndex = 0;
  bool _online = true;
  bool _statusLoading = false;
  Map<String, dynamic>? _activeTrip;
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _stats;
  Timer? _uiTimer;
  Timer? _activeTripPollTimer;

  StreamSubscription<Map<String, dynamic>>? _socketSub;
  StreamSubscription<List<SolicitudDisponible>>? _solicitudesSub;
  StreamSubscription<Map<String, dynamic>>? _pagoSuspendidoSub;
  StreamSubscription<Map<String, dynamic>>? _pagoConfirmadoSub;
  StreamSubscription<Map<String, dynamic>>? _pagoRechazadoSub;

  /// GET /api/payment/debt: deuda de comisión y `estadoCuenta`.
  Map<String, dynamic>? _deuda;
  EstadoPagoConductor get _estadoPago => estadoPagoConductor(_deuda);
  /// Central GV: GET /api/drivers/mi-cuota (cuota fija del periodo).
  Map<String, dynamic>? _cuota;

  /// La deuda pasó a "al día" en esta pantalla: el aviso sigue en su sitio
  /// para que se desvanezca y muestre "Al día" (ver `TransicionAlDia`).
  bool _pagoAlDia = false;

  void _ponerDeuda(Map<String, dynamic>? nueva) {
    final antes = _estadoPago;
    _deuda = nueva;
    if (antes != EstadoPagoConductor.alDia && _deuda != null) {
      _pagoAlDia = _estadoPago == EstadoPagoConductor.alDia;
    }
  }

  /// Viaje que ocupa al conductor. `pendiente_confirmacion` sólo espera la
  /// confirmación del cliente (el backend no lo cuenta como ocupado): puede
  /// conectarse y tomar otro viaje mientras tanto.
  bool get _viajeOcupa => _activeTrip != null && TripStatus.ocupaConductor(_activeTrip!['estado']?.toString());

  /// Cuenta atrás tras terminar un viaje ("Te reactivamos en N s"). Un solo
  /// Timer: el socket y el sondeo pueden avisar a la vez y reactiva una vez.
  late final ReactivacionConductor _reactivacion =
      ReactivacionConductor(alReactivar: _reanudarBusqueda, alCambiar: (r) {
    if (mounted) setState(() => _reactivarEn = r);
  });
  int? _reactivarEn;
  bool _listoParaServicios = false;
  int _segundosReactivacion = 10;

  /// Ocupado → libre: arranca la cuenta atrás (solo si sigue conectado).
  void _alLiberarse(bool ocupabaAntes) {
    if (ocupabaAntes && !_viajeOcupa && _online) {
      _reactivacion.iniciar(_segundosReactivacion);
      unawaited(BackgroundLocationService.instance.actualizarNotificacion(EstadoConductor.viajeTerminado));
    }
  }

  /// Recarga viaje, solicitudes y GPS. Lo llaman el fin de la cuenta atrás,
  /// "Reactivar ahora", volver de la pantalla del viaje y `resumed`.
  Future<void> _reanudarBusqueda() async {
    if (!mounted) return;
    await _fetchActiveTrip();
    if (!mounted) return;
    _actualizarSolicitudes();
    if (_online && !_viajeOcupa && !_estadoPago.bloqueaConexion) {
      unawaited(DriverLocationService.instance.start());
      unawaited(BackgroundLocationService.instance.actualizarNotificacion(EstadoConductor.enLinea));
      setState(() => _listoParaServicios = true);
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) setState(() => _listoParaServicios = false);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_viajeOcupa) unawaited(_reanudarBusqueda());
  }

  /// Solicitudes por las que ya salió el aviso emergente (visto o ignorado):
  /// no se repite, pero la solicitud sigue en "Solicitudes disponibles".
  // id -> precio con el que se avisó: si el cliente lo sube, se avisa de nuevo.
  final Map<String, num?> _avisadasTripIds = {};
  StreamSubscription<Map<String, dynamic>>? _precioSub;
  final Map<String, num> _subieron = {};
  Timer? _subieronTimer;
  final Set<String> _activeBannerIds = {};

  /// Cuántas solicitudes mostrar en el inicio; el resto en la pantalla propia.
  static const int _maxSolicitudesInicio = 5;


  /// La celebración espera a que cierre el tutorial (no se apilan diálogos).
  Future<void>? _tutorial;

  Future<void> _celebrar() async {
    await _tutorial;
    if (!mounted) return;
    await celebrarSiToca(context,
        userId: _profile?['id'], estado: _verificacionEstado, nombre: _profile?['nombre'] as String?);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ApiClient.instance.getConfigConductor().then((c) {
      final s = c['segundosReactivacion'];
      if (s is num) _segundosReactivacion = s.toInt();
    }).catchError((_) {});
    _fetchData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tutorial = mostrarTutorialSiToca(context, claveTutorialConductor, pasosTutorialConductor);
    });

    // Respaldo sin socket: si el cliente aceptó la oferta y el evento no
    // llegó (socket caído), esto detecta el viaje aceptado igual. Sigue
    // sondeando aunque ya haya uno activo, para que la tarjeta del inicio no
    // se quede congelada cuando el viaje avanza o termina.
    _activeTripPollTimer = Timer.periodic(const Duration(seconds: 20), (_) => _pollActiveTrip());

    _socketSub = NotificationService.instance.onNotification.listen((event) async {
      final tipo = event['__event'] as String?;
      if (tipo == 'trip:nearby') {
        // Entra a la lista de inmediato (el sondeo completa los datos) y,
        // si el conductor está libre, sale el aviso emergente.
        SolicitudesDisponiblesService.instance.ingresarAvisoSocket(event);
        final tripId = idDeViaje(event);
        if (!_viajeOcupa && tripId != null && !_avisadasTripIds.containsKey(tripId)) {
          _showNewTripBanner(event);
        }
      } else if (event['tipo'] == 'cuenta_aprobada') {
        unawaited(_revisarAprobacion());
      } else if (event['tipo'] == 'desconexion_automatica') {
        // El servidor nos desconectó por falta de señal: reflejarlo y parar el latido.
        DriverLocationService.instance.stop();
        _reactivacion.cancelar();
        if (mounted) setState(() => _online = false);
        _actualizarSolicitudes();
      } else if (tipo == 'trip:accepted') {
        SolicitudesDisponiblesService.instance.quitar(event['tripId'] ?? event['id']);
        await _fetchActiveTrip();
        if (_activeTrip != null) {
          CacheService.instance.cacheActiveTrip(_activeTrip!);
          _redirectToActiveTrip();
        }
      } else if (tipo == SocketEvents.tripStatusChanged) {
        final estado = event['estado'] as String?;
        if (estado == TripStatus.esperaConfirmacion || estado == TripStatus.finalizado || estado == TripStatus.cancelado) {
          final previo = _activeTrip?['_id'] ?? _activeTrip?['id'];
          final ocupaba = _viajeOcupa;
          if (mounted) setState(() => _activeTrip = null);
          _alLiberarse(ocupaba);
          if (estado == TripStatus.cancelado) unawaited(_explicarSalida(previo ?? event['viajeId']));
        } else {
          _fetchActiveTrip();
        }
      }
    });

    // Sondeo de respaldo (sin socket): aviso emergente sólo por la primera
    // solicitud nueva sin oferta propia; todas quedan en la lista.
    _solicitudesSub = SolicitudesDisponiblesService.instance.cambios.listen((lista) {
      if (_viajeOcupa) return;
      // Con oferta propia el conductor ya la conoce: sin aviso (tampoco si
      // luego el cliente la rechaza; la tarjeta lo indica).
      for (final s in lista.where((s) => s.tieneOferta)) {
        _avisadasTripIds.putIfAbsent(s.id, () => null);
      }
      final nuevas = lista.where((s) => !_avisadasTripIds.containsKey(s.id)).toList();
      if (nuevas.isEmpty) return;
      for (final s in nuevas) {
        _avisadasTripIds[s.id] = null;
      }
      _showNewTripBanner(nuevas.first.viaje);
    });

    // Suspensión por deuda de comisión: el backend ya lo desconectó.
    _precioSub = SocketServiceClient.instance.onPrecioActualizado.listen(_alSubirPrecio);
    _pagoSuspendidoSub = SocketServiceClient.instance.onAccountPaymentSuspended.listen((data) {
      _aplicarBloqueoPago(data);
      _avisarBloqueoPago(data['message']?.toString() ??
          'Tu cuenta fue suspendida por pago pendiente. Sube el comprobante para reactivarla.');
    });
    _pagoConfirmadoSub = SocketServiceClient.instance.onPaymentConfirmed.listen((data) {
      if (!mounted) return;
      // Puede quedar saldo (viajes terminados durante la revisión): la cuenta
      // queda activa y el aviso de deuda sigue con lo que falta.
      setState(() => _ponerDeuda(deudaTrasPagoConfirmado(_deuda, data)));
      unawaited(_cargarDeuda());
      _snack(mensajePagoConfirmado(data));
    });
    _pagoRechazadoSub = SocketServiceClient.instance.onPaymentRejected.listen((data) {
      if (!mounted) return;
      // El backend devuelve la cuenta a suspension_por_pago.
      setState(() => _deuda = {...?_deuda, 'estadoCuenta': 'suspension_por_pago'});
      unawaited(_cargarDeuda());
      _avisarBloqueoPago(data['message']?.toString() ??
          'Tu comprobante no fue válido. Sube un nuevo comprobante de pago.');
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reactivacion.cancelar();
    _socketSub?.cancel();
    _solicitudesSub?.cancel();
    _precioSub?.cancel();
    _subieronTimer?.cancel();
    _pagoSuspendidoSub?.cancel();
    _pagoConfirmadoSub?.cancel();
    _pagoRechazadoSub?.cancel();
    _uiTimer?.cancel();
    _activeTripPollTimer?.cancel();
    // El inicio es la raíz del conductor: sin él no hay quién muestre la lista.
    SolicitudesDisponiblesService.instance.detener();
    super.dispose();
  }

  /// Conectado, libre y sin bloqueo de pago: la lista de solicitudes se
  /// mantiene viva aunque el GPS aún no responda (el backend usa la última
  /// ubicación guardada). En cualquier otro caso se detiene.
  void _actualizarSolicitudes() {
    if (_online && !_viajeOcupa && !_estadoPago.bloqueaConexion) {
      SolicitudesDisponiblesService.instance.iniciar();
    } else {
      SolicitudesDisponiblesService.instance.detener();
    }
  }

  Future<void> _fetchData() async {
    await _fetchProfileFirst();
    final cachedTrip = CacheService.instance.getCachedActiveTrip();
    if (cachedTrip != null) {
      final estado = cachedTrip['estado'] as String?;
      // `pendiente_confirmacion` en caché no basta: el backend puede tener ya
      // un viaje activo nuevo (tiene prioridad) o haberlo cerrado.
      if (estado == TripStatus.aceptado || estado == TripStatus.enCamino || estado == TripStatus.llegada || estado == TripStatus.enCurso || estado == TripStatus.entregado || estado == TripStatus.esperaConfirmacion) {
        if (mounted) setState(() => _activeTrip = cachedTrip);
        _redirectToActiveTrip();
        return;
      }
    }
    await _fetchActiveTrip();
    if (_activeTrip != null) {
      CacheService.instance.cacheActiveTrip(_activeTrip!);
      _redirectToActiveTrip();
    }
    // Esperando la confirmación del cliente no impide conectarse.
    if (_viajeOcupa) return;
    if (_online) {
      final estado = _verificacionEstado;
      if (estado == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo verificar tu estado. Revisa tu conexión e intenta de nuevo.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 6),
            ),
          );
          setState(() => _online = false);
        }
        return;
      }
      if (estado != 'aprobado') {
        // Sin aprobación el backend no lo deja conectarse: el interruptor no
        // debe quedar en "Conectado" (valor inicial) sin haberlo pedido.
        if (mounted) setState(() => _online = false);
        return;
      }
      if (!mounted) return;
      if (_estadoPago.bloqueaConexion) {
        // Suspendido por pago o comprobante en revisión: el backend no lo deja
        // conectarse (el aviso del inicio explica qué hacer).
        DriverLocationService.instance.stop();
        setState(() => _online = false);
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      try {
        final r = await ApiClient.instance.setDriverStatus(true);
        DriverLocationService.instance.configurarIntervalo(r['senalIntervaloSeg']);
      } catch (e) {
        // El backend rechaza (403) si el conductor no está verificado o está
        // suspendido: no fingir que está en línea.
        DriverLocationService.instance.stop();
        if (mounted) setState(() => _online = false);
        if (e is ApiException && (e.code == codigoSuspensionPago || e.code == codigoDeudaSuperaTope)) {
          _aplicarBloqueoPago(e.data);
          _avisarBloqueoPago(e.message, code: e.code);
          return;
        }
        if (esSinContactoEmergencia(e)) {
          if (mounted) await avisarSinContactoEmergencia(context);
          return;
        }
        messenger.showSnackBar(SnackBar(
          content: Text(_errorMessage(e)),
          backgroundColor: Colors.orange,
        ));
        return;
      }
      _actualizarSolicitudes();
      if (!await DriverLocationService.instance.start()) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Permiso de ubicación denegado. Actívalo en Ajustes.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _redirectToActiveTrip() {
    if (!mounted) return;
    // Evitar apilar varias TripInProgressScreen: si ya hay otra pantalla
    // encima (p.ej. el propio viaje abierto), no volver a hacer push.
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ModalRoute.of(context);
      if (current != null && !current.isCurrent) return;
      _abrirViaje(_activeTrip);
    });
  }

  /// Abre la vista del viaje. Al volver de un viaje que sólo espera la
  /// confirmación del cliente, reanuda la búsqueda de viajes si está en
  /// línea (la vista del viaje pausa el GPS del inicio).
  Future<void> _abrirViaje(Map<String, dynamic>? viaje) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TripInProgressScreen(trip: viaje != null ? Trip.fromJson(viaje) : null)));
    if (!mounted) return;
    await _fetchActiveTrip();
    if (!mounted) return;
    unawaited(_loadStats()); // la calificación baja al cancelar
    // Equivale a didPopNext: al volver de la pantalla del viaje, reanuda.
    await _reanudarBusqueda();
  }

  /// Cuenta pendiente con la app abierta: al aprobarla (aviso o sondeo) se
  /// recarga el perfil y se celebra; celebrarSiToca lo hace una sola vez.
  Future<void> _revisarAprobacion() async {
    try {
      final profile = await ApiClient.instance.getProfile();
      if (!mounted) return;
      setState(() => _profile = profile);
      unawaited(_celebrar());
    } catch (_) {}
  }

  Future<void> _pollActiveTrip() async {
    final estado = _verificacionEstado;
    if (estado != null && estado != 'aprobado') unawaited(_revisarAprobacion());
    // Sólo redirige cuando el viaje activo aparece (transición libre→ocupado):
    // no debe interrumpir al conductor cada 20 s si ya está viendo otra
    // pestaña o volvió atrás a propósito.
    final estabaLibre = _activeTrip == null;
    await _fetchActiveTrip();
    if (estabaLibre && _activeTrip != null) {
      CacheService.instance.cacheActiveTrip(_activeTrip!);
      _redirectToActiveTrip();
    }
  }

  /// El viaje que tenía el conductor ya no está activo: si salió por
  /// cancelación o disputa se lo explica (una vez por viaje, ver helper).
  Future<void> _explicarSalida(dynamic id) async {
    if (id == null) return;
    try {
      final d = await ApiClient.instance.getTripDetail(id);
      final estado = d['estado'];
      if (estado == TripStatus.cancelado) {
        avisarViajeCancelado(
          viajeId: id,
          miRol: ApiClient.instance.rol,
          canceladoPor: d['canceladoPor']?.toString(),
          motivo: (d['motivoCancelacion'] ?? d['motivo'])?.toString(),
        );
      } else if (estado == TripStatus.disputa) {
        avisarViajeEnDisputa(viajeId: id);
      }
    } catch (_) {}
  }

  Future<void> _fetchActiveTrip() async {
    final previo = _activeTrip?['_id'] ?? _activeTrip?['id'];
    final ocupaba = _viajeOcupa;
    try {
      final trip = await ApiClient.instance.getActiveTrip();
      if (trip != null) {
        final estado = trip['estado'] as String?;
        if (TripStatus.ocupaConductor(estado) ||
            estado == TripStatus.esperaConfirmacion ||
            estado == TripStatus.pendienteConfirmacion ||
            estado == TripStatus.cierreEnRevision) {
          CacheService.instance.cacheActiveTrip(trip);
          if (mounted) setState(() => _activeTrip = trip);
          _alLiberarse(ocupaba);
          return;
        }
      }
      CacheService.instance.clearActiveTrip();
    } catch (_) {
      // Fallo de red: se conserva la caché y el último viaje conocido.
      return;
    }
    if (mounted) {
      setState(() => _activeTrip = null);
      _alLiberarse(ocupaba);
      unawaited(_explicarSalida(previo));
    }
  }

  Future<void> _fetchProfileFirst() async {
    try {
      final profile = await ApiClient.instance.getProfile();
      if (mounted) setState(() => _profile = profile);
      unawaited(_celebrar());
    } catch (e) {
      debugPrint('Error cargando perfil: $e');
    }
    await _cargarDeuda();
    if (kModoDomicilios) unawaited(_cargarCuota());
    unawaited(_loadStats());
    // Refresca el resumen cada minuto. La posición del mapa la refresca el
    // propio _DriverMiniMap (antes un setState() global cada 20 s reconstruía
    // toda la pantalla y recreaba el FlutterMap por su ValueKey).
    _uiTimer ??= Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted) return;
      unawaited(_loadStats());
    });
  }

  /// GET /api/payment/debt (permitido aunque la cuenta esté suspendida por
  /// pago). Si falla se conserva lo último conocido.
  Future<void> _cargarDeuda() async {
    try {
      final deuda = await ApiClient.instance.getDebt();
      if (mounted) setState(() => _ponerDeuda(deuda));
    } catch (e) {
      debugPrint('Error cargando deuda: $e');
    }
  }

  Future<void> _cargarCuota() async {
    try {
      final c = await ApiClient.instance.getMiCuota();
      if (mounted) setState(() => _cuota = c);
    } catch (e) {
      debugPrint('Error cargando cuota: $e');
    }
  }

  Future<void> _abrirMiCuota() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const MiCuotaScreen()));
    if (mounted) unawaited(_cargarCuota());
  }

  /// Cuenta suspendida por pago (403 CUENTA_SUSPENDIDA_POR_PAGO o socket
  /// `account:payment_suspended`): queda desconectado sin cerrar sesión.
  void _aplicarBloqueoPago(Map<String, dynamic>? data) {
    DriverLocationService.instance.stop();
    if (!mounted) return;
    setState(() {
      _online = false;
      _deuda = {
        ...?_deuda,
        'estadoCuenta': data?['estadoCuenta'] ?? 'suspension_por_pago',
        if (data?['montoDeuda'] != null) 'montoDeuda': data!['montoDeuda'],
        if (data?['deudaFechaLimite'] != null) 'deudaFechaLimite': data!['deudaFechaLimite'],
      };
    });
    unawaited(_cargarDeuda());
  }

  /// Aplica un cambio llegado por socket fuera del build en curso y
  /// garantiza que haya un frame (ver rastreo_screen._trasFrame).
  void _trasFrame(VoidCallback fn) {
    WidgetsBinding.instance.addPostFrameCallback((_) => fn());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _dialogoPagoAbierto = false;

  /// Bloqueo por pago (suspendida o comprobante en revisión) o por tope de
  /// deuda (`DEUDA_SUPERA_TOPE`): el mismo diálogo que ve el cliente, con el
  /// monto y acceso a Pagos (Ganancias).
  void _avisarBloqueoPago(String mensaje, {String? code}) {
    if (!mounted || _dialogoPagoAbierto) return;
    _dialogoPagoAbierto = true;
    _trasFrame(() {
      if (!mounted) {
        _dialogoPagoAbierto = false;
        return;
      }
      showDialog<void>(
        context: context,
        builder: (_) => CuentaNoActivaDialog(
          mensaje: mensaje,
          estadoCuenta: _deuda?['estadoCuenta']?.toString(),
          montoDeuda: _deuda?['montoDeuda'],
          code: code,
          onIrAPagos: _abrirPagos,
        ),
      ).whenComplete(() => _dialogoPagoAbierto = false);
    });
  }

  void _snack(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje)));
  }

  /// Ganancias: muestra la deuda y permite subir el comprobante de pago.
  Future<void> _abrirPagos() async {
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsScreen()));
    if (mounted) unawaited(_cargarDeuda());
  }

  Future<void> _loadStats() async {
    try {
      final stats = await DriverService.getTodayStats();
      if (mounted) setState(() => _stats = stats);
    } catch (_) {}
  }

  Future<void> _toggleStatus() async {
    if (_online) _reactivacion.cancelar(); // desconectarse cancela la cuenta atrás
    if (mounted) setState(() => _statusLoading = true);
    try {
      if (!_online) {
        // Verificar estado primero
        final estado = _verificacionEstado;
        if (estado == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cargando tu perfil... intenta en un momento'), backgroundColor: Colors.orange),
          );
          }
          return;
        }
        if (estado != 'aprobado') {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: const Text('Tu cuenta no está aprobada para recibir pedidos'),
              backgroundColor: Colors.orange,
              action: SnackBarAction(label: 'Documentos', textColor: Colors.white, onPressed: () => _navigate(10)),
            ));
          }
          return;
        }
        if (_estadoPago.bloqueaConexion) {
          _avisarBloqueoPago(_estadoPago == EstadoPagoConductor.enRevision
              ? 'Tu comprobante de pago está en revisión. Podrás conectarte cuando sea aprobado.'
              : 'Tu cuenta está suspendida por pago pendiente. Sube el comprobante para conectarte.');
          return;
        }
        // Intentar GPS primero
        final gpsOk = await DriverLocationService.instance.start();
        if (!gpsOk) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Permiso de ubicación denegado. Actívalo en Ajustes.'), backgroundColor: Colors.red),
          );
          }
          return; // NO marcar online si GPS falló
        }
        try {
          final r = await ApiClient.instance.setDriverStatus(true);
          DriverLocationService.instance.configurarIntervalo(r['senalIntervaloSeg']);
          unawaited(BackgroundLocationService.instance.actualizarNotificacion(EstadoConductor.enLinea));
        } catch (_) {
          // Revertir: el backend no nos marcó en línea (p.ej. 403 no verificado).
          DriverLocationService.instance.stop();
          if (mounted) setState(() => _online = false);
          rethrow;
        }
        if (mounted) setState(() => _online = true); // Solo aquí
        _actualizarSolicitudes();
      } else {
        // Primero el backend; si falla seguimos en línea (estado coherente).
        await ApiClient.instance.setDriverStatus(false);
        DriverLocationService.instance.stop();
        if (mounted) setState(() => _online = false);
      }
    } catch (e) {
      if (esSinContactoEmergencia(e)) {
        if (mounted) await avisarSinContactoEmergencia(context);
      } else if (e is ApiException && (e.code == codigoSuspensionPago || e.code == codigoDeudaSuperaTope)) {
        _aplicarBloqueoPago(e.data);
        _avisarBloqueoPago(e.message, code: e.code);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_errorMessage(e)), backgroundColor: Colors.orange),
        );
      }
    } finally {
      if (mounted) setState(() => _statusLoading = false);
    }
  }

  String _errorMessage(Object e) {
    if (e is ApiException) return e.message;
    return 'Error: ${e.toString().replaceFirst("Exception: ", "")}';
  }

  /// El cliente subió el precio: se alerta de nuevo. Con varias subidas
  /// seguidas sale una sola alerta, la del mejor precio, con "y N más".
  void _alSubirPrecio(Map<String, dynamic> e) {
    final id = (e['tripId'] ?? e['viajeId'])?.toString();
    final nuevo = e['precioNuevo'] is num ? e['precioNuevo'] as num : num.tryParse('${e['precioNuevo']}');
    if (id == null || nuevo == null || _viajeOcupa || !_online) return;
    _subieron[id] = nuevo;
    _subieronTimer?.cancel();
    _subieronTimer = Timer(const Duration(milliseconds: 800), () {
      final lista = _subieron.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      _subieron.clear();
      if (lista.isEmpty || !mounted) return;
      final mejor = lista.first;
      final otras = lista.length - 1;
      _activeBannerIds.remove(mejor.key);
      _showNewTripBanner(
        {'tripId': mejor.key, 'precioEstimado': mejor.value},
        etiqueta: 'Subió a ${formatearPesos(mejor.value)}${otras > 0 ? ' y $otras más' : ''}',
      );
    });
  }

  void _showNewTripBanner(Map<String, dynamic> event, {String? etiqueta}) {
    if (!mounted) return;
    // Payload mínimo por socket: {tripId, origen: string, precioEstimado, type}
    // Payload completo (polling cercanos): {id/_id, origen: {direccion,..}, precioEstimado, ...}
    final tripId = (event['tripId'] ?? event['id'] ?? event['_id'])?.toString();
    if (tripId == null || tripId.isEmpty) return;
    if (_activeBannerIds.contains(tripId)) return; // deduplicar
    _activeBannerIds.add(tripId);
    _avisadasTripIds[tripId] = (event['precioEstimado'] is num) ? event['precioEstimado'] as num : null;

    // "Ignorar" sólo cierra el aviso: la solicitud sigue en la lista mientras
    // el backend la tenga buscando conductor.
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SolicitudViajeSheet(
        tripId: tripId,
        etiqueta: etiqueta,
        resumen: event,
        conductorLat: DriverLocationService.instance.lastLat,
        conductorLng: DriverLocationService.instance.lastLng,
        onVer: () {
          if (mounted) abrirDetalleSolicitud(context, tripId);
        },
      ),
    ).whenComplete(() => _activeBannerIds.remove(tripId));
  }

  String? get _verificacionEstado {
    final conductor = _profile?['conductor'] as Map<String, dynamic>?;
    return conductor?['estadoVerificacion'] as String?;
  }

  String _statusLabel() {
    final estado = _verificacionEstado;
    if (estado == 'rechazado' || estado == 'pendiente') return 'Pendiente de verificaci\u00f3n';
    if (!_online) return 'Fuera de l\u00ednea';
    return 'En l\u00ednea';
  }

  Future<void> _navigate(int index) async {
    // Sin el menú lateral, Mis ofertas / Soporte / Ajustes viven en Perfil y
    // el chat se abre desde el viaje en curso.
    final routes = <int, Widget>{
      1: TripInProgressScreen(trip: _activeTrip != null ? Trip.fromJson(_activeTrip!) : null),
      4: const EarningsScreen(),
      6: const NotificationsScreen(),
      9: const ProfileScreen(),
      10: const DocumentsScreen(),
      11: const TripHistoryScreen(),
      14: const SolicitudesDisponiblesScreen(),
    };
    final route = routes[index];
    if (route != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => route));
      // Al volver (p. ej. de Ganancias tras pagar o de cancelar un viaje),
      // la deuda y la calificación pueden haber cambiado.
      if (mounted) {
        unawaited(_cargarDeuda());
        unawaited(_loadStats());
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Próximamente disponible'), duration: Duration(seconds: 2)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      floatingActionButton: const BurbujaChatDisputa(),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _buildHomeContent(),
          ),
        ],
      ),
      bottomNavigationBar: CargaExpressBottomNav(
        currentIndex: _bottomIndex,
        conPunto: {if (_estadoPago == EstadoPagoConductor.conDeuda) 2},
        items: [
          (icon: Icons.home_rounded, label: 'Inicio', onTap: () {
            setState(() => _bottomIndex = 0);
          }),
          (icon: Icons.receipt_long_rounded, label: 'Pedidos', onTap: () {
            _navigate(11);
          }),
          (icon: Icons.bar_chart_rounded, label: 'Ingresos', onTap: () {
            _navigate(4);
          }),
          (icon: Icons.person_rounded, label: 'Perfil', onTap: () {
            _navigate(9);
          }),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final nombre = (_profile?['nombre'] as String?)?.trim();
    final saludo = (nombre == null || nombre.isEmpty) ? 'Hola, repartidor' : 'Hola, ${nombre.split(' ').first}';
    final conductor = _profile?['conductor'] as Map<String, dynamic>?;
    final vehiculo = [nombreVehiculoSiHay(conductor?['tipoVehiculo']), conductor?['placa']]
        .map((v) => (v as String?)?.trim() ?? '')
        .where((v) => v.isNotEmpty)
        .join(' · ');
    final netaHoy = _num(_stats?['netaHoy']);
    final viajesHoy = _num(_stats?['viajesHoy'])?.toInt() ?? 0;
    return Material(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: ColoresApp.azulOscuro,
                    child: Text(
                      _initials(nombre),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(saludo,
                            style: const TextStyle(color: ColoresApp.textoOscuro, fontSize: 17, fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis),
                        Text(vehiculo.isEmpty ? _statusLabel() : vehiculo,
                            style: const TextStyle(color: ColoresApp.textoSecundario, fontSize: 13),
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  if (_activeTrip != null)
                    Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: ColoresApp.verde.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('Pedido activo',
                          style: TextStyle(color: ColoresApp.verde, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ValueListenableBuilder<int>(
                    valueListenable: NotificationService.instance.unread,
                    builder: (_, sinLeer, __) => _iconoNotificaciones(sinLeer),
                  ),
                ],
              ),
              if (netaHoy != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: ColoresApp.azulTenue, borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      'Hoy: ${_money(netaHoy)} · $viajesHoy ${viajesHoy == 1 ? 'pedido' : 'pedidos'}',
                      style: const TextStyle(
                          color: ColoresApp.azulOscuro, fontSize: 13, fontWeight: FontWeight.w700, fontFeatures: cifrasTabulares),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _buildOnlineToggle(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconoNotificaciones(int sinLeer) {
    return Stack(
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded, color: ColoresApp.textoOscuro, size: 24),
          onPressed: () => _navigate(6),
        ),
        if (sinLeer > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: ColoresApp.rojo, shape: BoxShape.circle),
              child: Text(sinLeer > 9 ? '9+' : '$sinLeer',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
      ],
    );
  }

  Widget _buildOnlineToggle() {
    // Con la cuenta suspendida por pago no se puede conectar (sí desconectar).
    final bloqueado = !_online && _estadoPago.bloqueaConexion;
    final subtitulo = _online
        ? 'Recibiendo solicitudes cercanas'
        : bloqueado
            ? (_estadoPago == EstadoPagoConductor.enRevision
                ? 'Pago en revisión: aún no puedes conectarte'
                : 'Suspendido por pago: paga para conectarte')
            : 'No recibirás solicitudes';
    return TarjetaBlanca(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      radio: 14,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _online ? ColoresApp.verde : ColoresApp.chevron,
              boxShadow: _online ? [BoxShadow(color: ColoresApp.verde.withValues(alpha: 0.5), blurRadius: 8)] : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_online ? 'Conectado' : 'Desconectado',
                    style: const TextStyle(color: ColoresApp.textoOscuro, fontSize: 15, fontWeight: FontWeight.w700)),
                Text(subtitulo,
                    key: const Key('subtitulo_conexion'),
                    style: const TextStyle(color: ColoresApp.textoSecundario, fontSize: 12)),
              ],
            ),
          ),
          if (_statusLoading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: ColoresApp.azul, strokeWidth: 2)),
            )
          else
            Switch(
              value: _online,
              onChanged: bloqueado ? null : (_) => _toggleStatus(),
              activeThumbColor: Colors.white,
              activeTrackColor: ColoresApp.verde,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: ColoresApp.borde,
            ),
        ],
      ),
    );
  }

  Widget _buildActiveTripCard({EdgeInsets margen = const EdgeInsets.all(16)}) {
    final t = _activeTrip!;
    final origen = t['origen'] as Map<String, dynamic>?;
    final destino = t['destino'] as Map<String, dynamic>?;
    final cliente = t['cliente'] as Map<String, dynamic>?;
    final nombre = cliente?['nombre'] as String? ?? 'Cliente';
    final estado = t['estado'] as String? ?? '';
    String estadoLabel;
    switch (estado) {
      case TripStatus.aceptado: estadoLabel = 'Aceptado'; break;
      case TripStatus.enCamino: estadoLabel = 'En camino'; break;
      case TripStatus.llegada: estadoLabel = 'Llegada al origen'; break;
      case TripStatus.enCurso: estadoLabel = 'En curso'; break;
      case TripStatus.entregado: estadoLabel = 'Entregado'; break;
      case TripStatus.esperaConfirmacion: estadoLabel = 'Esperando confirmación'; break;
      case TripStatus.pendienteConfirmacion: estadoLabel = 'Esperando confirmación del cliente'; break;
      case TripStatus.reservado: estadoLabel = 'Reservado'; break;
      default: estadoLabel = 'Activo';
    }

    return Padding(
      padding: margen,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [ColoresApp.azulOscuro, ColoresApp.azul]),
              borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Flexible(child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: ColoresApp.verde.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.trip_origin, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Flexible(child: Text(estadoLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))),
                    ]),
                  )),
                  const SizedBox(width: 8),
                  Text('ID: ${t['id']}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  const Icon(Icons.person, color: Colors.white70, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 16),
                _buildRouteRow(Icons.circle_outlined, 'Recoger', origen?['direccion'] as String? ?? ''),
                const SizedBox(height: 10),
                _buildRouteRow(Icons.location_on_outlined, 'Entregar', destino?['direccion'] as String? ?? ''),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity, height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => _abrirViaje(t),
                    icon: const Icon(Icons.map_rounded, size: 22),
                    label: const Text('Ver pedido en el mapa', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ColoresApp.azulOscuro,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteRow(IconData icon, String label, String address) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 16, color: Colors.white60),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          Text(address, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
        ]),
      ),
    ]);
  }

  /// Orden del inicio: viaje pendiente de confirmación (si lo hay) → UN solo
  /// aviso → solicitudes disponibles → resumen del día → mapa plegable.
  /// "Documentos", "Mis viajes", etc. viven en el menú lateral, el perfil y
  /// la barra inferior (antes había una fila de "Accesos rápidos" repetida).
  Widget _buildHomeContent() {
    if (_viajeOcupa) {
      return _buildActiveTripCard();
    }
    final aviso = _avisoPrincipal();
    final conductor = _profile?['conductor'] as Map<String, dynamic>?;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Viaje que espera la confirmación del cliente: visible sin
          // bloquear el resto del inicio.
          if (_activeTrip != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _buildActiveTripCard(margen: EdgeInsets.zero),
            ),
          if (_reactivarEn != null || _listoParaServicios) _bannerReactivacion(),
          if (aviso != null) aviso,
          if (conductor != null && _verificacionEstado != 'aprobado')
            _PanelVerificacion(key: const Key('panel_verificacion'), conductor: conductor, onTap: () => _navigate(10)),
          SolicitudesDisponiblesSection(
            online: _online,
            cargandoConexion: _statusLoading,
            onConectar: _toggleStatus,
            maximo: _maxSolicitudesInicio,
            onVerTodas: () => _navigate(14),
          ),
          const SizedBox(height: 16),
          _buildStatsRow(),
          const SizedBox(height: 12),
          _MapaPlegable(online: _online, tipoVehiculo: conductor?['tipoVehiculo']?.toString()),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _bannerReactivacion() {
    final contando = _reactivarEn != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TarjetaBlanca(
        child: Row(children: [
          Icon(contando ? Icons.timer_outlined : Icons.check_circle, color: contando ? ColoresApp.azul : ColoresApp.verde),
          const SizedBox(width: 10),
          Expanded(child: Text(contando ? 'Te reactivamos en $_reactivarEn s' : 'Listo para nuevos servicios')),
          if (contando) TextButton(onPressed: _reactivacion.ahora, child: const Text('Reactivar ahora')),
        ]),
      ),
    );
  }

  /// Si hay varios motivos de aviso se muestra sólo el más importante:
  /// 1. bloqueo por pago (suspendida o comprobante en revisión),
  /// 2. registro de conductor incompleto (sólo con el perfil ya cargado:
  ///    mientras carga no se sabe y antes salía "Completa tu registro"),
  /// 3. verificación pendiente o rechazada,
  /// 4. deuda de comisión sin bloqueo.
  Widget? _avisoPrincipal() {
    final pago = _estadoPago;
    if (pago.bloqueaConexion) {
      // "¿Ya pagaste? Escríbele a soporte": ticket de pagos con el asunto listo.
      return AvisoCuentaPago(
        deuda: _deuda,
        onAbrirPagos: _abrirPagos,
        onSoporte: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const NuevoTicketScreen(
              categoriaInicial: 'pago',
              asuntoInicial: 'Ya pagué y mi cuenta sigue suspendida',
            ),
          ),
        ),
      );
    }
    final perfilCargado = _profile != null;
    if (perfilCargado && _profile!['conductor'] == null) {
      return _AvisoRegistro(
        key: const Key('aviso_registro_incompleto'),
        icono: Icons.person_add_alt_1,
        color: ColoresApp.azul,
        titulo: 'Completa tu registro como repartidor',
        detalle: 'Sube tus documentos para empezar a recibir pedidos.',
        onTap: () => _navigate(10),
      );
    }
    final estado = _verificacionEstado;
    if (estado == 'rechazado' || estado == 'pendiente') {
      // Registro a medias (foto del conductor o del vehículo sin subir):
      // se le pide retomarlo antes que esperar la verificación.
      final conductor = _profile!['conductor'] as Map<String, dynamic>?;
      final faltaFoto = fotoDocumento(conductor, 'foto_conductor') == null
          ? 'del repartidor'
          : fotoDocumento(conductor, 'foto_vehiculo') == null
              ? 'de la moto'
              : null;
      if (estado == 'pendiente' && faltaFoto != null) {
        return _AvisoRegistro(
          key: const Key('aviso_verificacion'),
          icono: Icons.person_add_alt_1,
          color: ColoresApp.azul,
          titulo: 'Continúa tu registro',
          detalle: 'Te falta la foto $faltaFoto. Súbela en Documentación.',
          onTap: () => _navigate(10),
        );
      }
      return _AvisoRegistro(
        key: const Key('aviso_verificacion'),
        icono: Icons.verified_outlined,
        color: ColoresApp.naranja,
        titulo: estado == 'rechazado' ? 'Tu verificación fue rechazada' : 'Verificación pendiente',
        detalle: estado == 'rechazado'
            ? 'Revisa tus documentos y vuelve a enviarlos.'
            : 'Estamos revisando tus documentos. Te avisaremos cuando estés aprobado.',
        onTap: () => _navigate(10),
      );
    }
    if ((pago == EstadoPagoConductor.conDeuda && mostrarDeudaEnInicio(_deuda)) || _pagoAlDia) return AvisoCuentaPago(deuda: _deuda, onAbrirPagos: _abrirPagos);
    final cuota = _cuota;
    if (kModoDomicilios && cuota != null && cuota['aplica'] != false && cuota['pagada'] != true) {
      final enRevision = (cuota['comprobante'] as Map?)?['estado'] == 'pendiente';
      return _AvisoRegistro(
        key: const Key('aviso_cuota'),
        icono: enRevision ? Icons.hourglass_top : Icons.payments_outlined,
        color: enRevision ? ColoresApp.azul : ColoresApp.naranja,
        titulo: enRevision ? 'Comprobante de cuota en revisión' : 'Paga tu cuota para recibir pedidos',
        detalle: enRevision
            ? 'La central lo está validando. Te avisamos al aprobarlo.'
            : 'Cuota ${cuota['modo'] == 'mensual' ? 'mensual' : cuota['modo'] == 'semanal' ? 'semanal' : 'del día'}: ${formatearPesosDe(cuota['valor'])}. Toca para pagar y subir el comprobante.',
        onTap: _abrirMiCuota,
      );
    }
    return null;
  }

  num? _num(dynamic v) => v == null ? null : num.tryParse(v.toString());

  String _money(num? v) => formatearPesos(v ?? 0);

  /// Resumen del día en una sola fila compacta: ganancias · viajes · calificación.
  Widget _buildStatsRow() {
    final rating = _num(_stats?['calificacion']);
    return TarjetaBlanca(
      key: const Key('resumen_dia'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _statCompacta(Icons.payments_rounded, _money(_num(_stats?['netaHoy'])), 'Hoy', ColoresApp.verde),
            const VerticalDivider(width: 1, thickness: 1, color: ColoresApp.divisor),
            _statCompacta(Icons.local_shipping_rounded, '${_num(_stats?['viajesHoy'])?.toInt() ?? 0}', 'Pedidos', ColoresApp.azul),
            const VerticalDivider(width: 1, thickness: 1, color: ColoresApp.divisor),
            _statCompacta(Icons.star_rounded, rating == null || rating == 0 ? '—' : rating.toStringAsFixed(1),
                'Calificación', ColoresApp.ambar),
          ],
        ),
      ),
    );
  }

  Widget _statCompacta(IconData icon, String value, String label, Color color) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 16),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro, fontFeatures: cifrasTabulares)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  String _initials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name[0].toUpperCase();
  }
}

/// Aviso de registro incompleto o verificación pendiente/rechazada: lleva a
/// Documentación.
class _AvisoRegistro extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String titulo;
  final String detalle;
  final VoidCallback onTap;

  const _AvisoRegistro({
    super.key,
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(icono, color: color, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
                      const SizedBox(height: 3),
                      Text(detalle, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario, height: 1.35)),
                      const SizedBox(height: 4),
                      Text('Ir a Documentación', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Estado de cuenta" + "Completa tu verificación": los 4 documentos que
/// revisa la empresa, cada uno con su estado derivado ([estadoDocumento]).
class _PanelVerificacion extends StatelessWidget {
  final Map<String, dynamic> conductor;
  final VoidCallback onTap;
  const _PanelVerificacion({super.key, required this.conductor, required this.onTap});

  static const _documentos = [
    if (soatActivo) ('SOAT', 'soat'),
    ('Tecnomecánica', 'tecnomecanica'),
    ('Licencia de conducción', 'licencia'),
    ('Validación de la moto', 'tarjeta_propiedad'),
  ];

  @override
  Widget build(BuildContext context) {
    final rechazado = conductor['estadoVerificacion'] == 'rechazado';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TarjetaBlanca(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Estado de cuenta', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ColoresApp.textoSecundario)),
                    ),
                    rechazado
                        ? const ChipEstado.rojo('Verificación rechazada', icono: Icons.cancel)
                        : const ChipEstado.naranja('Pendiente de verificación', icono: Icons.schedule),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('Completa tu verificación', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ColoresApp.textoOscuro)),
                const SizedBox(height: 8),
                for (final (titulo, tipo) in _documentos)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(child: Text(titulo, style: const TextStyle(fontSize: 14, color: ColoresApp.textoOscuro))),
                        chipDocumento(estadoDocumento(conductor, tipo)),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                const Text('Toca para subir tus documentos', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ColoresApp.azul)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Tu ubicación": mini mapa pequeño que el conductor puede plegar (se
/// recuerda entre sesiones).
class _MapaPlegable extends StatefulWidget {
  final bool online;
  final String? tipoVehiculo;
  const _MapaPlegable({required this.online, this.tipoVehiculo});

  static const String _preferencia = 'inicio_mapa_plegado';

  @override
  State<_MapaPlegable> createState() => _MapaPlegableState();
}

class _MapaPlegableState extends State<_MapaPlegable> {
  late bool _plegado = CacheService.instance.getPreference(_MapaPlegable._preferencia) == true;

  void _alternar() {
    setState(() => _plegado = !_plegado);
    CacheService.instance.setPreference(_MapaPlegable._preferencia, _plegado);
  }

  @override
  Widget build(BuildContext context) {
    return TarjetaBlanca(
      padding: EdgeInsets.zero,
      radio: 18,
      child: Column(
        children: [
          InkWell(
            key: const Key('alternar_mapa'),
            borderRadius: BorderRadius.circular(18),
            onTap: _alternar,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  const Icon(Icons.map_outlined, size: 18, color: ColoresApp.azul),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Tu ubicación en el mapa',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
                  ),
                  Icon(_plegado ? Icons.expand_more_rounded : Icons.expand_less_rounded, color: ColoresApp.chevron),
                ],
              ),
            ),
          ),
          if (!_plegado)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              child: _DriverMiniMap(online: widget.online, tipoVehiculo: widget.tipoVehiculo),
            ),
        ],
      ),
    );
  }
}

/// Mini mapa de la posición del conductor. Aislado en su propio widget para
/// que el refresco periódico de la posición (cada 10 s) sólo reconstruya el
/// mapa y lo mueva con [MapController] en vez de reconstruir la pantalla
/// completa y recrear el FlutterMap (tiles incluidos) con un ValueKey nuevo.
class _DriverMiniMap extends StatefulWidget {
  final bool online;
  final String? tipoVehiculo;
  const _DriverMiniMap({required this.online, this.tipoVehiculo});

  @override
  State<_DriverMiniMap> createState() => _DriverMiniMapState();
}

class _DriverMiniMapState extends State<_DriverMiniMap> {
  static const _interaction = InteractionOptions(flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag);

  final MapController _mapController = MapController();
  Timer? _timer;
  LatLng? _pos;
  bool _mapReady = false;

  // Se crea con la primera posición: el mapa no se dibuja hasta tenerla (antes
  // mostraba Cali mientras buscaba el GPS, lejos de donde está el conductor).
  late final MapOptions _options = MapOptions(
    initialCenter: _pos!,
    initialZoom: 15,
    interactionOptions: _interaction,
    onMapReady: () => _mapReady = true,
  );
  late final Widget _tiles = TileLayer(urlTemplate: MapConfig.tileUrl, userAgentPackageName: 'co.centrallogisticagv.app');

  @override
  void initState() {
    super.initState();
    _pos = _read();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  LatLng? _read() {
    final lat = DriverLocationService.instance.lastLat;
    final lng = DriverLocationService.instance.lastLng;
    return lat != null && lng != null ? LatLng(lat, lng) : null;
  }

  void _refresh() {
    if (!mounted) return;
    final next = _read();
    if (next == null || next == _pos) return; // sin cambios: no reconstruir
    setState(() => _pos = next);
    if (_mapReady) _mapController.move(next, _mapController.camera.zoom);
  }

  @override
  Widget build(BuildContext context) {
    final pos = _pos;
    final tienePosicion = pos != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 160,
        child: Stack(
          children: [
            if (pos == null)
              Positioned.fill(
                key: const Key('mini_mapa_sin_posicion'),
                child: Container(
                  color: ColoresApp.divisor,
                  alignment: Alignment.center,
                  child: Icon(Icons.map_outlined, size: 48, color: Colors.grey.shade400),
                ),
              )
            else
              FlutterMap(
                mapController: _mapController,
                options: _options,
                children: [
                  _tiles,
                  MarkerLayer(markers: [
                    Marker(
                      point: pos,
                      width: 30,
                      height: 30,
                      child: VehiculoMapa(tipo: tipoVehiculoMapaDe(widget.tipoVehiculo), tamano: 30, halo: true),
                    ),
                  ]),
                ],
              ),
            if (!widget.online)
              Positioned.fill(
                child: Container(
                  color: Colors.white.withValues(alpha: 0.65),
                  alignment: Alignment.center,
                  child: const Text('Conéctate para recibir pedidos cerca de ti',
                      style: TextStyle(fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
                ),
              ),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 6)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(tienePosicion ? Icons.my_location : Icons.location_searching, size: 14, color: ColoresApp.azul),
                  const SizedBox(width: 6),
                  Text(tienePosicion ? 'Tu ubicación' : 'Buscando tu ubicación...',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
