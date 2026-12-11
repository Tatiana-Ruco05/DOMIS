import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notificacion_local.dart';
import 'demo/datos_demo.dart';
import 'demo/progreso_demo.dart';
import 'modelos.dart';

/// Etapas del pedido activo.
enum Etapa { aceptado, recogida, entrega, llegada }

/// Estado de la app del domiciliario y reglas de experiencia.
///
/// ETAPA DE DISEÑO: trabaja con [DemoDatos]. En la etapa de backend cada
/// método llama al endpoint correspondiente (anotado en cada uno) y el
/// servidor hace cumplir las mismas reglas.
class EstadoDomi extends ChangeNotifier {
  EstadoDomi._();
  static final EstadoDomi i = EstadoDomi._();

  bool conectado = true;
  bool cargando = false;
  Efectivo efectivo = DemoDatos.efectivo();
  List<Pedido> pedidos = DemoDatos.pedidosNuevos();
  List<PedidoHistorial> historial = DemoDatos.historial();
  List<Notificacion> notificaciones = DemoDatos.notificaciones();
  List<Movimiento> movimientos = DemoDatos.movimientos();
  List<MensajeChat> chat = DemoDatos.chat();
  Preferencias prefs = Preferencias();

  Pedido? activo;
  Etapa? etapa;
  DateTime? aceptadoEn;
  DateTime? recogidoEn;

  static const _claveProgreso = 'domismic.progreso_demo.v1';
  SharedPreferences? _preferenciasDemo;
  Future<void> _guardado = Future<void>.value();

  /// Pedido recién llegado (se resalta en la lista unos segundos).
  String? nuevoId;

  /// Pestaña de la barra inferior: 0 Inicio, 1 Historial, 2 Mapa, 3 Perfil.
  final ValueNotifier<int> pestana = ValueNotifier(0);

  /// Aviso emergente de pedido nuevo (null = oculto).
  final ValueNotifier<Pedido?> entrante = ValueNotifier(null);

  /// Mensajes cortos para mostrar al usuario (las pantallas los escuchan).
  final StreamController<String> _avisos = StreamController.broadcast();
  Stream<String> get avisos => _avisos.stream;

  final Map<String, Timer> _timers = {};
  void _despues(String k, Duration d, VoidCallback fn) {
    _timers[k]?.cancel();
    _timers[k] = Timer(d, fn);
  }

  int get sinLeer => notificaciones.where((n) => !n.leida).length;

  List<PedidoHistorial> get _entregadosHoy {
    final h = DateTime.now();
    return historial
        .where((x) =>
            x.estado == EstadoFinal.entregado && x.fecha.year == h.year && x.fecha.month == h.month && x.fecha.day == h.day)
        .toList();
  }

  /// Suma de los domicilios entregados hoy.
  int get gananciasHoy => _entregadosHoy.fold(0, (s, x) => s + (x.domicilio ?? 0));

  /// Domicilios entregados hoy.
  int get realizadosHoy => _entregadosHoy.length;

  // ── Sesión ──────────────────────────────────────────────────────────────

  Future<void> restaurarDemo() async {
    if (!kModoDemo) return;
    await _guardado;
    try {
      final preferencias = await SharedPreferences.getInstance();
      _preferenciasDemo = preferencias;
      final registro = preferencias.getString(_claveProgreso);
      if (registro == null) return;
      final progreso = ProgresoDemo.decodificar(registro);
      final etapaGuardada = progreso.etapa;
      final etapaRestaurada = etapaGuardada == null ? null : Etapa.values.byName(etapaGuardada);

      activo = progreso.activo;
      etapa = etapaRestaurada == Etapa.aceptado ? Etapa.recogida : etapaRestaurada;
      aceptadoEn = progreso.aceptadoEn;
      recogidoEn = progreso.recogidoEn;
      efectivo = progreso.efectivo;
      historial = progreso.historial;
      movimientos = progreso.movimientos;
      final cerrados = historial.map((pedido) => pedido.id).toSet();
      pedidos.removeWhere((pedido) => pedido.id == activo?.id || cerrados.contains(pedido.id));
      notifyListeners();
    } catch (error) {
      debugPrint('No se pudo restaurar el progreso de la demo: $error');
    }
  }

