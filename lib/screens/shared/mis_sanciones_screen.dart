import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/navegador_global.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../../services/api_client.dart';
import '../../widgets/error_carga.dart';
import '../cliente/pagos_screen.dart';
import '../conductor/earnings_screen.dart';
import '../conductor/mi_cuota_screen.dart';
import '../../core/modo_domicilios.dart';
import 'ui_compartida.dart';

/// Abre "Mis sanciones" sin `BuildContext` (push `sancion`, diálogo de
/// `SANCION_ACTIVA`). Reintenta si el navegador raíz aún no existe.
void abrirSancionesGlobal({int intentos = 20}) {
  if (ApiClient.instance.token == null) return;
  final nav = navegadorGlobal.currentState;
  if (nav == null) {
    if (intentos <= 0) return;
    Timer(const Duration(milliseconds: 500), () => abrirSancionesGlobal(intentos: intentos - 1));
    return;
  }
  nav.push(MaterialPageRoute(builder: (_) => const MisSancionesScreen()));
}

/// Push `deuda_recordatorio`/`cuota_comprobante`: Pagos (cliente), Ganancias
/// (conductor) o Mi cuota (repartidor de Central GV).
void abrirPagosGlobal() {
  final nav = navegadorGlobal.currentState;
  if (nav == null || ApiClient.instance.token == null) return;
  nav.push(MaterialPageRoute(
    builder: (_) => ApiClient.instance.rol == 'cliente'
        ? const PagosScreen()
        : (kModoDomicilios ? const MiCuotaScreen() : const EarningsScreen()),
  ));
}

bool _dialogoSancionAbierto = false;

/// Diálogo global de un 403 `SANCION_ACTIVA` (lo conecta `main.dart` al
/// `HttpClient`). Un solo diálogo a la vez aunque varias peticiones fallen.
void mostrarDialogoSancionActiva(String mensaje) {
  final ctx = navegadorGlobal.currentContext;
  if (ctx == null || _dialogoSancionAbierto) return;
  _dialogoSancionAbierto = true;
  showDialog<void>(
    context: ctx,
    builder: (d) => DialogoApp(
      icono: Icons.gavel_rounded,
      colorIcono: ColoresApp.rojo,
      titulo: 'Cuenta sancionada',
      cuerpo: mensaje,
      textoPrincipal: 'Ver y apelar',
      onPrincipal: () {
        Navigator.pop(d);
        abrirSancionesGlobal();
      },
      textoSecundario: 'Cerrar',
      onSecundario: () => Navigator.pop(d),
    ),
  ).whenComplete(() => _dialogoSancionAbierto = false);
}

class MisSancionesScreen extends StatefulWidget {
  const MisSancionesScreen({super.key});

  @override
  State<MisSancionesScreen> createState() => _MisSancionesScreenState();
}

class _MisSancionesScreenState extends State<MisSancionesScreen> {
  List<Map<String, dynamic>>? _sanciones;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final l = await ApiClient.instance.getSanciones();
      if (mounted) setState(() => _sanciones = l);
    } catch (e) {
      if (mounted) setState(() => _error = mensajeDeError(e));
    }
  }

  static String _fecha(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _apelar(Map<String, dynamic> s) async {
    final ok = await mostrarHojaApp<bool>(context, builder: (_) => HojaApelacion(sancion: s));
    if (ok == true) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Apelación enviada')));
      }
      _cargar();
    }
  }

  Widget _chip(String estado) {
    switch (estado) {
      case 'activa':
        return const ChipEstado.rojo('Activa');
      case 'apelada':
        return const ChipEstado.naranja('En revisión');
      default:
        return ChipEstado.azul(estado.isEmpty ? 'Cerrada' : '${estado[0].toUpperCase()}${estado.substring(1)}');
    }
  }

  Widget _tarjeta(Map<String, dynamic> s) {
    final estado = s['estado']?.toString() ?? '';
    final hasta = _fecha(s['hasta']?.toString());
    final apelacion = s['apelacion']?.toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TarjetaBlanca(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(s['tipoLabel']?.toString() ?? s['tipo']?.toString() ?? 'Sanción',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
            ),
            _chip(estado),
          ]),
          const SizedBox(height: 8),
          Text(s['motivo']?.toString() ?? '', style: const TextStyle(fontSize: 14, color: ColoresApp.textoSecundario)),
          const SizedBox(height: 8),
          Text(
            hasta.isNotEmpty ? 'Vigente hasta $hasta' : 'Sin fecha de fin',
            style: const TextStyle(fontSize: 12, color: ColoresApp.grisClaro),
          ),
          if (apelacion != null && apelacion.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Tu apelación: $apelacion', style: const TextStyle(fontSize: 12, color: ColoresApp.grisClaro)),
          ],
          if (estado == 'activa') ...[
            const SizedBox(height: 12),
            BotonPrincipal(texto: 'Apelar', alto: 44, onPressed: () => _apelar(s)),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget cuerpo;
    if (_error != null) {
      cuerpo = ErrorCarga(titulo: 'No se pudieron cargar tus sanciones', detalle: _error, onReintentar: _cargar);
    } else if (_sanciones == null) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (_sanciones!.isEmpty) {
      cuerpo = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No tienes sanciones. ¡Sigue así!', textAlign: TextAlign.center),
        ),
      );
    } else {
      cuerpo = RefreshIndicator(
        onRefresh: _cargar,
        child: ListView(padding: const EdgeInsets.all(16), children: _sanciones!.map(_tarjeta).toList()),
      );
    }
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(title: const Text('Mis sanciones')),
      body: cuerpo,
    );
  }
}

/// Hoja para apelar una sanción (mínimo 20 caracteres, como el servidor).
class HojaApelacion extends StatefulWidget {
  final Map<String, dynamic> sancion;
  const HojaApelacion({super.key, required this.sancion});

  @override
  State<HojaApelacion> createState() => _HojaApelacionState();
}

class _HojaApelacionState extends State<HojaApelacion> {
  final _texto = TextEditingController();
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _falla(String mensaje) {
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _error = mensaje;
    });
  }

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (t.length < 20) {
      setState(() => _error = 'Cuéntanos qué pasó (mínimo 20 caracteres)');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ApiClient.instance.apelarSancion(widget.sancion['id'], t);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      // 422 (texto), 404 y 409 traen su mensaje del servidor.
      _falla(e.message);
    } catch (e) {
      _falla(mensajeDeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      const TituloHoja(titulo: 'Apelar sanción', detalle: 'Cuéntanos qué pasó. Gerencia lo revisará.'),
      const SizedBox(height: 12),
      TextField(
        controller: _texto,
        enabled: !_enviando,
        minLines: 4,
        maxLines: 6,
        maxLength: 1000,
        decoration: InputDecoration(border: const OutlineInputBorder(), hintText: 'Mínimo 20 caracteres', errorText: _error),
      ),
      const SizedBox(height: 12),
      BotonPrincipal(texto: 'Enviar apelación', cargando: _enviando, onPressed: _enviando ? null : _enviar),
    ]);
  }
}
