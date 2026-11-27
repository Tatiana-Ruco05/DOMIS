import 'dart:typed_data';

import 'http_client.dart';

class DriverService {
  /// Devuelve la respuesta del servidor (trae `senalIntervaloSeg`).
  /// "Sí, sigo": responde al "¿Sigues interesado?" y vuelve a recibir servicios.
  static Future<void> sigoInteresado() async {
    await HttpClient.post('/api/drivers/sigo-interesado', auth: true);
  }

  /// GET /api/config/conductor: `segundosReactivacion`, `cierreRecordatorioMin`...
  static Future<Map<String, dynamic>> getConfigConductor() => HttpClient.get('/api/config/conductor', auth: true);

  /// GET /api/config/documentos-conductor: `[{clave, etiqueta, obligatorio}]` (lo elige la central).
  static Future<List<dynamic>> getDocumentosRequeridos() => HttpClient.getList('/api/config/documentos-conductor', auth: true);

  static Future<Map<String, dynamic>> setDriverStatus(bool online) {
    return HttpClient.put('/api/drivers/status', body: {'online': online}, auth: true);
  }

  static Future<void> updateLocation(double lat, double lng) async {
    // Usa HttpClient (refresca token ante 401) y tolera el 429 del rate-limit
    // del endpoint GPS para no cortar el timbre de ubicación en segundo plano.
    try {
      await HttpClient.put('/api/drivers/location', body: {'lat': lat, 'lng': lng}, auth: true);
    } on ApiException catch (e) {
      if (e.statusCode == 429) return;
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getEarnings() async {
    return HttpClient.get('/api/drivers/earnings', auth: true);
  }

  static Future<Map<String, dynamic>> getDriverStats() async {
    return HttpClient.get('/api/drivers/stats', auth: true);
  }

  static Future<Map<String, dynamic>> getTodayStats() async {
    return HttpClient.get('/api/drivers/today-stats', auth: true);
  }

  /// Tarifa de ayuda del conductor: `{tarifa:{piso1..piso4}, limites:{min,max}, esPorDefecto}`.
  /// Central GV: cuota fija del periodo { modo, valor, periodo, pagada, pagadoAt, metodo }.
  static Future<Map<String, dynamic>> getMiCuota() => HttpClient.get('/api/drivers/mi-cuota', auth: true);
  /// Sube el comprobante de la cuota (foto o PDF); queda en revisión de la central.
  static Future<Map<String, dynamic>> subirComprobanteCuota(Uint8List bytes, String filename, {String? referencia}) {
    return HttpClient.uploadFile(
      '/api/drivers/mi-cuota/comprobante',
      bytes: bytes,
      filename: filename,
      fieldName: 'file',
      auth: true,
      fields: (referencia == null || referencia.trim().isEmpty) ? null : {'referencia': referencia.trim()},
    );
  }
  static Future<Map<String, dynamic>> getTarifaAyuda() => HttpClient.get('/api/drivers/tarifa-ayuda', auth: true);

  /// 422 con `message` si algún valor se sale de los límites.
  static Future<Map<String, dynamic>> setTarifaAyuda(Map<String, int> tarifa) =>
      HttpClient.put('/api/drivers/tarifa-ayuda', body: tarifa, auth: true);

  /// `{aceptaIntermunicipal}`: si el conductor ve y oferta viajes a otros municipios.
  static Future<bool> getAceptaIntermunicipal() async =>
      (await HttpClient.get('/api/drivers/intermunicipal', auth: true))['aceptaIntermunicipal'] == true;

  static Future<bool> setAceptaIntermunicipal(bool acepta) async =>
      (await HttpClient.put('/api/drivers/intermunicipal', body: {'acepta': acepta}, auth: true))['aceptaIntermunicipal'] == true;

  static Future<Map<String, dynamic>> getDebt() async {
    return HttpClient.get('/api/payment/debt', auth: true);
  }

  static Future<Map<String, dynamic>> getEarningsHistory({String periodo = 'todo', int page = 1, int limit = 20}) async {
    return HttpClient.get('/api/drivers/earnings/history?periodo=$periodo&page=$page&limit=$limit', auth: true);
  }

  static Future<List<int>> getEarningsPdf({String periodo = 'todo'}) async {
    return HttpClient.getBytes('/api/drivers/earnings/pdf?periodo=$periodo', auth: true);
  }

  static Future<String> uploadDocumentCedula(Uint8List bytes, String filename) async {
    final data = await HttpClient.uploadFile('/api/drivers/verification/cedula', bytes: bytes, filename: filename, fieldName: 'file', auth: true);
    return data['fotoCedula'] as String? ?? '';
  }

  static Future<String> uploadDocumentLicencia(Uint8List bytes, String filename) async {
    final data = await HttpClient.uploadFile('/api/drivers/verification/licencia', bytes: bytes, filename: filename, fieldName: 'file', auth: true);
    return data['fotoLicencia'] as String? ?? '';
  }

  static Future<String> uploadDocumentVehiculo(Uint8List bytes, String filename) async {
    final data = await HttpClient.uploadFile('/api/drivers/verification/vehiculo', bytes: bytes, filename: filename, fieldName: 'file', auth: true);
    return data['fotoVehiculo'] as String? ?? '';
  }

  /// Documentos nuevos: `cedula-reverso`, `tarjeta-propiedad`, `tecnomecanica`
  /// y `soat` (los 2 últimos con [vence] `YYYY-MM-DD`; el servidor rechaza
  /// fechas vencidas con 422).
  static Future<Map<String, dynamic>> uploadDocumento(String tipo, Uint8List bytes, String filename, {String? vence}) {
    return HttpClient.uploadFile(
      '/api/drivers/verification/$tipo',
      bytes: bytes,
      filename: filename,
      fieldName: 'file',
      auth: true,
      fields: vence == null ? null : {'vence': vence},
    );
  }

  /// "¿No tienes SOAT?": pide que Central Logística GV valore el vehículo. Queda `pendiente`.
  static Future<Map<String, dynamic>> solicitarExcepcionSoat(String comentario) {
    return HttpClient.post('/api/drivers/verification-soat/excepcion', body: {'comentario': comentario}, auth: true);
  }

  static Future<String> uploadDocumentDriverPhoto(Uint8List bytes, String filename) async {
    final data = await HttpClient.uploadFile('/api/drivers/driver-photo', bytes: bytes, filename: filename, fieldName: 'file', auth: true);
    return data['fotoConductor'] as String? ?? '';
  }

  static Future<String> uploadPaymentProof(Uint8List bytes, String filename) async {
    final data = await HttpClient.uploadFile(
      '/api/payment/proof', 
      bytes: bytes, 
      filename: filename, 
      fieldName: 'file', 
      auth: true
    );
    return data['comprobante'] as String? ?? data['url'] as String? ?? '';
  }
}
