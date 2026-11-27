import 'http_client.dart';

class OfferService {
  static Future<Map<String, dynamic>> makeOffer(dynamic tripId, int monto, {String? placa, String? mensaje, int? montoAyuda}) async {
    final body = <String, dynamic>{'monto': monto, if (montoAyuda != null) 'montoAyuda': montoAyuda};
    if (placa != null && placa.isNotEmpty) {
      body['placa'] = placa;
    }
    if (mensaje != null && mensaje.trim().isNotEmpty) {
      body['mensaje'] = mensaje.trim();
    }
    return HttpClient.post('/api/trips/$tripId/offers', body: body, auth: true);
  }

  /// Central GV: el domi toma un pedido lanzado a todos (el primero se lo queda).
  /// 409 PEDIDO_YA_TOMADO si otro llegó antes; 422 DOMI_SIN_CUOTA sin la cuota al día.
  static Future<Map<String, dynamic>> tomarPedido(dynamic tripId) =>
      HttpClient.post('/api/drivers/pedidos/$tripId/tomar', body: const {}, auth: true);

  static Future<List<Map<String, dynamic>>> getOffers(dynamic tripId) async {
    final list = await HttpClient.getList('/api/trips/$tripId/offers', auth: true);
    return list.cast<Map<String, dynamic>>();
  }

  /// Ofertas propias del conductor pendientes y sin vencer
  /// (GET /api/drivers/offers).
  static Future<List<Map<String, dynamic>>> getMyPendingOffers() async {
    final list = await HttpClient.getList('/api/drivers/offers', auth: true);
    return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<Map<String, dynamic>> acceptOffer(dynamic tripId, dynamic offerId) async {
    return HttpClient.post('/api/trips/$tripId/offers/$offerId/accept', auth: true);
  }

  static Future<Map<String, dynamic>> rejectOffer(dynamic tripId, dynamic offerId) async {
    return HttpClient.post('/api/trips/$tripId/offers/$offerId/reject', auth: true);
  }
}
