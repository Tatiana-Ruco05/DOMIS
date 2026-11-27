import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../core/navegador_global.dart';
import '../screens/shared/ui_compartida.dart' show DialogoApp, ColoresApp;
import 'api_client.dart';
import 'logger_service.dart';

/// Avisos v2 (`notifVersion: '2'`): el servidor manda solo datos y la app
/// dibuja el aviso con su canal, botones, tag e imagen opcional.

const canalesApp = <(String, String, String)>[
  ('ce_viaje', 'Tu viaje', 'Cambios de estado de tu envío'),
  ('ce_ofertas', 'Ofertas', 'Ofertas nuevas de conductores'),
  ('ce_busqueda', 'Búsqueda', 'Avances de la búsqueda de conductor'),
  ('ce_comunicados', 'Comunicados', 'Mensajes de gerencia y de tu líder'),
  ('ce_mensajes', 'Mensajes', 'Soporte y conversaciones'),
  ('ce_cuenta', 'Tu cuenta', 'Aprobación, pagos y estado de la cuenta'),
];

/// Qué hacer con un aviso que llega con la app abierta.
enum AccionPrimerPlano { nada, sonido, banner, dialogo }

bool esComunicado(String? tipo) => tipo == 'comunicado_gerencia' || tipo == 'comunicado_lider';

bool esActualizacion(String? tipo) => tipo == 'app_actualizacion';

/// "¿Sigues interesado?": tras varios llamados sin respuesta al conductor desconectado.
bool esSiguesInteresado(String? tipo) => tipo == 'sigues_interesado';

