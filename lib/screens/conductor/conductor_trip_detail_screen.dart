import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../contracts/tipo_carga.dart' show etiquetaTipoCarga;
import '../../contracts/solicitud.dart' show esReservaProgramada, segundosRestantesSolicitud;
import '../../contracts/cierre.dart' show distanciaKm;
import '../../contracts/trip_status.dart';
import '../../services/api_client.dart';
import '../../services/server_clock.dart';
import '../../services/socket_service_client.dart';
import '../../services/solicitudes_disponibles_service.dart';
import '../../contracts/ayuda.dart';
import 'hacer_oferta_screen.dart';
import 'oferta_enviada_screen.dart';
import '../cliente/rastreo_ui.dart' show formatoFechaHoraReserva;
import '../../core/direccion_corta.dart';
import '../../core/formato_dinero.dart';
import '../shared/ui_compartida.dart';
import '../../widgets/vehiculo_mapa.dart' show nombreVehiculoSiHay;

export '../../contracts/solicitud.dart' show busquedaTimeoutMin, segundosRestantesSolicitud;


class ConductorTripDetailScreen extends StatefulWidget {
  final Map<String, dynamic> trip;
  const ConductorTripDetailScreen({super.key, required this.trip});

  @override
  State<ConductorTripDetailScreen> createState() => _ConductorTripDetailScreenState();
}

class _ConductorTripDetailScreenState extends State<ConductorTripDetailScreen> {
  bool _enviandoOferta = false;
  String? _placa;
  StreamSubscription<Map<String, dynamic>>? _tripStatusSub;
  StreamSubscription<Map<String, dynamic>>? _tripAcceptedSub;

  late int _secondsLeft;
  Timer? _expireTimer;


