import 'dart:typed_data';

import 'http_client.dart';

/// Central GV: radio de voz entre la central y los domis (notas de hasta 15 s).
/// Canales: `pedido-<id>` (el pedido activo del domi) y `sector-<zona>` (Plus).
class RadioApi {
  RadioApi._();

  static Future<List<Map<String, dynamic>>> misCanales() async {
    final l = await HttpClient.getList('/api/radio/mis-canales', auth: true);
    return l.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<List<Map<String, dynamic>>> mensajes(String canal) async {
    final l = await HttpClient.getList('/api/radio/canales/${Uri.encodeComponent(canal)}/mensajes', auth: true);
    return l.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Sube la nota (AAC en .m4a); el servidor la guarda y la difunde por socket.
  static Future<Map<String, dynamic>> enviar(String canal, Uint8List audio, double duracion) {
    return HttpClient.uploadFile(
      '/api/radio/canales/${Uri.encodeComponent(canal)}/mensajes',
      bytes: audio,
      filename: 'nota.m4a',
      fieldName: 'audio',
      auth: true,
      fields: {'duracion': duracion.toStringAsFixed(1)},
    );
  }
}
