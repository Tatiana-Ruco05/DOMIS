import 'package:flutter/material.dart';

/// Colores de Domismic (diseño verde aprobado el 2026-11-30).
/// Independientes de `ColoresApp` (CargaExpress), que no se toca.
class ColoresDomi {
  ColoresDomi._();

  // Verde de marca: encabezados, acción principal, etapa de recogida.
  static const Color marca = Color(0xFF1B9A43);
  static const Color marca600 = Color(0xFF137A34);
  static const Color marca50 = Color(0xFFEAF7EE);
  static const Color marca100 = Color(0xFFCFEFD9);
  static const Color marcaTinta = Color(0xFF0F5F28);

  // Tinta: texto principal y etapa de entrega.
  static const Color tinta = Color(0xFF14161F);
  static const Color tinta2 = Color(0xFF3A3F4E);
  static const Color gris = Color(0xFF5F6575);
  static const Color linea = Color(0xFFE6E8EC);
  static const Color fondo2 = Color(0xFFF4F5F7);
  static const Color blanco = Color(0xFFFFFFFF);

  // Verde: confirmar, valor del domicilio, ingresos.
  static const Color verde = Color(0xFF15803D);
  static const Color verde50 = Color(0xFFEAF6EE);
  static const Color verdeTinta = Color(0xFF166534);

  // Azul: navegación, mapas y enlaces.
  static const Color azul = Color(0xFF1D5BD8);
  static const Color azul50 = Color(0xFFEBF1FD);

  // Rojo: rechazos, cancelaciones y errores.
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
      seedColor: ColoresDomi.marca,
      primary: ColoresDomi.marca,
      onPrimary: ColoresDomi.blanco,
      secondary: ColoresDomi.tinta,
      error: ColoresDomi.rojo,
      surface: ColoresDomi.blanco,
      onSurface: ColoresDomi.tinta,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: ColoresDomi.marca,
      selectionColor: ColoresDomi.marca100,
      selectionHandleColor: ColoresDomi.marca,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ColoresDomi.marca,
      foregroundColor: ColoresDomi.blanco,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ColoresDomi.tinta,
    ),
  );
}