/// Abre la ficha de la app en Play Store (el paquete depende del flavor).
Future<void> abrirPlayStore() async {
  final id = appFlavor == 'conductor' ? 'co.centrallogisticagv.repartidor' : 'co.centrallogisticagv.app';
  for (final u in ['market://details?id=$id', 'https://play.google.com/store/apps/details?id=$id']) {
    try {
      if (await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
  }
}

/// Avisos que merecen sonido aunque el usuario ya mire ese viaje.
bool esImportante(Map<String, dynamic> d) {
  final estado = d['estado']?.toString();
  return d['tipo'] == 'oferta_nueva' ||
      estado == 'llegada' ||
      estado == 'conductor_llegada' ||
      estado == 'pendiente_confirmacion';
}

/// Clave del chat al que pertenece un aviso de mensaje (`campo:id`), o null.
String? claveChatDe(Map<String, dynamic> d) {
  final campo = switch (d['tipo']?.toString()) {
    'conversacion_mensaje' => 'conversacionId',
    'ticket_mensaje' => 'ticketId',
    'chat_mensaje' => 'viajeId',
    'emergencia_mensaje' => 'alertaId',
    _ => null,
  };
  if (campo == null) return null;
  final id = (d[campo] ?? (campo == 'viajeId' ? d['tripId'] : null))?.toString();
  return id == null ? '$campo:' : '$campo:$id';
}

/// Decide cómo mostrar un aviso con la app abierta. [viajeVisible] es el
/// viaje que muestra la pantalla actual (rastreo o viaje en curso).
AccionPrimerPlano decidirPrimerPlano(Map<String, dynamic> d, String? viajeVisible, [String? chatVisible]) {
  final tipo = d['tipo']?.toString();
  if (esComunicado(tipo) || esActualizacion(tipo) || esSiguesInteresado(tipo)) return AccionPrimerPlano.dialogo;
  // Mensajes de chat: con la app abierta, aviso interno salvo que el usuario ya
  // esté viendo ESE chat (el mensaje aparece en pantalla).
  final claveChat = claveChatDe(d);
  if (claveChat != null) {
    if (claveChat == chatVisible) return AccionPrimerPlano.nada;
    if ((d['titulo'] ?? d['title'] ?? '').toString().isEmpty) return AccionPrimerPlano.nada;
    return AccionPrimerPlano.banner;
  }
  final viajeId = (d['viajeId'] ?? d['tripId'])?.toString();
  if (viajeVisible != null && viajeId == viajeVisible) {
    return esImportante(d) ? AccionPrimerPlano.sonido : AccionPrimerPlano.nada;
  }
  if ((d['titulo'] ?? d['title'] ?? '').toString().isEmpty) return AccionPrimerPlano.nada;
  return AccionPrimerPlano.banner;
}

List<AndroidNotificationAction> accionesDe(Map<String, dynamic> d) {
  try {
    final lista = jsonDecode(d['acciones']?.toString() ?? '[]') as List;
    return [
      for (final a in lista.whereType<Map>())
        AndroidNotificationAction(
          a['id'].toString(),
          a['titulo'].toString(),
          // "Ahora no" solo cierra el aviso, sin abrir la app.
          showsUserInterface: a['id'] != 'ignorar',
          cancelNotification: true,
        ),
    ];
  } catch (_) {
    return const [];
  }
}

/// Arma el aviso del sistema a partir de los datos v2.
AndroidNotificationDetails detallesAndroid(Map<String, dynamic> d, {Uint8List? imagen}) {
  final canal = d['canal']?.toString() ?? 'ce_cuenta';
  final nombre = canalesApp.where((c) => c.$1 == canal).map((c) => c.$2).firstOrNull ?? 'Servicios';
  final titulo = d['titulo']?.toString() ?? '';
  final cuerpo = d['cuerpo']?.toString() ?? '';
  final StyleInformation estilo = imagen != null
      ? BigPictureStyleInformation(ByteArrayAndroidBitmap(imagen),
          contentTitle: titulo, summaryText: cuerpo, hideExpandedLargeIcon: true)
      : BigTextStyleInformation(cuerpo, contentTitle: titulo);
  return AndroidNotificationDetails(
    canal,
    nombre,
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_notify',
    color: ColoresApp.azul,
    tag: d['tag']?.toString(),
    styleInformation: estilo,
    actions: accionesDe(d),
    // El PIN (y lo marcado privado) no se lee en la pantalla de bloqueo.
    visibility: d['privado'] == '1' ? NotificationVisibility.private : NotificationVisibility.public,
  );
}

/// Id del viaje si el toque es "Ignorar" de un servicio nuevo. El "Ahora no"
/// del llamado a desconectados (`viaje_disponible`) no cuenta como ignorado.
String? servicioIgnorado(NotificationResponse r) {
  if (r.actionId != 'ignorar') return null;
  try {
    final d = jsonDecode(r.payload ?? '{}') as Map;
    if (d['tipo'] != 'viaje_nuevo' && d['type'] != 'new_trip') return null;
    return (d['tripId'] ?? d['viajeId'])?.toString();
  } catch (_) {
    return null;
  }
}

/// "Ignorar" o "Sí, sigo" con la app cerrada: avisa al servidor con la sesión guardada.
@pragma('vm:entry-point')
Future<void> toqueEnSegundoPlano(NotificationResponse r) async {
  final id = servicioIgnorado(r);
  if (id == null && r.actionId != 'sigo') return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    await ApiClient.instance.init();
    if (id != null) {
      await ApiClient.instance.ignorarServicio(id);
    } else {
      await ApiClient.instance.sigoInteresado();
    }
  } catch (_) {}
}

class NotificacionLocal {
  NotificacionLocal._();

  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Viaje que muestra la pantalla actual; lo registran rastreo y viaje en curso.
  static final viajeVisible = ValueNotifier<String?>(null);

  /// Llamar en el `build` de la pantalla del viaje: solo cuenta si está arriba.
  static void marcarViaje(BuildContext context, String? id) =>
      viajeVisible.value = (ModalRoute.of(context)?.isCurrent ?? true) ? id : null;

  /// Chat abierto (`campo:id`, ver [claveChatDe]); lo registra cada pantalla de chat.
  static final chatVisible = ValueNotifier<String?>(null);

  static void marcarChat(String campo, Object? id) {
    if (id != null) chatVisible.value = '$campo:$id';
  }

  static void soltarChat(String campo, Object? id) {
    if (chatVisible.value == '$campo:$id') chatVisible.value = null;
  }

  static void soltarViaje(String? id) {
    if (viajeVisible.value == id) viajeVisible.value = null;
  }

  static Future<void> init({void Function(Map<String, dynamic> data, String? accion)? alTocar}) async {
    if (kIsWeb) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
      onDidReceiveNotificationResponse: alTocar == null ? null : (r) => _tocar(r, alTocar),
      onDidReceiveBackgroundNotificationResponse: toqueEnSegundoPlano,
    );
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final (id, nombre, desc) in canalesApp) {
      await android?.createNotificationChannel(
        AndroidNotificationChannel(id, nombre, description: desc, importance: Importance.high),
      );
    }
    if (alTocar == null) return;
    // App abierta desde un aviso estando cerrada.
    final lanzado = await _plugin.getNotificationAppLaunchDetails();
    final r = lanzado?.notificationResponse;
    if (lanzado?.didNotificationLaunchApp == true && r != null) _tocar(r, alTocar);
  }

  static void _tocar(NotificationResponse r, void Function(Map<String, dynamic>, String?) alTocar) {
    if (r.actionId == 'ignorar') {
      final id = servicioIgnorado(r);
      if (id != null) unawaited(ApiClient.instance.ignorarServicio(id).catchError((_) {}));
      return;
    }
    if (r.actionId == 'sigo') {
      unawaited(ApiClient.instance.sigoInteresado().catchError((_) {}));
      return;
    }
    try {
      alTocar(Map<String, dynamic>.from(jsonDecode(r.payload ?? '{}') as Map), r.actionId);
    } catch (e) {
      LoggerService.instance.error('NotificacionLocal toque', e);
    }
  }

  /// Dibuja el aviso del sistema (app en segundo plano o cerrada).
  static Future<void> mostrar(Map<String, dynamic> d) async {
    Uint8List? imagen;
    final url = d['imagen']?.toString();
    if (url != null && url.startsWith('http')) {
      try {
        final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) imagen = res.bodyBytes;
      } catch (_) {
        // Sin imagen: queda el texto largo.
      }
    }
    final tag = d['tag']?.toString();
    await _plugin.show(
      // Con tag, el id fijo hace que el aviso del mismo envío se reemplace.
      id: tag != null ? tag.hashCode & 0x7fffffff : DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
      title: d['titulo']?.toString(),
      body: d['cuerpo']?.toString(),
      notificationDetails: NotificationDetails(android: detallesAndroid(d, imagen: imagen)),
      payload: jsonEncode(d),
    );
  }

  // ── App abierta ───────────────────────────────────────────────────────────

  static final _comunicados = <Map<String, dynamic>>[];
  static bool _dialogoAbierto = false;
  static OverlayEntry? _banner;
  static Timer? _bannerTimer;

  /// Aviso que llega con la app abierta: nunca va a la bandeja del sistema.
  static void enPrimerPlano(Map<String, dynamic> d, void Function(Map<String, dynamic>) alVer) {
    switch (decidirPrimerPlano(d, viajeVisible.value, chatVisible.value)) {
      case AccionPrimerPlano.nada:
        return;
      case AccionPrimerPlano.sonido:
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.mediumImpact();
      case AccionPrimerPlano.banner:
        mostrarBanner(d, () => alVer(d));
      case AccionPrimerPlano.dialogo:
        mostrarComunicado(d);
    }
  }

  static void mostrarBanner(Map<String, dynamic> d, VoidCallback alVer) {
    final overlay = navegadorGlobal.currentState?.overlay;
    if (overlay == null) return;
    _quitarBanner();
    _banner = OverlayEntry(
      builder: (_) => AvisoInterno(
        titulo: (d['titulo'] ?? d['title']).toString(),
        cuerpo: (d['cuerpo'] ?? d['body'] ?? '').toString(),
        onVer: () {
          _quitarBanner();
          alVer();
        },
        onCerrar: _quitarBanner,
      ),
    );
    overlay.insert(_banner!);
    _bannerTimer = Timer(const Duration(seconds: 5), _quitarBanner);
  }

  static void _quitarBanner() {
    _bannerTimer?.cancel();
    _banner?.remove();
    _banner = null;
  }

  /// Comunicado: diálogo que hay que cerrar; si llegan varios, uno tras otro.
  static void mostrarComunicado(Map<String, dynamic> d) {
    _comunicados.add(d);
    unawaited(_siguienteComunicado());
  }

  static Future<void> _siguienteComunicado() async {
    if (_dialogoAbierto || _comunicados.isEmpty) return;
    final context = navegadorGlobal.currentContext;
    if (context == null) return;
    _dialogoAbierto = true;
    final d = _comunicados.removeAt(0);
    if (esSiguesInteresado(d['tipo']?.toString())) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: DialogoApp(
              icono: Icons.local_shipping_outlined,
              titulo: '¿Sigues interesado en la plataforma?',
              cuerpo: (d['cuerpo'] ?? d['body'] ?? '').toString(),
              textoPrincipal: 'Sí, sigo',
              onPrincipal: () {
                Navigator.of(ctx).pop();
                unawaited(ApiClient.instance.sigoInteresado().catchError((_) {}));
              },
              textoSecundario: 'Ahora no',
              onSecundario: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      );
      _dialogoAbierto = false;
      unawaited(_siguienteComunicado());
      return;
    }
    if (esActualizacion(d['tipo']?.toString())) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: DialogoApp(
              icono: Icons.system_update_outlined,
              titulo: 'Hay una actualización disponible',
              contenido: TextoConEnlaces((d['cuerpo'] ?? d['body'] ?? '').toString()),
              textoPrincipal: 'Actualizar',
              onPrincipal: () {
                Navigator.of(ctx).pop();
                unawaited(abrirPlayStore());
              },
              textoSecundario: 'Después',
              onSecundario: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      );
      _dialogoAbierto = false;
      unawaited(_siguienteComunicado());
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoComunicado(
        titulo: (d['titulo'] ?? d['title'] ?? 'Comunicado').toString(),
        cuerpo: (d['cuerpo'] ?? d['body'] ?? '').toString(),
        deLider: d['tipo'] == 'comunicado_lider',
      ),
    );
    _dialogoAbierto = false;
    unawaited(_siguienteComunicado());
  }
}

