/// Identidad de la app del domiciliario.
///
/// El nombre es PROVISIONAL: para cambiarlo, edita solo este archivo
/// (y el nombre del ícono en `android/app/build.gradle.kts`, flavor conductor).
class Marca {
  Marca._();

  /// Nombre completo de la app.
  static const String nombre = '$nombreParte1$nombreParte2';

  /// El logotipo escribe el nombre en dos colores: parte 1 en tinta (o blanco
  /// sobre fondo oscuro) y parte 2 en naranja.
  static const String nombreParte1 = 'DOMIS';
  static const String nombreParte2 = 'MIG';

  static const String eslogan = 'Tu ruta, tu trabajo, tu tiempo';
  static const String rolUsuario = 'Domiciliario';
}
