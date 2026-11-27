import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../../contracts/ayuda.dart' show pisosAyuda;
import '../../core/formato_dinero.dart';
import '../../services/api_client.dart';
import '../../widgets/error_carga.dart';
import '../shared/ui_compartida.dart';
import '../user/auth_estilos.dart' show AvisoErrorAuth;

/// "Mi tarifa de ayuda": lo que el conductor cobra por ayudar a cargar y
/// descargar según el piso. Se usa para prellenar la ayuda en sus ofertas.
class TarifaAyudaScreen extends StatefulWidget {
  const TarifaAyudaScreen({super.key});

  @override
  State<TarifaAyudaScreen> createState() => _TarifaAyudaScreenState();
}

class _TarifaAyudaScreenState extends State<TarifaAyudaScreen> {
  final _ctrls = {for (final p in pisosAyuda.keys) p: TextEditingController()};
  bool _cargando = true;
  bool _guardando = false;
  Object? _errorCarga;
  String? _error;
  bool _esPorDefecto = false;
  num? _min;
  num? _max;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    try {
      final r = await ApiClient.instance.getTarifaAyuda();
      final tarifa = r['tarifa'] is Map ? r['tarifa'] as Map : const {};
      final limites = r['limites'] is Map ? r['limites'] as Map : const {};
      for (final e in _ctrls.entries) {
        e.value.text = (montoDe(tarifa['piso${e.key}']) ?? 0).toInt().toString();
      }
      if (!mounted) return;
      setState(() {
        _esPorDefecto = r['esPorDefecto'] == true;
        _min = montoDe(limites['min']);
        _max = montoDe(limites['max']);
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarga = e;
        _cargando = false;
      });
    }
  }

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ApiClient.instance.setTarifaAyuda({
        for (final e in _ctrls.entries) 'piso${e.key}': int.tryParse(e.value.text) ?? 0,
      });
      if (!mounted) return;
      setState(() => _esPorDefecto = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tarifa guardada')));
    } catch (e) {
      // 422 del servidor: el mensaje dice qué valor se salió del rango.
      if (mounted) setState(() => _error = mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(title: const Text('Mi tarifa de ayuda')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _errorCarga != null
              ? ErrorCarga(
                  titulo: 'No se pudo cargar tu tarifa',
                  detalle: mensajeDeError(_errorCarga!),
                  onReintentar: _cargar,
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Lo que cobras por ayudar a cargar y descargar, según el piso. '
                      'Se propone en tus ofertas y puedes cambiarlo en cada una.',
                      style: TextStyle(fontSize: 13, color: ColoresApp.textoSecundario),
                    ),
                    if (_esPorDefecto) ...[
                      const SizedBox(height: 12),
                      const CajaAviso(texto: 'Estás usando la tarifa por defecto. Ajústala a lo que cobras.'),
                    ],
                    const SizedBox(height: 16),
                    TarjetaBlanca(
                      child: Column(children: [
                        for (final e in pisosAyuda.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: TextField(
                              key: Key('tarifa_piso${e.key}'),
                              controller: _ctrls[e.key],
                              enabled: !_guardando,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: InputDecoration(labelText: e.value, prefixText: '\$ '),
                            ),
                          ),
                      ]),
                    ),
                    if (_min != null && _max != null) ...[
                      const SizedBox(height: 8),
                      Text('Entre ${formatearPesos(_min)} y ${formatearPesos(_max)}',
                          style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      AvisoErrorAuth(mensaje: _error!),
                    ],
                    const SizedBox(height: 20),
                    BotonPrincipal(texto: 'Guardar', cargando: _guardando, onPressed: _guardando ? null : _guardar),
                  ],
                ),
    );
  }
}
