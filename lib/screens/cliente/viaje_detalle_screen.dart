import 'dart:async';

import 'package:flutter/material.dart';
import '../../contracts/tipo_carga.dart' show etiquetaTipoCarga;
import '../../contracts/calificacion.dart' show etiquetaCalificacionConductor;
import '../../contracts/cancelacion.dart';
import '../../contracts/trip_status.dart';
import '../../services/api_client.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../../services/api/offer_service.dart';
import '../../services/api/trip_service.dart';
import '../../services/report_service.dart';
import '../../services/socket_service_client.dart';
import '../../widgets/error_carga.dart';
import '../conductor/reportar_cliente_screen.dart';
import '../shared/ui_compartida.dart'
    show BotonPrincipal, BotonSecundario, CajaAviso, ChipEstado, ColoresApp, DialogoApp, TarjetaBlanca, cifrasTabulares;
import 'cancel_trip_screen.dart';
import 'chat_screen.dart';
import 'ofertas_recibidas_screen.dart' show intervaloSondeoOfertas;
import 'rastreo_screen.dart';
import 'rastreo_ui.dart' show formatoFechaHoraReserva;
import '../../core/direccion_corta.dart';
import '../../core/formato_dinero.dart';
import '../../core/formato_hora.dart';
import '../../contracts/ayuda.dart';
import '../../widgets/vehiculo_mapa.dart' show nombreVehiculoSiHay;

class ViajeDetalleScreen extends StatefulWidget {
  final dynamic tripId;

  /// Vista del conductor (desde su historial): tarjeta del cliente, ganancias
  /// del viaje y "Reportar cliente"; sin calificar (eso es del cliente).
  final bool comoConductor;
  const ViajeDetalleScreen({super.key, required this.tripId, this.comoConductor = false});

  /// Minutos que el conductor tiene para reportar después de cerrar el viaje.
  static const minutosParaReportar = 30;

  @override
  State<ViajeDetalleScreen> createState() => _ViajeDetalleScreenState();
}

class _ViajeDetalleScreenState extends State<ViajeDetalleScreen> {
  Map<String, dynamic>? _trip;
  bool _loading = true;
  bool _rated = false;
  int _rating = 0;
  /// El conductor ya reportó este viaje. Se recuerda en el teléfono
  /// ([ReportService.yaReportado]) porque el detalle del backend no lo informa.
  bool _reportado = false;

  // Reserva (`reservado`): sin conductor, se sondean las ofertas cada 5 s
  // (respaldo del socket `new:offer`); con conductor, se relee el viaje cada
  // 20 s para abrir el rastreo cuando el servidor la active (`aceptado`).
  List<Map<String, dynamic>> _ofertas = [];
  String? _aceptandoId;
  Timer? _sondeo;
  int _tick = 0;
  final _subs = <StreamSubscription<Map<String, dynamic>>>[];

  @override
  void initState() {
    super.initState();
    _load();
    if (!widget.comoConductor) {
      final s = SocketServiceClient.instance;
      _subs.addAll([
        s.onNewOffer.listen((_) => _trasFrame(_cargarOfertas)),
        s.onTripOfferReceived.listen((_) => _trasFrame(_cargarOfertas)),
        s.onTripStatus.listen((d) {
          if ((d['id'] ?? d['tripId'] ?? d['viajeId'])?.toString() == widget.tripId.toString()) _trasFrame(_refrescarReserva);
        }),
      ]);
    }
  }

