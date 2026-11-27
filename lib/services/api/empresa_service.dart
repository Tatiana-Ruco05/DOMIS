import 'dart:typed_data';

import 'http_client.dart';

/// Cuentas de empresa (fase 1). Acepta las respuestas con o sin envoltura `data`.
class EmpresaService {
  static Map<String, dynamic> _sinEnvoltura(Map<String, dynamic> d) =>
      d['data'] is Map ? Map<String, dynamic>.from(d['data'] as Map) : d;

  /// Registra la empresa (o reenvía una rechazada). Con [sinNit] (emprendimiento) el NIT, el RUT y
  /// la Cámara de Comercio son opcionales; si no hay ningún archivo se envía como JSON.
  static Future<Map<String, dynamic>> registrar({
    required String nombre,
    String nit = '',
    bool sinNit = false,
    required String direccion,
    required String telefono,
    String? cedula,
    Uint8List? rut,
    String rutNombre = 'rut.jpg',
    Uint8List? camara,
    String camaraNombre = 'camara.jpg',
  }) async {
    final campos = <String, String>{
      'nombre': nombre,
      if (sinNit) 'sinNit': 'true' else 'nit': nit,
      'direccion': direccion,
      'telefono': telefono,
      if (cedula != null && cedula.isNotEmpty) 'cedula': cedula,
    };
    final archivos = <({String fieldName, List<int> bytes, String filename})>[
      if (rut != null) (fieldName: 'rut', bytes: rut, filename: rutNombre),
      if (camara != null) (fieldName: 'camara', bytes: camara, filename: camaraNombre),
    ];
    if (archivos.isEmpty) {
      return _sinEnvoltura(await HttpClient.post('/api/empresas', body: campos, auth: true));
    }
    final d = await HttpClient.uploadFile(
      '/api/empresas',
      bytes: archivos.first.bytes,
      filename: archivos.first.filename,
      fieldName: archivos.first.fieldName,
      auth: true,
      fields: campos,
      extraFiles: archivos.skip(1).toList(),
    );
    return _sinEnvoltura(d);
  }

  /// `{empresa: null}` o `{empresa, miembros, resumen}`.
  static Future<Map<String, dynamic>> mia() async => _sinEnvoltura(await HttpClient.get('/api/empresas/mia', auth: true));

  /// PDF del reporte del mes (`YYYY-MM`).
  static Future<List<int>> reporte(String mes) => HttpClient.getBytes('/api/empresas/reporte?mes=$mes', auth: true);

  /// [cedula] solo hace falta si la cuenta aún no la tiene (el servidor responde 422 `field:'cedula'`).
  static Future<void> unirse(String codigo, {String? cedula}) async {
    await HttpClient.post('/api/empresas/unirse', body: {'codigo': codigo, if (cedula != null && cedula.isNotEmpty) 'cedula': cedula}, auth: true);
  }

  /// Miembros con contacto, cédula y gasto (mes y total). Solo el dueño.
  static Future<List<Map<String, dynamic>>> miembros() async {
    final d = _sinEnvoltura(await HttpClient.get('/api/empresas/miembros', auth: true));
    return (d['miembros'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? const [];
  }

  static Future<void> salir() async {
    await HttpClient.post('/api/empresas/salir', auth: true);
  }

  /// Viajes abiertos de la empresa (solo el dueño de una empresa aprobada).
  static Future<List<Map<String, dynamic>>> viajesActivos() async {
    final d = _sinEnvoltura(await HttpClient.get('/api/empresas/viajes-activos', auth: true));
    return (d['viajes'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? const [];
  }

  static Future<void> aprobarMiembro(Object userId) async {
    await HttpClient.put('/api/empresas/miembros/$userId/aprobar', auth: true);
  }

  static Future<void> rechazarMiembro(Object userId) async {
    await HttpClient.put('/api/empresas/miembros/$userId/rechazar', auth: true);
  }

  /// Código nuevo: el anterior deja de servir.
  static Future<String> regenerarCodigo() async {
    final d = _sinEnvoltura(await HttpClient.post('/api/empresas/codigo/regenerar', auth: true));
    return '${d['codigo'] ?? ''}';
  }

  static Future<void> quitarMiembro(Object userId) async {
    await HttpClient.delete('/api/empresas/miembros/$userId', auth: true);
  }
}