/// Aviso interno pequeño arriba, con "Ver"; se va solo.
class AvisoInterno extends StatelessWidget {
  final String titulo;
  final String cuerpo;
  final VoidCallback onVer;
  final VoidCallback onCerrar;

  const AvisoInterno({super.key, required this.titulo, required this.cuerpo, required this.onVer, required this.onCerrar});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              color: Colors.white,
              elevation: 6,
              borderRadius: BorderRadius.circular(14),
              child: Dismissible(
                key: const ValueKey('aviso_interno'),
                direction: DismissDirection.up,
                onDismissed: (_) => onCerrar(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_active_outlined, color: ColoresApp.azul),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            if (cuerpo.isNotEmpty)
                              Text(cuerpo, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      TextButton(onPressed: onVer, child: const Text('Ver')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Comunicado de gerencia o del líder: hay que cerrarlo para seguir.
/// Texto del comunicado con las URL http/https como enlaces tocables
/// (se abren en el navegador o en Play Store).
class TextoConEnlaces extends StatefulWidget {
  final String texto;
  const TextoConEnlaces(this.texto, {super.key});

  @override
  State<TextoConEnlaces> createState() => _TextoConEnlacesState();
}

class _TextoConEnlacesState extends State<TextoConEnlaces> {
  static final _url = RegExp(r'https?://[^\s]+');
  final _gestos = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final g in _gestos) {
      g.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final g in _gestos) {
      g.dispose();
    }
    _gestos.clear();
    const base = TextStyle(fontSize: 13, height: 18 / 13, color: ColoresApp.gris);
    final spans = <InlineSpan>[];
    var desde = 0;
    for (final m in _url.allMatches(widget.texto)) {
      if (m.start > desde) spans.add(TextSpan(text: widget.texto.substring(desde, m.start)));
      // La puntuación final no es parte del enlace.
      var url = m.group(0)!;
      var resto = '';
      while (RegExp(r'[.,;:!?)]$').hasMatch(url)) {
        resto = url[url.length - 1] + resto;
        url = url.substring(0, url.length - 1);
      }
      final g = TapGestureRecognizer()
        ..onTap = () => unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));
      _gestos.add(g);
      spans.add(TextSpan(
        text: url,
        recognizer: g,
        style: const TextStyle(color: ColoresApp.azul, decoration: TextDecoration.underline, decorationColor: ColoresApp.azul),
      ));
      if (resto.isNotEmpty) spans.add(TextSpan(text: resto));
      desde = m.end;
    }
    if (desde < widget.texto.length) spans.add(TextSpan(text: widget.texto.substring(desde)));
    return Text.rich(TextSpan(style: base, children: spans));
  }
}

class DialogoComunicado extends StatelessWidget {
  final String titulo;
  final String cuerpo;
  final bool deLider;

  const DialogoComunicado({super.key, required this.titulo, required this.cuerpo, this.deLider = false});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: DialogoApp(
          icono: deLider ? Icons.groups_outlined : Icons.campaign_outlined,
          titulo: titulo,
          contenido: TextoConEnlaces(cuerpo),
          desplazable: true,
          textoPrincipal: 'Entendido',
          onPrincipal: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}