  @override
  void dispose() {
    _sondeo?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  /// En segundo plano Flutter no pinta hasta el próximo toque: se fuerza.
  void _trasFrame(VoidCallback fn) {
    WidgetsBinding.instance.addPostFrameCallback((_) => fn());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get _esReserva => !widget.comoConductor && _trip?['estado'] == TripStatus.reservado;
  bool get _reservaSinConductor => _esReserva && _trip?['conductor'] == null;

  void _ajustarSondeo() {
    if (!_esReserva) {
      _sondeo?.cancel();
      _sondeo = null;
      return;
    }
    _sondeo ??= Timer.periodic(intervaloSondeoOfertas, (_) {
      _tick++;
      if (_reservaSinConductor) _cargarOfertas();
      if (_tick % 4 == 0) _refrescarReserva();
    });
    if (_reservaSinConductor) _cargarOfertas();
  }

  Future<void> _cargarOfertas() async {
    if (!_reservaSinConductor) return;
    try {
      final lista = await OfferService.getOffers(widget.tripId);
      if (mounted) setState(() => _ofertas = lista);
    } catch (_) {
      // Sin red: se reintenta en el próximo sondeo.
    }
  }

  /// Relee la reserva sin spinner. Si el servidor ya la activó (`aceptado`),
  /// abre el rastreo normal; si se canceló, el detalle lo muestra.
  Future<void> _refrescarReserva() async {
    if (!_esReserva) return;
    try {
      final data = await ApiClient.instance.getTripDetail(widget.tripId);
      if (!mounted) return;
      setState(() => _trip = data);
      _ajustarSondeo();
      if (_estaActivo(data['estado']?.toString())) {
        _abrirRastreo();
      } else {
        _revisarPlazo();
      }
    } catch (_) {}
  }

  /// El conductor asignado pidió más tiempo (`plazo.estado == 'pendiente'`):
  /// el cliente acepta (se corre la hora) o rechaza (la reserva se libera y
  /// vuelve a recibir ofertas). La reserva no sale en /trips/active, así que
  /// el aviso vive aquí; el push `reserva_plazo` abre esta pantalla.
  bool _dialogoPlazoAbierto = false;

  Future<void> _revisarPlazo() async {
    final plazo = _trip?['plazo'];
    if (!_esReserva || plazo is! Map || plazo['estado'] != 'pendiente' || _dialogoPlazoAbierto) return;
    // `expiraEn` (ISO): pasado ese momento el servidor ya lo da por expirado
    // (409 SIN_PLAZO_PENDIENTE), así que no vale la pena preguntar.
    final expira = DateTime.tryParse(plazo['expiraEn']?.toString() ?? '')?.toLocal();
    if (expira != null && expira.isBefore(DateTime.now())) return;
    final antesDe = expira == null
        ? ''
        : ' Responde antes de las ${hora12(expira)}.';
    _dialogoPlazoAbierto = true;
    final aceptar = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => DialogoApp(
        icono: Icons.schedule_rounded,
        titulo: 'El conductor pide ${plazo['minutos']} min más',
        cuerpo: 'No podrá llegar a la hora programada. ¿Le das más tiempo? Si rechazas, tu reserva vuelve a recibir ofertas.$antesDe',
        textoPrincipal: 'Aceptar',
        onPrincipal: () => Navigator.pop(ctx, true),
        textoSecundario: 'Rechazar',
        onSecundario: () => Navigator.pop(ctx, false),
      ),
    );
    if (aceptar != null && mounted) {
      try {
        await TripService.responderPlazo(widget.tripId, aceptar: aceptar);
        if (mounted) _snack(aceptar ? 'Nuevo horario aceptado' : 'Tu reserva vuelve a recibir ofertas');
      } on ApiException catch (e) {
        if (mounted) _snack(e.message);
      } catch (e) {
        if (mounted) _snack(mensajeDeError(e));
      }
    }
    _dialogoPlazoAbierto = false;
    if (mounted) await _load();
  }

  static bool _estaActivo(String? estado) =>
      estado != null &&
      !const {TripStatus.reservado, TripStatus.finalizado, TripStatus.cancelado, TripStatus.disputa, TripStatus.enDisputa}.contains(estado);

  void _abrirRastreo() {
    _sondeo?.cancel();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RastreoScreen()));
  }

  Future<void> _aceptarOferta(Map<String, dynamic> oferta) async {
    final id = (oferta['_id'] ?? oferta['id'])?.toString();
    if (id == null || _aceptandoId != null) return;
    setState(() => _aceptandoId = id);
    try {
      await OfferService.acceptOffer(widget.tripId, id);
      if (!mounted) return;
      _snack('Conductor asignado a tu reserva');
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      _snack(e.message);
      if (e.statusCode == 404 || e.statusCode == 409 || e.statusCode == 422) {
        setState(() => _ofertas = _ofertas.where((o) => (o['_id'] ?? o['id'])?.toString() != id).toList());
      }
    } catch (e) {
      if (mounted) _snack(mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _aceptandoId = null);
    }
  }

  /// Error de carga distinto de 404 (red, 5xx...): se ofrece reintentar.
  String? _error;

  Future<void> _load() async {
    if (mounted && !_loading) setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiClient.instance.getTripDetail(widget.tripId);
      final reportado = await ReportService.yaReportado(widget.tripId);
      // El servidor manda yaCalificado; el recuerdo local cubre el caso en que
      // la respuesta no lo traiga.
      final calificado = data['yaCalificado'] == true || await TripService.yaCalificado(widget.tripId);
      if (mounted) {
        setState(() {
          _trip = data;
          _rated = _rated || calificado;
          _reportado = _reportado || reportado;
          _loading = false;
          _error = null;
        });
        _ajustarSondeo();
        _revisarPlazo();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.statusCode == 404 ? null : e.message;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = mensajeDeError(e); });
    }
  }

  Future<void> _calificar() async {
    if (_rating == 0 || _rated) return;
    try {
      await ApiClient.instance.rateTrip(widget.tripId, _rating);
      if (mounted) {
        setState(() => _rated = true);
        _snack('Calificación guardada');
      }
    } catch (e) {
      if (mounted) _snack('Error: ${e.toString().replaceFirst("Exception: ", "")}');
    }
  }

  bool _cancelando = false;

  /// La reserva (`reservado`) no sale en /trips/active, así que el rastreo
  /// no la abre: se cancela desde aquí (reservado -> cancelado está permitido).
  Future<void> _cancelarReserva() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const CancelTripScreen(enCurso: false)),
    );
    final motivo = motivoDesdeResultado(result);
    if (motivo == null || !mounted) return;
    setState(() => _cancelando = true);
    try {
      await TripService.cancelTrip(widget.tripId, motivo: motivo);
      if (!mounted) return;
      _snack('Reserva cancelada');
      await _load();
    } catch (e) {
      if (mounted) _snack(mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _cancelando = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _reprogramando = false;

  /// Reserva sin conductor: el cliente sube su precio (misma ruta de la
  /// escalera, `PUT /trips/:id/precio`; el servidor exige que sea mayor).
  Future<void> _subirPrecio() async {
    final actual = num.tryParse('${_trip?['precioEstimado'] ?? _trip?['precioCliente'] ?? 0}')?.toInt() ?? 0;
    final ctrl = TextEditingController(text: '${actual + 10000}');
    final nuevo = await showDialog<int>(
      context: context,
      builder: (ctx) => DialogoApp(
        icono: Icons.trending_up_rounded,
        titulo: 'Subir el precio',
        cuerpo: 'Hoy ofreces ${formatearPesos(actual)}. Un precio mayor atrae más conductores.',
        contenido: TextField(
          key: const Key('reserva_precio_nuevo'),
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(prefixText: r'$ ', labelText: 'Nuevo precio'),
        ),
        textoPrincipal: 'Subir',
        onPrincipal: () => Navigator.pop(ctx, int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), ''))),
        textoSecundario: 'Cancelar',
        onSecundario: () => Navigator.pop(ctx),
      ),
    );
    if (nuevo == null || !mounted) return;
    await _accionReserva(() => TripService.subirPrecio(widget.tripId, nuevo), 'Precio actualizado');
  }

  /// Mueve la reserva sin cancelarla (`PUT /trips/:id/reprogramar`); el
  /// servidor aplica las mismas reglas de anticipación que al crearla.
  Future<void> _reprogramar() async {
    final fechaActual = DateTime.tryParse('${_trip?['fechaProgramada']}T${_trip?['horaProgramada']}:00');
    final ahora = DateTime.now();
    final base = fechaActual == null || fechaActual.isBefore(ahora) ? ahora.add(const Duration(hours: 3)) : fechaActual;
    final fecha = await showDatePicker(context: context, initialDate: base, firstDate: ahora, lastDate: ahora.add(const Duration(days: 90)));
    if (fecha == null || !mounted) return;
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
      // es_CO trae la hora en 24 h; es_US la trae en 12 h (a. m./p. m.).
      // es_CO usa 24 h; es_US da 12 h con los textos en español.
      builder: (ctx, child) => Localizations.localeOf(ctx).languageCode == 'es'
          ? Localizations.override(context: ctx, locale: const Locale('es', 'US'), child: child)
          : child!,
    );
    if (hora == null || !mounted) return;
    String dd(int n) => n.toString().padLeft(2, '0');
    await _accionReserva(
      () => TripService.reprogramar(widget.tripId, fecha: '${fecha.year}-${dd(fecha.month)}-${dd(fecha.day)}', hora: '${dd(hora.hour)}:${dd(hora.minute)}'),
      'Reserva reprogramada',
    );
  }

  Future<void> _accionReserva(Future<Object?> Function() accion, String ok) async {
    setState(() => _reprogramando = true);
    try {
      await accion();
      if (!mounted) return;
      _snack(ok);
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) _snack(mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _reprogramando = false);
    }
  }

  /// Se cuenta desde que el conductor cerró el viaje (`completadoAt`); si no
  /// viene, desde `finalizadoAt`.
  bool get _dentroDelPlazoParaReportar {
    final iso = (_trip?['completadoAt'] ?? _trip?['finalizadoAt']) as String?;
    final cierre = iso == null ? null : DateTime.tryParse(iso);
    if (cierre == null || _trip?['estado'] == 'cancelado') return false;
    return DateTime.now().difference(cierre).inMinutes < ViajeDetalleScreen.minutosParaReportar;
  }

  Future<void> _reportarCliente() async {
    final trip = _trip;
    if (trip == null || _reportado) return;
    final enviado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ReportarClienteScreen(trip: trip)),
    );
    // Aunque el usuario vuelva sin enviar, pudo recibir un 409 ("ya
    // reportaste"): ReportService lo deja marcado y aquí se refleja.
    final reportado = enviado == true || await ReportService.yaReportado(widget.tripId);
    if (!mounted || !reportado) return;
    setState(() => _reportado = true);
    if (enviado == true) _snack('Reporte enviado. Un administrador lo revisará.');
  }

  String _estadoLabel(String estado) {
    switch (estado) {
      case 'buscando_conductor': return 'Buscando conductor';
      case 'reservado': return _trip?['conductor'] != null ? 'Reserva con conductor asignado' : 'Reservado';
      case 'aceptado': return 'Aceptado';
      case 'en_curso': return 'En curso';
      case 'esperando_confirmacion': return 'Esperando confirmación';
      case 'finalizado': return 'Finalizado';
      case 'cancelado': return etiquetaCancelacion(_trip?['motivoCancelacion'] as String?);
      default: return TripStatus.label(estado);
    }
  }

  ChipEstado _chipEstado(String estado) {
    final texto = _estadoLabel(estado);
    switch (estado) {
      case 'esperando_confirmacion':
      case 'pendiente_confirmacion':
      case 'finalizado':
        return ChipEstado.verde(texto);
      case 'cancelado':
        return ChipEstado.rojo(texto);
      case 'creado':
      case 'buscando_conductor':
      case 'reservado':
        return ChipEstado.naranja(texto);
      default:
        return ChipEstado.azul(texto);
    }
  }

  static const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  /// "19 oct · 2:14 p. m." (hora local); '' si no viene.
  String _fechaCorta(String? iso) {
    final dt = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    return '${dt.day} ${_meses[dt.month - 1]} · ${hora12(dt)}';
  }

  @override
  Widget build(BuildContext context) {
    final id = (_trip?['_id'] ?? _trip?['id'] ?? widget.tripId).toString();
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: ColoresApp.textoOscuro),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_trip == null ? 'Detalle del envío' : 'Envío #$id',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
            if (_trip != null && _trip!['createdAt'] != null)
              Text(_fechaCorta(_trip!['createdAt'] as String?),
                  style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario, fontFeatures: cifrasTabulares)),
          ],
        ),
        shape: const Border(bottom: BorderSide(color: ColoresApp.borde)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _trip == null && _error != null
              ? ErrorCarga(titulo: 'No pudimos cargar el viaje', detalle: _error, onReintentar: _load)
          : _trip == null
              ? const Center(child: Text('Viaje no encontrado', style: TextStyle(color: Colors.black45)))
              : LayoutBuilder(builder: (context, c) {
                  final dos = !widget.comoConductor && c.maxWidth >= 600;
                  final izq = <Widget>[
                      _chipEstado(_trip!['estado'] as String? ?? ''),
                      const SizedBox(height: 12),
                      _buildRouteSection(),
                      if (widget.comoConductor) ...[
                        if (_trip!['cliente'] != null) ...[
                          const SizedBox(height: 12),
                          _buildClienteSection(),
                        ],
                      ] else if (_trip!['conductor'] != null) ...[
                        const SizedBox(height: 12),
                        _buildConductorSection(),
                      ] else if (_reservaSinConductor) ...[
                        const SizedBox(height: 12),
                        _buildOfertasReservaSection(),
                      ],
                      if (_chipsInfo().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: _chipsInfo()),
                      ],
                      if (!widget.comoConductor) ..._avisoVehiculo(),
                  ];
                  final der = <Widget>[
                      const SizedBox(height: 12),
                      if (widget.comoConductor && _trip!['estado'] == 'finalizado') _buildGananciasSection() else _buildPagoSection(),
                      if (_reservaSinConductor && _trip!['avisoSinConductor'] == true) ...[
                        const SizedBox(height: 16),
                        const CajaAviso(
                          key: Key('reserva_aviso_sin_conductor'),
                          icono: Icons.hourglass_bottom_rounded,
                          texto: 'Nadie ha tomado tu reserva todavía. Puedes subir el precio o moverla a otro horario.',
                        ),
                        const SizedBox(height: 10),
                        BotonPrincipal(
                          key: const Key('reserva_subir_precio'),
                          texto: 'Subir precio',
                          cargando: _reprogramando,
                          onPressed: _reprogramando ? null : _subirPrecio,
                        ),
                      ],
                      if (_esReserva) ...[
                        const SizedBox(height: 10),
                        BotonSecundario(
                          key: const Key('reserva_reprogramar'),
                          texto: 'Reprogramar',
                          icono: Icons.edit_calendar_outlined,
                          cargando: _reprogramando,
                          onPressed: _reprogramando ? null : _reprogramar,
                        ),
                      ],
                      if (!widget.comoConductor && _trip!['estado'] == TripStatus.reservado) ...[
                        const SizedBox(height: 10),
                        BotonSecundario(
                          texto: 'Cancelar reserva',
                          icono: Icons.event_busy_outlined,
                          color: ColoresApp.rojo,
                          cargando: _cancelando,
                          onPressed: _cancelando ? null : _cancelarReserva,
                        ),
                      ],
                      if (!widget.comoConductor && _trip!['estado'] == 'finalizado' && !_rated) ...[
                        const SizedBox(height: 16),
                        _buildRatingSection(),
                      ],
                  ];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: dos
                        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: izq)),
                            const SizedBox(width: 16),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: der)),
                          ])
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [...izq, ...der]),
                  );
                }),
    );
  }

  Widget _buildRouteSection() {
    final origen = (_trip!['origen'] as Map<String, dynamic>?)?['direccion']?.toString() ?? '';
    final destino = (_trip!['destino'] as Map<String, dynamic>?)?['direccion']?.toString() ?? '';
    final programado = _trip!['tipoProgramacion'] == 'programada'
        ? formatoFechaHoraReserva(_trip!['fechaProgramada'] as String?, _trip!['horaProgramada'] as String?)
        : null;
    return TarjetaBlanca(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (programado != null) ...[
            Row(children: [
              const Icon(Icons.event_outlined, size: 16, color: ColoresApp.azul),
              const SizedBox(width: 6),
              const Text('Programado para', style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(programado,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro))),
            ]),
            const SizedBox(height: 12),
          ],
          _puntoRuta(esOrigen: true, titulo: 'Recogida', iso: _trip!['enCursoAt'] as String?, direccion: origen),
          const SizedBox(height: 14),
          _puntoRuta(
              esOrigen: false,
              titulo: 'Entrega',
              iso: (_trip!['completadoAt'] ?? _trip!['finalizadoAt']) as String?,
              direccion: destino),
        ],
      ),
    );
  }

  Widget _puntoRuta({required bool esOrigen, required String titulo, String? iso, required String direccion}) {
    final dt = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
    final partes = direccionCorta(direccion).split(', ');
    final detalle = partes.skip(1).join(', ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: esOrigen ? ColoresApp.verde : ColoresApp.rojo,
              shape: esOrigen ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: esOrigen ? null : BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dt == null ? titulo : '$titulo · ${hora12(dt)}',
                style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario, fontFeatures: cifrasTabulares)),
            const SizedBox(height: 2),
            Text(partes.first, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
            if (detalle.isNotEmpty)
              Text(detalle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario)),
          ]),
        ),
      ],
    );
  }

  /// Viaje / ayuda / total. Sin ayuda solo va el total (no hay qué desglosar).
  Widget _buildPagoSection() {
    final estimado = _trip!['precioEstimado'] as num?;
    final precioFinal = _trip!['precioFinal'] as num?;
    final total = precioFinal ?? estimado;
    final ayuda = montoAyudaDe(_trip);
    final pagado = _trip!['estado'] == 'finalizado';
    final motivo = _trip!['motivoCancelacion'] as String?;
    return TarjetaBlanca(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (estimado != null && precioFinal != null && estimado != precioFinal)
            _infoRow('Precio publicado', formatearPesos(estimado)),
          if (ayuda > 0 && total != null) ...[
            _infoRow('Viaje acordado', formatearPesos(total - ayuda)),
            _infoRow('Ayuda para cargar y descargar', formatearPesos(ayuda)),
            if (textoChipAyuda(_trip) != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(textoChipAyuda(_trip)!, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
              ),
          ],
          if (_trip!['receptorNombre'] != null) _infoRow('Recibe', _trip!['receptorNombre'] as String),
          if (_trip!['receptorTelefono'] != null) _infoRow('Teléfono de quien recibe', _trip!['receptorTelefono'] as String),
          if (motivo != null) _infoRow('Motivo cancelación', motivo),
          const Divider(height: 18, color: ColoresApp.divisor),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                  child: Text(pagado ? 'Total pagado al conductor' : 'Total',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro))),
              const SizedBox(width: 8),
              Text(formatearPesos(total),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro, fontFeatures: cifrasTabulares)),
            ],
          ),
          if (pagado && !widget.comoConductor)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('El pago se hace directo al conductor.',
                  style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
            ),
        ],
      ),
    );
  }

  /// "Pediste X · llegó Y" cuando el vehículo del conductor no es el pedido.
  List<Widget> _avisoVehiculo() {
    final conductor = _trip!['conductor'] as Map<String, dynamic>?;
    final veh = conductor?['vehiculo'] as Map<String, dynamic>?;
    final pedido = nombreVehiculoSiHay(_trip!['tipoVehiculoRequerido']);
    final llego = nombreVehiculoSiHay(veh?['tipo'] ?? conductor?['tipoVehiculo']);
    if (pedido.isEmpty || llego.isEmpty || pedido == llego) return const [];
    return [
      const SizedBox(height: 12),
      CajaAviso(
        key: const Key('aviso_vehiculo_distinto'),
        icono: Icons.warning_amber_rounded,
        texto: 'Pediste $pedido · llegó $llego',
      ),
    ];
  }

  /// Chips: tipo de carga, vehículo pedido y "Calificaste N ★".
  List<Widget> _chipsInfo() {
    final carga = _trip!['descripcion'] as String?;
    final vehiculo = nombreVehiculoSiHay(_trip!['tipoVehiculoRequerido']);
    return [
      if (etiquetaTipoCarga(_trip) != null) _chipGris(etiquetaTipoCarga(_trip)!),
      if (carga != null && carga.isNotEmpty) _chipGris(carga),
      if (vehiculo.isNotEmpty) _chipGris(vehiculo),
      if (!widget.comoConductor && _rated && _rating > 0) _chipGris('Calificaste $_rating ★'),
    ];
  }

  Widget _chipGris(String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: const Color(0xFFF1F4F8), borderRadius: BorderRadius.circular(999)),
      child: Text(texto, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: ColoresApp.textoOscuro)),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: ColoresApp.textoSecundario))),
          const SizedBox(width: 8),
          Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro, fontFeatures: cifrasTabulares))),
        ],
      ),
    );
  }

  Widget _buildConductorSection() {
    final conductor = _trip!['conductor'] as Map<String, dynamic>;
    final nombre = conductor['nombre'] as String? ?? '';
    final veh = conductor['vehiculo'] as Map<String, dynamic>?;
    final tipo = nombreVehiculoSiHay(veh?['tipo'] ?? conductor['tipoVehiculo']);
    final placa = (veh?['placa'] ?? conductor['placa'])?.toString() ?? '';
    final calif = etiquetaCalificacionConductor(conductor);
    final sub = [if (tipo.isNotEmpty) tipo, calif == 'Nuevo' ? calif : '$calif ★'].join(' · ');
    return TarjetaBlanca(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: ColoresApp.azulTenue,
              child: Text(_initials(nombre), style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.azul)),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nombre, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
            ])),
            if (placa.isNotEmpty) ...[const SizedBox(width: 8), _chipPlaca(placa)],
          ]),
          if (_esReserva) ..._reservaConductorExtra(),
        ],
      ),
    );
  }

  Widget _chipPlaca(String placa) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: ColoresApp.placaFondo, borderRadius: BorderRadius.circular(6)),
      child: Text(placa.toUpperCase(),
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: ColoresApp.placaTexto, letterSpacing: 1, fontFeatures: cifrasTabulares)),
    );
  }

  /// Reserva asignada: solo chat. La ubicación y el teléfono llegan con el
  /// rastreo, cuando el servidor la active 45 min antes de la recogida.
  List<Widget> _reservaConductorExtra() {
    return [
      const SizedBox(height: 10),
      const Text('Verás su ubicación 45 min antes de la recogida.', style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
      const SizedBox(height: 12),
      BotonPrincipal(
        key: const Key('reserva_chat'),
        texto: 'Chat con el conductor',
        icono: Icons.chat_bubble_outline_rounded,
        alto: 44,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(trip: _trip!))),
      ),
    ];
  }


  Widget _buildOfertasReservaSection() {
    return _tarjeta('Ofertas para tu reserva', [
      if (_ofertas.isEmpty)
        const Text('Todavía no hay ofertas. Te avisamos cuando llegue una.', style: TextStyle(fontSize: 13, color: Colors.black45))
      else
        for (final o in _ofertas) _ofertaRow(o),
    ]);
  }

  Widget _ofertaRow(Map<String, dynamic> o) {
    final id = (o['_id'] ?? o['id'])?.toString();
    final conductor = o['conductor'] as Map<String, dynamic>? ?? const {};
    final monto = num.tryParse(o['monto']?.toString() ?? '') ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(conductor['nombre'] as String? ?? 'Conductor', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${_vehiculoTexto(conductor)} - ${etiquetaCalificacionConductor(conductor)}',
              style: const TextStyle(fontSize: 12, color: Colors.black45)),
          Text(formatearPesos(monto),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro, fontFeatures: cifrasTabulares)),
        ])),
        const SizedBox(width: 8),
        SizedBox(
          width: 100,
          child: BotonPrincipal(
            key: Key('reserva_aceptar_$id'),
            texto: 'Aceptar',
            alto: 40,
            cargando: _aceptandoId == id,
            onPressed: _aceptandoId == null ? () => _aceptarOferta(o) : null,
          ),
        ),
      ]),
    );
  }

  Widget _buildGananciasSection() {
    final precio = (_trip!['precioFinal'] ?? _trip!['precioEstimado']) as num? ?? 0;
    final ayuda = montoAyudaDe(_trip);
    // Comisión: 10 % del viaje sin la ayuda (misma regla del backend).
    final comision = comisionViaje(precio, montoAyuda: ayuda, comisionServidor: _trip!['comision'] as num?);
    return _tarjeta('Tus ganancias', [
      _infoRow('Precio del viaje', formatearPesos(precio - ayuda)),
      if (ayuda > 0) _infoRow('Ayuda (sin comisión)', formatearPesos(ayuda)),
      _infoRow('Comisión (10 %)', '- ${formatearPesos(comision)}'),
      const Divider(height: 16),
      _infoRow('Ganancia neta', formatearPesos(precio - comision)),
    ]);
  }

  Widget _buildClienteSection() {
    final cliente = _trip!['cliente'] as Map<String, dynamic>;
    final nombre = cliente['nombre'] as String? ?? '';
    final Widget accion;
    if (_reportado) {
      accion = const Row(children: [
        Icon(Icons.check_circle_outline, size: 16, color: Colors.black45),
        SizedBox(width: 6),
        Expanded(child: Text('Ya reportaste este viaje', style: TextStyle(fontSize: 13, color: Colors.black45))),
      ]);
    } else if (_dentroDelPlazoParaReportar) {
      accion = SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _reportarCliente,
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: const Text('Reportar cliente', style: TextStyle(fontWeight: FontWeight.w600)),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFEF4444),
            side: const BorderSide(color: Color(0xFFFECACA)),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
    } else {
      accion = const Text(
        'Puedes reportar hasta ${ViajeDetalleScreen.minutosParaReportar} minutos después de cerrar el viaje. '
        'Si necesitas ayuda, escribe a soporte.',
        style: TextStyle(fontSize: 12, color: Colors.black45),
      );
    }
    return _tarjeta('Cliente', [
      Row(children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: const Color(0xFFE0E0E0),
          child: Text(_initials(nombre), style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(nombre, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
      const SizedBox(height: 12),
      accion,
    ]);
  }

  Widget _tarjeta(String titulo, List<Widget> hijos) {
    return TarjetaBlanca(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ColoresApp.textoSecundario)),
          const SizedBox(height: 10),
          ...hijos,
        ],
      ),
    );
  }

  String _vehiculoTexto(Map<String, dynamic> conductor) {
    // Tolerante a dos formas: `tipoVehiculo`/`placa` planos o
    // anidados en `vehiculo: {tipo, placa}` (forma usada en ofertas).
    final veh = conductor['vehiculo'] as Map<String, dynamic>?;
    final tipo = nombreVehiculoSiHay(veh?['tipo'] ?? conductor['tipoVehiculo']);
    final placa = (veh?['placa'] ?? conductor['placa'])?.toString() ?? '';
    if (tipo.isEmpty && placa.isEmpty) return '';
    return [tipo, placa].where((s) => s.isNotEmpty).join(' · ');
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Widget _buildRatingSection() {
    return _tarjeta('Calificar viaje', [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(5, (i) {
          final star = i + 1;
          return IconButton(
            icon: Icon(star <= _rating ? Icons.star_rounded : Icons.star_border_rounded, color: ColoresApp.estrella, size: 36),
            onPressed: () => setState(() => _rating = star),
          );
        }),
      ),
      const SizedBox(height: 4),
      BotonPrincipal(texto: 'Enviar calificación', alto: 44, onPressed: _rating > 0 ? _calificar : null),
    ]);
  }
}
