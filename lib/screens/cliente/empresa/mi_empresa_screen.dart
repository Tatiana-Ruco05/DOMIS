import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../contracts/trip_status.dart';
import '../../../core/formato_dinero.dart';
import '../../../core/formato_hora.dart';
import '../../../core/media.dart';
import '../../../core/guardar_descargas.dart';
import '../../../core/navegador_global.dart';
import '../../../services/api/empresa_service.dart';
import '../../../services/api_client.dart';
import '../../../services/map_config.dart';
import '../../../widgets/capa_vehiculos.dart';
import '../../../widgets/error_carga.dart';
import '../../../widgets/vehiculo_mapa.dart';
import '../../shared/ui_compartida.dart';
import '../viaje_detalle_screen.dart';
import 'registrar_empresa_screen.dart';

/// Un push `empresa_viaje` / `empresa_miembro` abre Mi empresa.
void abrirEmpresaGlobal({int intentos = 20}) {
  if (ApiClient.instance.token == null) return;
  final nav = navegadorGlobal.currentState;
  if (nav == null) {
    if (intentos <= 0) return;
    Timer(const Duration(milliseconds: 500), () => abrirEmpresaGlobal(intentos: intentos - 1));
    return;
  }
  nav.push(MaterialPageRoute(builder: (_) => const MiEmpresaScreen()));
}

/// Estado de mi empresa (GET /api/empresas/mia): el dueño ve código, equipo,
/// resumen del mes y reporte; el empleado, el nombre y "Salir de la empresa".
/// Cierra con `true` si cambió la pertenencia (salió de la empresa).
class MiEmpresaScreen extends StatefulWidget {
  const MiEmpresaScreen({super.key});

  @override
  State<MiEmpresaScreen> createState() => _MiEmpresaScreenState();
}