  void _guardarProgresoDemo() {
    final preferencias = _preferenciasDemo;
    if (preferencias == null) return;
    final registro = ProgresoDemo(
      activo: activo,
      etapa: etapa?.name,
      aceptadoEn: aceptadoEn,
      recogidoEn: recogidoEn,
      efectivo: efectivo,
      historial: historial,
      movimientos: movimientos,
    ).codificar();
    _guardado = _guardado.then<void>((_) async {
      if (!await preferencias.setString(_claveProgreso, registro)) {
        debugPrint('No se pudo guardar el progreso de la demo.');
      }
    }).onError((error, _) => debugPrint('No se pudo guardar el progreso de la demo: $error'));
  }

  /// Al entrar: en la demo llega un pedido nuevo a los 8 s para mostrar el aviso.
  void alIniciarSesion() {
    _despues('demoLlegada', const Duration(seconds: 8), () {
      if (activo == null) llegaPedido();
    });
  }

  void cerrarSesion() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _preferenciasDemo = null;
    final p = prefs;
    conectado = true;
    cargando = false;
    efectivo = DemoDatos.efectivo();
    pedidos = DemoDatos.pedidosNuevos();
    historial = DemoDatos.historial();
    notificaciones = DemoDatos.notificaciones();
    movimientos = DemoDatos.movimientos();
    chat = DemoDatos.chat();
    prefs = p;
    activo = null;
    etapa = null;
    aceptadoEn = null;
    recogidoEn = null;
    nuevoId = null;
    entrante.value = null;
    pestana.value = 0;
    notifyListeners();
  }

  // ── Cuenta activa / inactiva (PUT /domiciliario/disponibilidad) ─────────
  // "Activar cuenta" = conectado: recibe pedidos. "Desactivar cuenta" =
  // desconectado: no recibe nuevas asignaciones.

  void cambiarConexion(bool valor) {
    conectado = valor;
    if (!valor) entrante.value = null;
    notifyListeners();
    _avisos.add(valor ? 'Cuenta activada: ya puedes recibir pedidos' : 'Cuenta desactivada: no recibirás nuevas asignaciones');
  }

  // ── Pedidos nuevos (GET /domiciliario/pedidos/nuevos) ───────────────────

  Future<void> refrescar() async {
    if (!conectado || cargando) return;
    cargando = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    cargando = false;
    notifyListeners();
    _avisos.add('Pedidos actualizados');
  }

  /// Evento `pedido:asignado` (push / socket). Regla: desconectado no recibe.
  void llegaPedido() {
    if (!conectado) return;
    final usados = {activo?.id, ...historial.map((pedido) => pedido.id), ...pedidos.map((pedido) => pedido.id)};
    var p = DemoDatos.pedidoEntrante();
    while (usados.contains(p.id)) {
      p = DemoDatos.pedidoEntrante();
    }
    pedidos.insert(0, p);
    nuevoId = p.id;
    _agregarNotif(TipoNotif.nuevo, 'Nuevo pedido asignado', '#${p.id} · Recoge en ${p.recogida.nombre}');
    if (prefs.nuevos && activo == null) {
      entrante.value = p;
      _despues('entrante', const Duration(seconds: 6), () => entrante.value = null);
    }
    _sonar(p);
    _despues('nuevoId', const Duration(seconds: 6), () {
      nuevoId = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void _sonar(Pedido p) {
    HapticFeedback.heavyImpact();
    if (!prefs.sonido || !prefs.nuevos) return;
    // Aviso del sistema con sonido (mismo canal de notificaciones de la app).
    NotificacionLocal.mostrar({
      'titulo': 'Nuevo pedido asignado',
      'cuerpo': '#${p.id} · Recoge en ${p.recogida.nombre}',
      'tag': 'pedido-${p.id}',
    }).catchError((Object _) {});
  }

  /// POST /pedidos/:id/aceptar. Regla: un pedido activo a la vez.
  /// Devuelve un mensaje de error o null si se aceptó.
  String? aceptar(Pedido p) {
    if (activo != null) return 'Ya tienes un pedido activo. Termínalo antes de aceptar otro.';
    if (!conectado || !pedidos.any((pedido) => pedido.id == p.id)) return 'Este pedido ya no está disponible.';
    pedidos.removeWhere((x) => x.id == p.id);
    activo = p;
    etapa = Etapa.aceptado;
    aceptadoEn = DateTime.now();
    recogidoEn = null;
    entrante.value = null;
    _guardarProgresoDemo();
    notifyListeners();
    return null;
  }

  /// POST /pedidos/:id/rechazar. El pedido vuelve a la central.
  void rechazar(Pedido p) {
    pedidos.removeWhere((x) => x.id == p.id);
    if (entrante.value?.id == p.id) entrante.value = null;
    notifyListeners();
    _avisos.add('Pedido #${p.id} rechazado');
  }

  // ── Ciclo del pedido activo ─────────────────────────────────────────────

  /// "Continuar" en la pantalla de pedido aceptado.
  void irARecogida() {
    if (etapa != Etapa.aceptado) return;
    etapa = Etapa.recogida;
    _guardarProgresoDemo();
    notifyListeners();
  }

  /// POST /pedidos/:id/recogido. Regla: solo desde la recogida.
  void confirmarRecogida() {
    if (activo == null || etapa != Etapa.recogida) return;
    efectivo.pagosDesdeRegistro += activo!.pagoRecogida;
    recogidoEn = DateTime.now();
    if (activo!.pagoRecogida > 0) {
      movimientos.insert(
        0,
        Movimiento(
          tipo: TipoMovimiento.pago,
          concepto: 'Pago en la recogida #${activo!.id}',
          fecha: recogidoEn!,
          valor: activo!.pagoRecogida,
        ),
      );
    }
    etapa = Etapa.entrega;
    _guardarProgresoDemo();
    notifyListeners();
  }

  /// PUT /pedidos/:id/valor-domicilio. Regla: solo si está autorizado o no hay valor.
  String? guardarValor(int valor) {
    final d = activo?.domicilio;
    if (d == null) return 'No hay pedido activo';
    if (valor <= 0) return 'Ingresa un valor válido';
    if (d.valor != null && !d.editable) return 'No estás autorizado para modificar este valor';
    if (d.valor == null) {
      d.origen = OrigenValor.domiciliario;
    } else if (valor != d.valorOriginal) {
      d.origen = OrigenValor.modificado;
    } else {
      d.origen = OrigenValor.central;
    }
    d.valor = valor;
    _guardarProgresoDemo();
    notifyListeners();
    return null;
  }

  /// POST /pedidos/:id/llegada. Regla: solo desde la entrega.
  void llegue() {
    if (etapa != Etapa.entrega) return;
    etapa = Etapa.llegada;
    _guardarProgresoDemo();
    notifyListeners();
  }

  /// Volver de "Confirmar entrega" a la etapa de entrega.
  void volverAEntrega() {
    if (etapa != Etapa.llegada) return;
    etapa = Etapa.entrega;
    _guardarProgresoDemo();
    notifyListeners();
  }

  /// POST /pedidos/:id/entregar (foto opcional). Regla: solo tras "Ya llegué".
  PedidoHistorial? confirmarEntrega({String? fotoRuta}) {
    final p = activo;
    if (p == null || etapa != Etapa.llegada) return null;
    final ahora = DateTime.now();
    final h = PedidoHistorial(
      id: p.id,
      estado: EstadoFinal.entregado,
      fecha: ahora,
      recogidaNombre: p.recogida.nombre,
      recogidaDireccion: p.recogida.direccion,
      entregaNombre: p.entrega.nombre,
      entregaDireccion: p.entrega.direccion,
      pagoRecogida: p.pagoRecogida,
      domicilio: p.domicilio.valor,
      fotoRuta: fotoRuta,
      conFoto: fotoRuta != null,
      linea: [
        EventoLinea('Aceptado', aceptadoEn ?? ahora),
        EventoLinea('Recogido', recogidoEn ?? ahora),
        EventoLinea('Entregado', ahora),
      ],
    );
    historial.insert(0, h);
    if (p.domicilio.valor != null) {
      movimientos.insert(
        0,
        Movimiento(tipo: TipoMovimiento.ingreso, concepto: 'Ingreso por domicilio #${p.id}', fecha: ahora, valor: p.domicilio.valor!),
      );
    }
    activo = null;
    etapa = null;
    aceptadoEn = null;
    recogidoEn = null;
    _guardarProgresoDemo();
    notifyListeners();
    return h;
  }

  /// POST /pedidos/:id/cancelar. Regla: solo antes de recoger (en camino a
  /// la recogida). El pedido vuelve a la central y queda en el historial.
  String? cancelarServicio(String motivo) {
    final p = activo;
    if (p == null) return 'No hay pedido activo';
    if (etapa != Etapa.recogida && etapa != Etapa.aceptado) {
      return 'Ya recogiste el pedido: comunícate con la central para cancelarlo.';
    }
    final ahora = DateTime.now();
    historial.insert(
      0,
      PedidoHistorial(
        id: p.id,
        estado: EstadoFinal.cancelado,
        fecha: ahora,
        recogidaNombre: p.recogida.nombre,
        recogidaDireccion: p.recogida.direccion,
        entregaNombre: p.entrega.nombre,
        entregaDireccion: p.entrega.direccion,
        pagoRecogida: 0,
        motivo: 'Cancelado por ti: $motivo',
        linea: [EventoLinea('Aceptado', aceptadoEn ?? ahora), EventoLinea('Cancelado', ahora)],
      ),
    );
    activo = null;
    etapa = null;
    aceptadoEn = null;
    recogidoEn = null;
    _guardarProgresoDemo();
    notifyListeners();
    _avisos.add('Servicio #${p.id} cancelado. La central fue avisada.');
    return null;
  }

  // ── Chat con la central (POST /domiciliario/chat) ───────────────────────

  void enviarMensaje(String texto) {
    final t = texto.trim();
    if (t.isEmpty) return;
    chat.add(MensajeChat(texto: t, en: DateTime.now(), mio: true));
    notifyListeners();
    // DEMO: respuesta automática de prueba.
    _despues('chat', const Duration(milliseconds: 1500), () {
      chat.add(MensajeChat(texto: DemoDatos.respuestaChat, en: DateTime.now(), mio: false));
      notifyListeners();
    });
  }

  // ── Efectivo (PUT /domiciliario/efectivo) ───────────────────────────────

  void actualizarEfectivo(int registrado) {
    efectivo
      ..registrado = registrado
      ..pagosDesdeRegistro = 0
      ..actualizado = DateTime.now();
    _guardarProgresoDemo();
    notifyListeners();
    _avisos.add('Efectivo actualizado');
  }

  // ── Notificaciones ──────────────────────────────────────────────────────

  void _agregarNotif(TipoNotif tipo, String titulo, String texto) {
    notificaciones.insert(
      0,
      Notificacion(id: 'n${DateTime.now().microsecondsSinceEpoch}', tipo: tipo, titulo: titulo, texto: texto, creadaEn: DateTime.now()),
    );
  }

  void marcarLeidas() {
    for (final n in notificaciones) {
      n.leida = true;
    }
    notifyListeners();
  }

  void guardarPrefs() => notifyListeners();
}
