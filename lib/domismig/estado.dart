import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../services/notificacion_local.dart';
import 'demo/datos_demo.dart';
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
  Preferencias prefs = Preferencias();

  Pedido? activo;
  Etapa? etapa;
  DateTime? aceptadoEn;
  DateTime? recogidoEn;

  /// Pedido recién llegado (se resalta en la lista unos segundos).
  String? nuevoId;

  /// Pestaña de la barra inferior: 0 Inicio, 1 Historial, 2 Perfil.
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

  // ── Sesión ──────────────────────────────────────────────────────────────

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
    final p = prefs;
    conectado = true;
    cargando = false;
    efectivo = DemoDatos.efectivo();
    pedidos = DemoDatos.pedidosNuevos();
    historial = DemoDatos.historial();
    notificaciones = DemoDatos.notificaciones();
    prefs = p;
    activo = null;
    etapa = null;
    nuevoId = null;
    entrante.value = null;
    pestana.value = 0;
    notifyListeners();
  }

  // ── Disponibilidad (PUT /domiciliario/disponibilidad) ───────────────────

  void cambiarConexion(bool valor) {
    conectado = valor;
    if (!valor) entrante.value = null;
    notifyListeners();
    _avisos.add(valor ? 'Conectado: ya puedes recibir pedidos' : 'Desconectado: no recibirás nuevas asignaciones');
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
    final p = DemoDatos.pedidoEntrante();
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
    pedidos.removeWhere((x) => x.id == p.id);
    activo = p;
    etapa = Etapa.aceptado;
    aceptadoEn = DateTime.now();
    entrante.value = null;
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
    etapa = Etapa.recogida;
    notifyListeners();
  }

  /// POST /pedidos/:id/recogido. Regla: solo desde la recogida.
  void confirmarRecogida() {
    if (activo == null || etapa != Etapa.recogida) return;
    efectivo.pagosRecogidaHoy += activo!.pagoRecogida;
    recogidoEn = DateTime.now();
    etapa = Etapa.entrega;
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
    notifyListeners();
    return null;
  }

  /// POST /pedidos/:id/llegada. Regla: solo desde la entrega.
  void llegue() {
    if (etapa != Etapa.entrega) return;
    etapa = Etapa.llegada;
    notifyListeners();
  }

  /// Volver de "Confirmar entrega" a la etapa de entrega.
  void volverAEntrega() {
    if (etapa == Etapa.llegada) etapa = Etapa.entrega;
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
    activo = null;
    etapa = null;
    notifyListeners();
    return h;
  }

  // ── Efectivo (PUT /domiciliario/efectivo) ───────────────────────────────

  void actualizarEfectivo(int registrado) {
    efectivo
      ..registrado = registrado
      ..actualizado = DateTime.now();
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