class _MiEmpresaScreenState extends State<MiEmpresaScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _ocupado = false;
  final _fichas = <Object?>{};
  List<Map<String, dynamic>> _enCurso = const [];
  Timer? _sondeo;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _sondeo?.cancel();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final d = await EmpresaService.mia();
      // El dueño ve la ficha completa (contacto, cédula y gasto); si falla, queda la lista de /mia.
      if ((d['empresa'] as Map?)?['esDueno'] == true) {
        try {
          d['miembros'] = await EmpresaService.miembros();
        } catch (_) {}
      }
      if (mounted) setState(() => _data = d);
      await _cargarViajes();
    } catch (e) {
      if (mounted) setState(() => _error = mensajeDeError(e));
    }
  }

  Future<void> _cargarViajes() async {
    final e = _empresa;
    if (e == null || e['esDueno'] != true || e['estado'] != 'aprobado') return;
    // Respaldo del socket: el dueño ve sus viajes abiertos al día (solo él los necesita).
    _sondeo ??= Timer.periodic(const Duration(seconds: 20), (_) => _cargarViajes());
    try {
      final v = await EmpresaService.viajesActivos();
      if (mounted) setState(() => _enCurso = v);
    } catch (_) {
      // Se conserva la lista anterior; el próximo sondeo reintenta.
    }
  }

  Map<String, dynamic>? get _empresa => (_data?['empresa'] as Map?)?.cast<String, dynamic>();
  List<Map<String, dynamic>> get _miembros => (_data?['miembros'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? const [];
  Map<String, dynamic>? get _resumen => (_data?['resumen'] as Map?)?.cast<String, dynamic>();

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<bool> _confirmar(String titulo, String cuerpo, String boton) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => DialogoApp(
        icono: Icons.warning_amber_rounded,
        colorIcono: ColoresApp.rojo,
        titulo: titulo,
        cuerpo: cuerpo,
        textoPrincipal: boton,
        colorPrincipal: ColoresApp.rojo,
        onPrincipal: () => Navigator.pop(ctx, true),
        textoSecundario: 'Cancelar',
      ),
    );
    return r == true;
  }

  Future<void> _accion(Future<void> Function() hacer, {String? ok, bool cerrar = false}) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      await hacer();
      if (!mounted) return;
      if (ok != null) _aviso(ok);
      if (cerrar) {
        Navigator.pop(context, true);
        return;
      }
      await _cargar();
    } catch (e) {
      if (mounted) _aviso(mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _salir() async {
    if (!await _confirmar('¿Salir de la empresa?', 'Tus próximos envíos ya no se contarán en el reporte de ${_empresa?['nombre']}.', 'Salir de la empresa')) return;
    await _accion(EmpresaService.salir, ok: 'Saliste de la empresa', cerrar: true);
  }

  Future<void> _quitar(Map<String, dynamic> m) async {
    final nombre = '${m['nombre'] ?? ''} ${m['apellido'] ?? ''}'.trim();
    if (!await _confirmar('¿Quitar a $nombre?', 'Ya no podrá pedir envíos a nombre de la empresa. Los viajes anteriores se conservan en el reporte.', 'Quitar')) return;
    await _accion(() => EmpresaService.quitarMiembro(m['id']), ok: '$nombre salió de la empresa');
  }

  String _nombreDe(Map<String, dynamic> m) => '${m['nombre'] ?? ''} ${m['apellido'] ?? ''}'.trim();

  Future<void> _aprobar(Map<String, dynamic> m) => _accion(() => EmpresaService.aprobarMiembro(m['id']), ok: '${_nombreDe(m)} ya puede pedir envíos');

  Future<void> _rechazar(Map<String, dynamic> m) async {
    if (!await _confirmar('¿Rechazar a ${_nombreDe(m)}?', 'No podrá pedir envíos a nombre de la empresa.', 'Rechazar')) return;
    await _accion(() => EmpresaService.rechazarMiembro(m['id']), ok: 'Solicitud rechazada');
  }

  Future<void> _nuevoCodigo() async {
    if (!await _confirmar('¿Generar código nuevo?', 'El código anterior deja de servir. Quienes ya están en el equipo no se afectan.', 'Generar código')) return;
    await _accion(EmpresaService.regenerarCodigo, ok: 'Código nuevo generado');
  }

  Future<void> _corregir() async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => RegistrarEmpresaScreen(inicial: _empresa)));
    if (ok == true && mounted) {
      _aviso('Enviamos tu empresa a revisión');
      await _cargar();
    }
  }

  String get _codigo => '${_empresa?['codigo'] ?? ''}';

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _codigo));
    if (mounted) _aviso('Código copiado');
  }

  Future<void> _compartir() {
    final texto = 'Únete a ${_empresa?['nombre']} en Central GV. En la app: Perfil > Unirme a una empresa, y usa este código: $_codigo';
    return launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(texto)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _descargar() async {
    final ahora = DateTime.now();
    final mes = '${_resumen?['mes'] ?? '${ahora.year}-${ahora.month.toString().padLeft(2, '0')}'}';
    await _accion(() async {
      final bytes = await EmpresaService.reporte(mes);
      await guardarEnDescargas('Central GV_reporte_empresa_$mes.pdf', bytes);
    }, ok: 'Reporte guardado en Descargas');
  }

  Widget _titulo(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      t,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro),
    ),
  );

  static const _gris = TextStyle(fontSize: 13, color: ColoresApp.textoSecundario);
  static String _viajes(Object? n) => n == 1 ? '1 viaje' : '${n ?? 0} viajes';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: ColoresApp.textoOscuro,
        scrolledUnderElevation: 0,
        shape: const Border(bottom: BorderSide(color: ColoresApp.borde)),
        title: const Text('Mi empresa', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: _data == null
          ? (_error != null ? ErrorCarga(titulo: 'No pudimos cargar tu empresa', detalle: _error, onReintentar: _cargar) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _cargar,
              child: ListView(padding: const EdgeInsets.all(16), children: _contenido()),
            ),
    );
  }

  List<Widget> _contenido() {
    final e = _empresa;
    if (e == null) return const [CajaAviso(texto: 'Tu cuenta no tiene una empresa.')];
    final estado = '${e['estado']}';
    final dueno = e['esDueno'] == true;
    return [
      TarjetaBlanca(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${e['nombre']}',
                    key: const Key('empresa_nombre'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                switch (estado) {
                  'aprobado' => const ChipEstado.verde('Empresa verificada', icono: Icons.verified),
                  'rechazado' => const ChipEstado.rojo('Rechazada'),
                  _ => const ChipEstado.naranja('En revisión'),
                },
              ],
            ),
            if (dueno) ...[const SizedBox(height: 8), Text(e['nit'] != null ? 'NIT ${e['nit']}' : 'NIT N/A · Emprendimiento', style: _gris)],
            if (dueno && e['direccion'] != null) Text('${e['direccion']}', style: _gris),
          ],
        ),
      ),
      if (estado == 'pendiente') ...[const SizedBox(height: 12), const CajaAviso(texto: 'Estamos revisando tus documentos. Te avisaremos cuando tu empresa esté aprobada.')],
      if (estado == 'rechazado') ...[
        const SizedBox(height: 12),
        CajaAviso(
          texto: 'No pudimos aprobar tu empresa${(e['notaRechazo'] ?? '').toString().isEmpty ? '.' : ': ${e['notaRechazo']}'}',
          icono: Icons.error_outline,
          color: ColoresApp.rojo,
          fondo: ColoresApp.rojoFondo,
        ),
        if (dueno) ...[const SizedBox(height: 12), BotonPrincipal(texto: 'Corregir y reenviar', icono: Icons.edit_outlined, onPressed: _corregir)],
      ],
      if (estado == 'aprobado' && dueno) ..._dueno(),
      if (estado == 'aprobado' && !dueno) ...[
        const SizedBox(height: 12),
        if (e['estadoMiembro'] == 'pendiente') ...[const CajaAviso(texto: 'Tu acceso está pendiente de aprobación del dueño.'), const SizedBox(height: 12)],
        const CajaAviso(texto: 'Tus envíos quedan a nombre de la empresa y salen en su reporte mensual.', icono: Icons.business_outlined, color: ColoresApp.azul, fondo: ColoresApp.azulTenue),
        const SizedBox(height: 16),
        BotonSecundario(texto: 'Salir de la empresa', icono: Icons.logout, color: ColoresApp.rojo, onPressed: _ocupado ? null : _salir),
      ],
    ];
  }

  static bool _pendiente(Map<String, dynamic> m) => m['estadoMiembro'] == 'pendiente';

  static String _viajesTxt(Object? n) => '${n ?? 0} ${n == 1 ? 'viaje' : 'viajes'}';

  Widget _avatar(Map<String, dynamic> m) {
    final url = resolveMediaUrl(m['avatar'] as String?);
    final n = _nombreDe(m);
    return CircleAvatar(
      radius: 22,
      backgroundColor: ColoresApp.azulTenue,
      foregroundImage: url == null ? null : NetworkImage(url),
      child: Text(
        n.isEmpty ? '?' : n[0].toUpperCase(),
        style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresApp.azul),
      ),
    );
  }

  Widget _ficha(Map<String, dynamic> m) {
    final ultimo = DateTime.tryParse('${m['ultimoViajeAt'] ?? ''}')?.toLocal();
    final enCurso = (m['enCurso'] as num?)?.toInt() ?? 0;
    final filas = <(String, String)>[
      ('Teléfono', '${m['telefono'] ?? 'Sin teléfono'}'),
      ('Correo', '${m['email'] ?? '—'}'),
      ('Cédula', '${m['cedula'] ?? 'Sin registrar'}'),
      ('Este mes', '${_viajesTxt(m['viajesMes'])} · ${formatearPesosDe(m['gastoMes'])}'),
      ('En total', '${_viajesTxt(m['viajesTotal'])} · ${formatearPesosDe(m['gastoTotal'])}'),
      ('Último viaje', ultimo == null ? 'Ninguno' : '${ultimo.day.toString().padLeft(2, '0')}/${ultimo.month.toString().padLeft(2, '0')}/${ultimo.year} ${hora12(ultimo)}'),
      ('En curso', enCurso == 0 ? 'Ninguno' : _viajesTxt(enCurso)),
    ];
    return Column(
      children: [
        for (final (k, v) in filas)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 96, child: Text(k, style: _gris)),
                Expanded(
                  child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Pendientes arriba, luego el resto en el orden del servidor.
  List<Map<String, dynamic>> get _miembrosOrdenados => [..._miembros.where(_pendiente), ..._miembros.where((m) => !_pendiente(m))];

  /// Viajes abiertos con mapa pequeño. Tocar una fila abre el detalle (el servidor deja al dueño leerlo).
  List<Widget> _viajesEnCurso() {
    final vehiculos = <VehiculoEnMapa>[];
    for (final v in _enCurso) {
      final c = v['conductor'];
      // El servidor manda lat/lng del conductor como texto ("2.44188"): se leen con tryParse.
      final lat = c is Map ? double.tryParse('${c['lat']}') : null;
      final lng = c is Map ? double.tryParse('${c['lng']}') : null;
      if (c is! Map || lat == null || lng == null) continue;
      vehiculos.add(VehiculoEnMapa(id: '${c['id']}', punto: LatLng(lat, lng), tipo: tipoVehiculoMapaDe('${c['tipoVehiculo'] ?? ''}'), tamano: 40));
    }
    return [
      _titulo('Viajes en curso'),
      if (_enCurso.isEmpty)
        const Text('No hay envíos abiertos en este momento.', key: Key('sin_viajes_en_curso'), style: _gris)
      else ...[
        if (vehiculos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 160,
                child: FlutterMap(
                  options: MapOptions(
                    initialCameraFit: vehiculos.length > 1 ? CameraFit.coordinates(coordinates: [for (final x in vehiculos) x.punto], padding: const EdgeInsets.all(40), maxZoom: 15) : null,
                    initialCenter: vehiculos.first.punto,
                    initialZoom: 14,
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom),
                  ),
                  children: [
                    TileLayer(urlTemplate: MapConfig.tileUrl, userAgentPackageName: 'co.centrallogisticagv.app'),
                    CapaVehiculos(vehiculos: vehiculos),
                  ],
                ),
              ),
            ),
          ),
        for (final v in _enCurso)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: Key('viaje_en_curso_${v['_id'] ?? v['id']}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                final id = v['_id'] ?? v['id'];
                if (id == null) return;
                Navigator.push(context, MaterialPageRoute(builder: (_) => ViajeDetalleScreen(tripId: id)));
              },
              child: TarjetaBlanca(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${(v['origen'] as Map?)?['direccion'] ?? ''} → ${(v['destino'] as Map?)?['direccion'] ?? ''}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                        ChipEstado.azul(TripStatus.label('${v['estado']}')),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Pidió: ${v['solicitante'] ?? ''}', style: _gris),
                    Text(v['conductor'] is Map ? 'Conductor: ${v['conductor']['nombre'] ?? ''} · ${v['conductor']['placa'] ?? ''}' : 'Buscando conductor', style: _gris),
                  ],
                ),
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> _dueno() {
    final r = _resumen;
    final porUsuario = (r?['porUsuario'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? const [];
    final conductores = (r?['conductores'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? const [];
    return [
      _titulo('Código de la empresa'),
      TarjetaBlanca(
        child: Column(
          children: [
            const Text('Tus empleados lo escriben en Perfil > Unirme a una empresa', style: _gris, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              _codigo,
              key: const Key('empresa_codigo'),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 3, color: ColoresApp.azul),
            ),
            const SizedBox(height: 14),
            BotonPrincipal(texto: 'Compartir por WhatsApp', icono: Icons.share_outlined, onPressed: _compartir),
            const SizedBox(height: 8),
            BotonSecundario(texto: 'Copiar', icono: Icons.copy_outlined, onPressed: _copiar),
            const SizedBox(height: 8),
            BotonSecundario(texto: 'Generar código nuevo', icono: Icons.refresh, onPressed: _ocupado ? null : _nuevoCodigo),
          ],
        ),
      ),
      ..._viajesEnCurso(),
      _titulo('Equipo'),
      for (final m in _miembrosOrdenados)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TarjetaBlanca(
            child: Column(
              children: [
                Row(
                  children: [
                    _avatar(m),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_nombreDe(m), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          if (m['telefono'] != null) Text('${m['telefono']}', style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
                          if (m.containsKey('viajesMes'))
                            Text('Este mes: ${_viajesTxt(m['viajesMes'])} · ${formatearPesosDe(m['gastoMes'])}', style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
                          if (_pendiente(m)) const Padding(padding: EdgeInsets.only(top: 4), child: ChipEstado.naranja('Pendiente')),
                        ],
                      ),
                    ),
                    if (m['esDueno'] == true)
                      const ChipEstado.azul('Dueño')
                    else if (!_pendiente(m))
                      TextButton(
                        onPressed: _ocupado ? null : () => _quitar(m),
                        style: TextButton.styleFrom(foregroundColor: ColoresApp.rojo),
                        child: const Text('Quitar'),
                      ),
                  ],
                ),
                if (m['esDueno'] != true && _pendiente(m))
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        key: Key('rechazar_${m['id']}'),
                        onPressed: _ocupado ? null : () => _rechazar(m),
                        style: TextButton.styleFrom(foregroundColor: ColoresApp.rojo),
                        child: const Text('Rechazar'),
                      ),
                      TextButton(key: Key('aprobar_${m['id']}'), onPressed: _ocupado ? null : () => _aprobar(m), child: const Text('Aprobar')),
                    ],
                  ),
                if (m.containsKey('viajesMes')) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: Key('ficha_${m['id']}'),
                      onPressed: () => setState(() => _fichas.contains(m['id']) ? _fichas.remove(m['id']) : _fichas.add(m['id'])),
                      icon: Icon(_fichas.contains(m['id']) ? Icons.expand_less : Icons.expand_more, size: 18),
                      label: Text(_fichas.contains(m['id']) ? 'Ocultar' : 'Ver ficha'),
                    ),
                  ),
                  if (_fichas.contains(m['id'])) _ficha(m),
                ],
              ],
            ),
          ),
        ),
      _titulo('Resumen del mes'),
      if (r == null)
        const Text('Todavía no hay envíos este mes.', style: _gris)
      else ...[
        TarjetaBlanca(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${r['viajes'] ?? 0}',
                      key: const Key('empresa_viajes'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    Text(r['viajes'] == 1 ? 'viaje' : 'viajes', style: _gris),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatearPesosDe(r['total']),
                    key: const Key('empresa_total'),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const Text('total', style: _gris),
                ],
              ),
            ],
          ),
        ),
        if (porUsuario.isNotEmpty) ...[
          const SizedBox(height: 10),
          TarjetaBlanca(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Por persona', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final u in porUsuario)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(child: Text('${u['nombre']} · ${_viajes(u['viajes'])}', style: const TextStyle(fontSize: 13))),
                        Text(formatearPesosDe(u['total']), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (conductores.isNotEmpty) ...[
          const SizedBox(height: 10),
          TarjetaBlanca(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Conductores más usados', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final c in conductores)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(child: Text('${c['nombre']} · ${_viajes(c['viajes'])}', style: const TextStyle(fontSize: 13))),
                        if (c['calificacion'] != null) Text('★ ${c['calificacion']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
      const SizedBox(height: 16),
      BotonPrincipal(texto: 'Descargar reporte', icono: Icons.picture_as_pdf_outlined, cargando: _ocupado, onPressed: _descargar),
    ];
  }
}
