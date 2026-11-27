import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/formato_dinero.dart';
import '../../core/formato_hora.dart';
import '../../services/api/driver_service.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../../widgets/error_carga.dart';
import '../shared/ui_compartida.dart';

/// Central GV: cuota fija del repartidor. Muestra si está pagada, a dónde
/// pagar (Nequi de la central) y deja subir la foto del comprobante, que la
/// central aprueba o rechaza desde el panel.
class MiCuotaScreen extends StatefulWidget {
  const MiCuotaScreen({super.key});

  @override
  State<MiCuotaScreen> createState() => _MiCuotaScreenState();
}

class _MiCuotaScreenState extends State<MiCuotaScreen> {
  Map<String, dynamic>? _cuota;
  bool _cargando = true;
  bool _error = false;
  bool _subiendo = false;
  final _referencia = TextEditingController();
  Timer? _sondeo;

  @override
  void initState() {
    super.initState();
    _cargar();
    // Mientras el comprobante está en revisión, se consulta cada 20 s.
    _sondeo = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_estadoComprobante == 'pendiente') _cargar(silencioso: true);
    });
  }

  @override
  void dispose() {
    _sondeo?.cancel();
    _referencia.dispose();
    super.dispose();
  }

  String? get _estadoComprobante => (_cuota?['comprobante'] as Map?)?['estado'] as String?;

  Future<void> _cargar({bool silencioso = false}) async {
    if (!silencioso) setState(() { _cargando = true; _error = false; });
    try {
      final c = await DriverService.getMiCuota();
      if (mounted) setState(() { _cuota = c; _cargando = false; _error = false; });
    } catch (_) {
      if (mounted && !silencioso) setState(() { _cargando = false; _error = true; });
    }
  }

  Future<void> _subir(ImageSource fuente) async {
    if (_subiendo) return;
    final foto = await ImagePicker().pickImage(source: fuente, maxWidth: 1600, maxHeight: 1600, imageQuality: 75);
    if (foto == null || !mounted) return;
    setState(() => _subiendo = true);
    try {
      final bytes = await foto.readAsBytes();
      // image_picker la recomprime a JPEG → extensión .jpg.
      await DriverService.subirComprobanteCuota(
        bytes,
        'cuota_${DateTime.now().millisecondsSinceEpoch}.jpg',
        referencia: _referencia.text,
      );
      _referencia.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comprobante enviado. La central lo revisará en breve.')),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e is ApiException ? e.message : 'No se pudo enviar el comprobante. Intenta de nuevo.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _subiendo = false);
      await _cargar(silencioso: true);
    }
  }

  void _elegirFuente() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              subtitle: const Text('Captura del pago en Nequi o del banco'),
              onTap: () { Navigator.pop(ctx); _subir(ImageSource.gallery); },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () { Navigator.pop(ctx); _subir(ImageSource.camera); },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(title: const Text('Mi cuota')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _error
              ? ErrorCarga(titulo: 'No se pudo cargar tu cuota', onReintentar: _cargar)
              : RefreshIndicator(onRefresh: _cargar, child: _contenido()),
      bottomNavigationBar: (!_cargando && !_error && _puedeSubir)
          ? BarraInferiorFija(
              child: BotonPrincipal(
                texto: _estadoComprobante == 'rechazado' ? 'Subir otro comprobante' : 'Subir comprobante',
                icono: Icons.upload_file,
                cargando: _subiendo,
                onPressed: _subiendo ? null : _elegirFuente,
              ),
            )
          : null,
    );
  }

  bool get _pagada => _cuota?['pagada'] == true;
  bool get _puedeSubir => !_pagada && _estadoComprobante != 'pendiente';

  Widget _contenido() {
    final c = _cuota ?? const {};
    if (c['aplica'] == false) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [Text('Tu central no cobra cuota a los repartidores. No tienes nada que pagar.')],
      );
    }
    final mensual = c['modo'] == 'mensual';
    final semanal = c['modo'] == 'semanal';
    final pagarA = (c['pagarA'] as Map?) ?? const {};
    final nequi = (pagarA['nequiNumero'] ?? '').toString();
    final titular = (pagarA['nequiNombre'] ?? '').toString();
    final comp = c['comprobante'] as Map?;

    return ListView(
      padding: const EdgeInsets.all(16),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        _estado(mensual, semanal),
        const SizedBox(height: 12),
        TarjetaBlanca(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(mensual ? 'Mensualidad' : semanal ? 'Cuota de la semana' : 'Cuota del día', style: const TextStyle(color: ColoresApp.textoSecundario)),
              const SizedBox(height: 4),
              Text(formatearPesosDe(c['valor']), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Periodo: ${c['periodo'] ?? '-'}', style: const TextStyle(color: ColoresApp.textoSecundario)),
              const SizedBox(height: 8),
              const Text('Es una cuota fija: no se cobra comisión por pedido. Sin la cuota del periodo no recibes pedidos.'),
            ],
          ),
        ),
        if (!_pagada && nequi.isNotEmpty) ...[
          const SizedBox(height: 12),
          TarjetaBlanca(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Paga por Nequi a la central', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(nequi, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 1)),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copiar'),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: nequi));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Número copiado')));
                      },
                    ),
                  ],
                ),
                if (titular.isNotEmpty) Text('A nombre de $titular', style: const TextStyle(color: ColoresApp.textoSecundario)),
                const SizedBox(height: 8),
                const Text('Luego sube aquí la captura del pago.'),
              ],
            ),
          ),
        ],
        if (comp != null && comp['estado'] == 'rechazado' && !_pagada) ...[
          const SizedBox(height: 12),
          TarjetaBlanca(
            colorBorde: ColoresApp.rojo,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tu comprobante fue rechazado', style: TextStyle(fontWeight: FontWeight.w600, color: ColoresApp.rojo)),
                const SizedBox(height: 4),
                Text('Motivo: ${comp['motivoRechazo'] ?? '-'}'),
                const SizedBox(height: 4),
                const Text('Revisa el pago y sube un comprobante nuevo.'),
              ],
            ),
          ),
        ],
        if (_puedeSubir) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _referencia,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Referencia del pago (opcional)',
              hintText: 'Ej.: M4567123',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _estado(bool mensual, [bool semanal = false]) {
    final comp = _cuota?['comprobante'] as Map?;
    if (_pagada) {
      final fecha = _cuota?['pagadoAt'];
      return _banda(
        Icons.check_circle,
        ColoresApp.verde,
        'Cuota al día',
        fecha == null ? 'Ya puedes recibir pedidos.' : 'Pagada ${_cuando(fecha)}. Ya puedes recibir pedidos.',
      );
    }
    if (comp?['estado'] == 'pendiente') {
      return _banda(
        Icons.hourglass_top,
        ColoresApp.naranja,
        'Comprobante en revisión',
        'Lo enviaste ${_cuando(comp?['subidoAt'])}. Te avisamos cuando la central lo valide.',
      );
    }
    return _banda(
      Icons.error_outline,
      ColoresApp.rojo,
      mensual ? 'Mensualidad pendiente' : semanal ? 'Cuota semanal pendiente' : 'Cuota del día pendiente',
      'Paga y sube el comprobante para empezar a recibir pedidos.',
    );
  }

  Widget _banda(IconData icono, Color color, String titulo, String detalle) {
    return TarjetaBlanca(
      colorBorde: color,
      child: Row(
        children: [
          Icon(icono, color: color, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 16)),
                const SizedBox(height: 2),
                Text(detalle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "hoy a las 2:05 p. m." o "el 3/12 a las 2:05 p. m."
String _cuando(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  final hoy = DateTime.now();
  final mismoDia = d.year == hoy.year && d.month == hoy.month && d.day == hoy.day;
  return mismoDia ? 'hoy a las ${hora12(d)}' : 'el ${d.day}/${d.month} a las ${hora12(d)}';
}