  @override
  void initState() {
    super.initState();
    // Hora del servidor: el reloj del teléfono puede estar desfasado.
    _secondsLeft = segundosRestantesSolicitud(widget.trip, ServerClock.ahora());
    _fetchProfile();
    _setupSocketListeners();
    // Una reserva no vence a los 15 min: la oferta vale 12 h.
    if (_esReserva) return;
    _expireTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 0) {
        t.cancel();
        if (mounted) {
          Navigator.of(context).maybePop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('La solicitud expiró')),
          );
        }
      } else {
        if (mounted) setState(() => _secondsLeft--);
      }
    });
  }

  void _setupSocketListeners() {
    final tripId = _tripId?.toString();

    _tripAcceptedSub = SocketServiceClient.instance.onTripAccepted.listen((data) {
      if (_matchTripId(data, tripId) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Este pedido fue asignado a otro repartidor.')),
        );
        Navigator.pop(context);
      }
    });

    _tripStatusSub = SocketServiceClient.instance.onTripStatus.listen((data) {
      if (_matchTripId(data, tripId)) {
        final estado = data['estado'] as String?;
        if (estado == TripStatus.cancelado && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Este pedido ya no está disponible.')),
          );
          Navigator.pop(context);
        }
      }
    });
  }

  bool _matchTripId(Map<String, dynamic> data, String? tripId) {
    final id = data['tripId']?.toString() ?? data['id']?.toString();
    return id == tripId;
  }

  Future<void> _fetchProfile() async {
    try {
      final profile = await ApiClient.instance.getProfile();
      final conductor = profile['conductor'] as Map<String, dynamic>?;
      if (conductor != null && mounted) {
        setState(() {
          _placa = conductor['placa'] as String?;
        });
      }
    } catch (e) {
      debugPrint('Error cargando perfil conductor: $e');
    }
  }

  @override
  void dispose() {
    _expireTimer?.cancel();
    _tripStatusSub?.cancel();
    _tripAcceptedSub?.cancel();
    super.dispose();
  }

  dynamic get _tripId => widget.trip['_id'] ?? widget.trip['id'];
  bool get _esReserva => esReservaProgramada(widget.trip);

  String get _timerLabel {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _showOfferSheet() async {
    if (_enviandoOferta) return;
    setState(() => _enviandoOferta = true);
    try {
      final precioEstimado = widget.trip['precioEstimado'];
      final ofertaInicial = _toNum(precioEstimado)?.toDouble() ?? 55000;
      final precioStr = precioEstimado != null ? _formatMonto(precioEstimado) : '\$50.000';
      final creada = await Navigator.push<OfertaCreada>(
        context,
        MaterialPageRoute(
          builder: (_) => HacerOfertaScreen(
            tripId: _tripId,
            precioCliente: precioStr,
            ofertaInicial: ofertaInicial,
            placa: _placa,
            requiereAyuda: requiereAyudaDe(widget.trip),
            ayudaSugerida: montoDe(widget.trip['ayudaSugerida']),
          ),
        ),
      );
      if (creada != null && mounted) {
        _tripStatusSub?.cancel();
        _tripAcceptedSub?.cancel();
        // La solicitud sigue en "Solicitudes disponibles" con la oferta
        // enviada (el backend la sigue devolviendo en GET /nearby).
        SolicitudesDisponiblesService.instance.registrarOferta(
          _tripId,
          monto: creada.montoValor ?? ofertaInicial,
          venceEn: creada.venceEn,
        );
        if (_esReserva) {
          // El cliente puede tardar horas: no se espera aquí.
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Oferta enviada. Te avisamos si el cliente la acepta (vale 12 h).'),
          ));
          Navigator.pop(context);
          return;
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => OfertaEnviadaScreen(
              montoOferta: creada.monto,
              tripId: _tripId,
              venceEn: creada.venceEn,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enviandoOferta = false);
    }
  }

  String _formatMonto(dynamic v) => formatearPesos(_toNum(v) ?? 0);

  @override
  Widget build(BuildContext context) {
    final t = widget.trip;
    final origen = t['origen'] as Map<String, dynamic>?;
    final destino = t['destino'] as Map<String, dynamic>?;
    final precio = _formatMonto(t['precioEstimado']);
    final carga = [etiquetaTipoCarga(t), '${t['descripcion'] ?? t['carga'] ?? ''}'.trim()].where((e) => e != null && e.isNotEmpty).join(' · ');
    final requerido = nombreVehiculoSiHay(t['tipoVehiculoRequerido']);
    final ayuda = montoAyudaDe(t);
    final conAyuda = requiereAyudaDe(t);
    final nombreReceptor = '${t['receptorNombre'] ?? ''}'.trim();
    final telReceptor = '${t['receptorTelefono'] ?? ''}'.trim();
    final cli = t['cliente'];
    final emp = cli is Map ? cli['empresa'] : null;
    final empresa = emp is Map && '${emp['nombre'] ?? ''}'.isNotEmpty ? '${emp['nombre']}' : null;
    final reserva = _esReserva
        ? (formatoFechaHoraReserva(t['fechaProgramada']?.toString(), t['horaProgramada']?.toString()) ?? 'Fecha por confirmar')
        : null;
    final kmDeTi = montoDe(t['distancia']);
    final minutos = montoDe(t['tiempoEstimado'])?.toInt();
    double? kmRecorrido;
    final oLat = montoDe(origen?['lat']), oLng = montoDe(origen?['lng']);
    final dLat = montoDe(destino?['lat']), dLng = montoDe(destino?['lng']);
    if (oLat != null && oLng != null && dLat != null && dLng != null) {
      kmRecorrido = distanciaKm(oLat.toDouble(), oLng.toDouble(), dLat.toDouble(), dLng.toDouble());
    }
    final pisoO = conAyuda ? pisosAyuda[montoDe(t['pisoOrigen'])?.toInt()] : null;
    final pisoD = conAyuda ? pisosAyuda[montoDe(t['pisoDestino'])?.toInt()] : null;
    final filas = <Widget>[
      if (requerido.isNotEmpty) _fila('Moto', requerido),
      if (carga.isNotEmpty) _fila('Paquete', carga),
      if (nombreReceptor.isNotEmpty) _fila('Recibe', telReceptor.isNotEmpty ? '$nombreReceptor · $telReceptor' : nombreReceptor),
      _fila('Cuándo', reserva ?? 'Ahora'),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Nueva solicitud',
          style: TextStyle(color: ColoresApp.textoOscuro, fontSize: 17, fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: ColoresApp.textoOscuro, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (t['urgente'] == true) ...[
                    _chip(Icons.priority_high_rounded, 'Urgente', ColoresApp.rojo),
                    const SizedBox(height: 10),
                  ],
                  _buildPriceCard(
                    precio,
                    ayuda: conAyuda && ayuda > 0 ? ayuda : null,
                    vehiculo: requerido,
                    pildoras: [
                      if (kmDeTi != null && kmDeTi > 0) 'A ${kmDeTi.toStringAsFixed(1)} km de ti',
                      if (kmRecorrido != null)
                        'Recorrido ${kmRecorrido.toStringAsFixed(1)} km${minutos != null ? ' · $minutos min' : ''}',
                    ],
                    empresa: empresa,
                  ),
                  const SizedBox(height: 12),
                  TarjetaBlanca(child: _buildRouteSection(origen, destino, pisoO, pisoD)),
                  const SizedBox(height: 12),
                  TarjetaBlanca(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Lo que pidió el cliente',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
                      if (conAyuda) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ColoresApp.naranjaFondo,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: ColoresApp.naranjaBorde),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('Ayuda para cargar',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ColoresApp.naranjaAviso)),
                            const SizedBox(height: 2),
                            Text(
                              'Recoge: ${pisoO ?? '—'} · Entrega: ${pisoD ?? '—'}',
                              style: const TextStyle(fontSize: 13, color: ColoresApp.naranjaAviso),
                            ),
                            if (ayuda > 0)
                              Text(
                                'Paga ${formatearPesos(ayuda)} aparte, no se cobra comisión',
                                style: const TextStyle(fontSize: 13, color: ColoresApp.naranjaAviso),
                              ),
                          ]),
                        ),
                      ],
                      for (final f in filas) ...[_buildDivider(), f],
                    ]),
                  ),
                  const SizedBox(height: 20),
                  _buildExpirationBanner(),
                ],
              ),
            ),
          ),
          _buildBottomButtons(),
        ],
      ),
    );
  }

  Widget _buildPriceCard(String precio,
      {num? ayuda, String vehiculo = '', List<String> pildoras = const [], String? empresa}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: ColoresApp.verdeFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresApp.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('EL CLIENTE OFRECE',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ColoresApp.textoSecundario)),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      precio,
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: ColoresApp.verde),
                    ),
                  ),
                  if (ayuda != null)
                    Text(
                      '+ ${formatearPesos(ayuda)} de ayuda (sin comisión)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ColoresApp.naranjaAviso),
                    ),
                ]),
              ),
              if (vehiculo.isNotEmpty) ...[
                const SizedBox(width: 8),
                _chip(Icons.local_shipping_outlined, vehiculo, ColoresApp.azul),
              ],
            ],
          ),
          if (pildoras.isNotEmpty || empresa != null) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in pildoras) _chip(Icons.near_me_outlined, p, ColoresApp.textoSecundario),
              if (empresa != null) _chip(Icons.verified, 'Empresa verificada · $empresa', ColoresApp.verde),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _buildRouteSection(Map<String, dynamic>? origen, Map<String, dynamic>? destino, String? pisoO, String? pisoD) {
    return Column(
      children: [
        _buildRouteRow(
          icon: Icons.circle,
          iconColor: ColoresApp.verde,
          label: 'RECOGE',
          piso: pisoO,
          value: direccionCorta(origen?['direccion'] as String? ?? 'Origen'),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 11),
          child: Column(
            children: List.generate(
              3,
              (_) => Container(
                width: 2,
                height: 5,
                margin: const EdgeInsets.symmetric(vertical: 2),
                color: ColoresApp.divisor,
              ),
            ),
          ),
        ),
        _buildRouteRow(
          icon: Icons.circle,
          iconColor: ColoresApp.rojo,
          label: 'ENTREGA',
          piso: pisoD,
          value: direccionCorta(destino?['direccion'] as String? ?? 'Destino'),
        ),
      ],
    );
  }

  Widget _buildRouteRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    String? piso,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, color: iconColor, size: 16)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ColoresApp.textoOscuro),
              ),
              if (piso != null)
                Text(piso, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
            ],
          ),
        ),
      ],
    );
  }


  Widget _chip(IconData icono, String texto, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(texto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color))),
        ]),
      );

  Widget _fila(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 90, child: Text(label, style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro))),
        ]),
      );

  Widget _buildDivider() => const Divider(color: ColoresApp.divisor, height: 1);

  Widget _buildExpirationBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: ColoresApp.naranjaFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresApp.naranjaBorde),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              _esReserva ? 'Reserva para' : 'La solicitud expirará en',
              style: const TextStyle(fontSize: 13, color: ColoresApp.naranjaAviso),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _esReserva
                ? (formatoFechaHoraReserva(widget.trip['fechaProgramada']?.toString(), widget.trip['horaProgramada']?.toString()) ?? 'Fecha por confirmar')
                : _timerLabel,
            style: TextStyle(
              fontSize: _esReserva ? 16 : 22,
              fontWeight: FontWeight.w700,
              color: ColoresApp.naranja,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons() {
    return Container(
      // Por encima de la barra de navegación del teléfono.
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ColoresApp.divisor)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _enviandoOferta ? null : () {
            if (_placa == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Cargando datos de tu moto, intenta en un momento...'),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 3),
                ),
              );
              return;
            }
            _showOfferSheet();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: ColoresApp.azul,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 0,
          ),
          child: _enviandoOferta
              ? const SizedBox(width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_placa == null) ...[
                      const SizedBox(width: 14, height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _placa == null ? 'Cargando...' : 'Hacer oferta',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  num? _toNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v;
    return num.tryParse(v.toString());
  }
}

/// Distancia origen→destino en línea recta cuando el backend no la manda.
String distanciaRectaTexto(Map<String, dynamic>? origen, Map<String, dynamic>? destino) {
  double? n(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
  final lat1 = n(origen?['lat']), lng1 = n(origen?['lng']);
  final lat2 = n(destino?['lat']), lng2 = n(destino?['lng']);
  if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) return '--';
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  final km = 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return '≈ ${km.toStringAsFixed(1)} km en línea recta';
}
