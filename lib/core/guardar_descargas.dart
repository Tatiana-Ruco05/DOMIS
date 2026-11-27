import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// Guarda [bytes] en la carpeta pública Descargas de Android: en 11+ se crea
/// sin permiso, en 10 lo permite `requestLegacyExternalStorage` y en 9 o menos
/// pide el permiso.
/// Devuelve la ruta donde quedó.
Future<String> guardarEnDescargas(String nombre, List<int> bytes) async {
  final file = File('/storage/emulated/0/Download/$nombre');
  try {
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } on FileSystemException {
    // Un archivo con el mismo nombre de una instalacion anterior no se puede pisar: se guarda con otro nombre.
    final i = nombre.lastIndexOf('.');
    final otro = File('/storage/emulated/0/Download/${i < 0 ? nombre : nombre.substring(0, i)}_${DateTime.now().millisecondsSinceEpoch}${i < 0 ? '' : nombre.substring(i)}');
    try {
      await otro.writeAsBytes(bytes, flush: true);
      return otro.path;
    } on FileSystemException {
      // sigue al permiso
    }
    if (!await Permission.storage.request().isGranted) {
      throw Exception('Permite el acceso al almacenamiento para guardar el PDF en Descargas');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
