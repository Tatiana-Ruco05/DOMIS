import 'package:flutter/material.dart';

import '../tema.dart';

/// Botón principal (verde de marca, 56 px de alto, esquinas de 16).
class BotonDomi extends StatelessWidget {
  final String texto;
  final VoidCallback? onPressed;
  final bool cargando;
  final String? textoCargando;
  final IconData? icono;

  /// Variantes de color: verde de marca (por defecto), verde (confirmar) o tinta.
  final Color fondo;
  final Color colorTexto;

  const BotonDomi({
    super.key,
    required this.texto,
    required this.onPressed,
    this.cargando = false,
    this.textoCargando,
    this.icono,
    this.fondo = ColoresDomi.marca,
    this.colorTexto = ColoresDomi.blanco,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: FilledButton(
        onPressed: cargando ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: fondo,
          foregroundColor: colorTexto,
          disabledBackgroundColor: fondo.withValues(alpha: 0.6),
          disabledForegroundColor: colorTexto,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (cargando) ...[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: colorTexto),
            ),
            const SizedBox(width: 10),
          ] else if (icono != null) ...[
            Icon(icono, size: 22),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(cargando ? (textoCargando ?? texto) : texto, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
    );
  }
}

/// Enlace de texto verde (mínimo 44 px de alto para tocarlo con facilidad).
class EnlaceDomi extends StatelessWidget {
  final String texto;
  final VoidCallback onPressed;
  const EnlaceDomi({super.key, required this.texto, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: ColoresDomi.marca600,
        minimumSize: const Size(double.infinity, 44),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      child: Text(texto),
    );
  }
}

/// Campo con etiqueta arriba, ícono a la izquierda y borde que se pinta de
/// verde al enfocarlo. Con [conEtiqueta] en false la etiqueta va dentro del campo.
class CampoDomi extends StatelessWidget {
  final String etiqueta;
  final IconData icono;
  final TextEditingController controller;
  final String? hint;
  final bool oculto;
  final Widget? sufijo;
  final TextInputType? teclado;
  final Iterable<String>? autofill;
  final TextInputAction? accion;
  final ValueChanged<String>? onSubmitted;
  final String? error;
  final bool conEtiqueta;

  const CampoDomi({
    super.key,
    required this.etiqueta,
    required this.icono,
    required this.controller,
    this.hint,
    this.oculto = false,
    this.sufijo,
    this.teclado,
    this.autofill,
    this.accion,
    this.onSubmitted,
    this.error,
    this.conEtiqueta = true,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder borde(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: 2),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (conEtiqueta) ...[
        Text(etiqueta,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ColoresDomi.tinta2)),
        const SizedBox(height: 8),
      ],
      TextField(
        controller: controller,
        obscureText: oculto,
        keyboardType: teclado,
        autofillHints: autofill,
        textInputAction: accion,
        onSubmitted: onSubmitted,
        style: const TextStyle(fontSize: 16, color: ColoresDomi.tinta),
        decoration: InputDecoration(
          hintText: hint ?? (conEtiqueta ? null : etiqueta),
          hintStyle: const TextStyle(color: ColoresDomi.gris),
          errorText: error,
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 16, right: 10),
            child: Icon(icono, size: 20, color: ColoresDomi.gris),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 46),
          suffixIcon: sufijo,
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
          filled: true,
          fillColor: ColoresDomi.blanco,
          enabledBorder: borde(ColoresDomi.linea),
          focusedBorder: borde(ColoresDomi.marca),
          errorBorder: borde(ColoresDomi.rojo),
          focusedErrorBorder: borde(ColoresDomi.rojo),
        ),
      ),
    ]);
  }
}

/// Ícono grande dentro de un círculo de color (estados de pantalla).
class IconoGrande extends StatelessWidget {
  final IconData icono;
  final Color color;
  final Color fondo;
  const IconoGrande({super.key, required this.icono, required this.color, required this.fondo});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(color: fondo, shape: BoxShape.circle),
      child: Icon(icono, size: 34, color: color),
    );
  }
}
