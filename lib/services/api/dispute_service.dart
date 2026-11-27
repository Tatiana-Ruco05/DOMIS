import 'http_client.dart';

/// Id de la disputa en cualquiera de las formas en que llega del servidor.
/// Devuelve null si no hay un id utilizable.
dynamic disputaIdDe(Map? data) {
  if (data == null) return null;
  final anidada = data['disputa'] is Map ? data['disputa'] as Map : null;
  for (final v in [
    data['disputaId'], data['disputeId'], data['id'], data['_id'],
    anidada?['id'], anidada?['_id'],
  ]) {
    if (idDisputaValido(v)) return v;
  }
  return null;
}

/// Entero positivo; descarta null, 'null', 'undefined' y vacío.
bool idDisputaValido(dynamic id) {
  final n = int.tryParse('${id ?? ''}'.trim());
  return n != null && n > 0;
}

/// Error controlado: la app no sabe a qué disputa se refiere. No se hace ninguna petición.
class DisputaSinIdException extends ApiException {
  DisputaSinIdException()
      : super('No pudimos identificar tu caso. Escríbele a soporte y lo revisamos contigo.', code: 'ID_DISPUTA_INVALIDO');
}

class DisputeService {
  static Future<Map<String, dynamic>> createDispute({
    required dynamic tripId,
    required String problema,
    String? descripcion,
    List<String>? fotos,
  }) async {
    return HttpClient.post('/api/disputes', body: {
      'tripId': tripId,
      'problema': problema,
      'descripcion': descripcion,
      'fotos': fotos ?? [],
    }, auth: true);
  }

  static Future<Map<String, dynamic>> getDispute(dynamic id) async {
    if (!idDisputaValido(id)) throw DisputaSinIdException();
    return HttpClient.get('/api/disputes/$id', auth: true);
  }

  static Future<Map<String, dynamic>> submitVersion(dynamic id, String version) async {
    if (!idDisputaValido(id)) throw DisputaSinIdException();
    return HttpClient.post('/api/disputes/$id/version', body: {'version': version}, auth: true);
  }

  /// Respaldo cuando el id no llegó: la disputa del viaje.
  static Future<Map<String, dynamic>> getDisputaDeViaje(dynamic tripId) async {
    return HttpClient.get('/api/trips/$tripId/dispute', auth: true);
  }
}
