import 'package:flutter/material.dart';

/// Colores de DOMISMIG (tomados 1:1 del prototipo `design/domigo/css/domigo.css`).
/// Independientes de `ColoresApp` (CargaExpress), que no se toca.
class ColoresDomi {
  ColoresDomi._();

  // Naranja: marca, acción principal, etapa de recogida.
  static const Color naranja = Color(0xFFFF6B1A);
  static const Color naranja600 = Color(0xFFEC5A0B);
  static const Color naranja50 = Color(0xFFFFF3EB);
  static const Color naranja100 = Color(0xFFFFE3D1);
  static const Color naranjaTinta = Color(0xFF9A3412);

  // Tinta: superficies de marca, etapa de entrega, texto principal.
  static const Color tinta = Color(0xFF14161F);
  static const Color tinta2 = Color(0xFF3A3F4E);
  static const Color gris = Color(0xFF5F6575);
  static const Color linea = Color(0xFFE6E8EC);
  static const Color fondo2 = Color(0xFFF4F5F7);
  static const Color blanco = Color(0xFFFFFFFF);

  // Verde: confirmar, valor del domicilio.
  static const Color verde = Color(0xFF15803D);
  static const Color verde50 = Color(0xFFEAF6EE);
  static const Color verdeTinta = Color(0xFF166534);

  // Azul: navegación, mapas y enlaces.
  static const Color azul = Color(0xFF1D5BD8);
  static const Color azul50 = Color(0xFFEBF1FD);

  // Rojo: rechazos y errores.
  static const Color rojo = Color(0xFFD92D20);
  static const Color rojo50 = Color(0xFFFDECEA);
  static const Color rojoTinta = Color(0xFFB42318);
}

const String _fuente = 'InstrumentSans';

ThemeData temaDomismig() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: _fuente,
    scaffoldBackgroundColor: ColoresDomi.blanco,
    colorScheme: ColorScheme.fromSeed(
      seedColor: ColoresDomi.naranja,
      primary: ColoresDomi.naranja,
      onPrimary: ColoresDomi.tinta,
      secondary: ColoresDomi.tinta,
      error: ColoresDomi.rojo,
      surface: ColoresDomi.blanco,
      onSurface: ColoresDomi.tinta,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: ColoresDomi.naranja,
      selectionColor: ColoresDomi.naranja100,
      selectionHandleColor: ColoresDomi.naranja,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ColoresDomi.blanco,
      foregroundColor: ColoresDomi.tinta,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ColoresDomi.tinta,
    ),
  );
}
