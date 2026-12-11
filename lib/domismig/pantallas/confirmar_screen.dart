import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../estado.dart';
import '../formato.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'entregado_screen.dart';

/// 9. Confirmación de entrega con foto opcional (tomar, ver vista previa,
/// volver a tomar u omitir) y botón "Confirmar entrega".
class ConfirmarScreen extends StatefulWidget {
  const ConfirmarScreen({super.key});

  @override
  State<ConfirmarScreen> createState() => _ConfirmarScreenState();
}

class _ConfirmarScreenState extends State<ConfirmarScreen> {
  final _e = EstadoDomi.i;
  XFile? _foto;
  DateTime? _fotoEn;
  bool _omitida = false;
  bool _confirmando = false;

  Future<void> _tomarFoto() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
      if (f == null || !mounted) return;
      setState(() {
        _foto = f;
        _fotoEn = DateTime.now();
        _omitida = false;
      });
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo abrir la cámara', icono: Icons.error_outline, color: ColoresDomi.rojoTinta);
    }
  }

  Future<void> _confirmar() async {
    setState(() => _confirmando = true);
    await Future<void>.delayed(const Duration(milliseconds: 700)); // DEMO: envío al servidor
    if (!mounted) return;
    final h = _e.confirmarEntrega(fotoRuta: _foto?.path);
    if (h == null) {
      setState(() => _confirmando = false);
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => EntregadoScreen(entrega: h)));
  }

  @override
  Widget build(BuildContext context) {
    final p = _e.activo;
    if (p == null) return const Scaffold();
    return PopScope(
      canPop: !_confirmando,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_confirmando) _e.volverAEntrega();
      },
      child: Scaffold(
        appBar: barraDomi(context, 'Confirmar entrega'),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: ColoresDomi.tinta, borderRadius: BorderRadius.circular(20)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: ColoresDomi.marca, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.flag_outlined, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Llegaste al punto de entrega',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Confirma que entregaste el pedido '),
                      TextSpan(text: '#${p.id}', style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                      TextSpan(text: ' a ${p.entrega.nombre}.'),
                    ]),
                    style: const TextStyle(fontSize: 14, color: Color(0xFFD4D7DF)),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          const Row(children: [
            Text('Fotografía de evidencia', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
            SizedBox(width: 8),
            ChipDomi.gris('Opcional'),
          ]),
          const SizedBox(height: 12),
          ..._bloqueFoto(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              _fila('Recibe', p.entrega.nombre),
              const Divider(height: 1, color: ColoresDomi.linea),
              _fila('Dirección', p.entrega.direccion),
              const Divider(height: 1, color: ColoresDomi.linea),
              _fila('Valor del domicilio', pesos(p.domicilio.valor), verde: p.domicilio.valor != null),
            ]),
          ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: _confirmando ? null : _confirmar,
                icon: _confirmando
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : const Icon(Icons.check),
                label: Text(_confirmando ? 'Confirmando…' : 'Confirmar entrega'),
                style: FilledButton.styleFrom(
                  backgroundColor: ColoresDomi.verde,
                  disabledBackgroundColor: ColoresDomi.verde.withValues(alpha: 0.7),
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _bloqueFoto() {
    if (_foto != null) {
      return [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(children: [
            Image.file(File(_foto!.path), height: 220, width: double.infinity, fit: BoxFit.cover),
            Positioned(
              left: 10,
              bottom: 10,
              child: _etiquetaFoto(Icons.schedule, momento(_fotoEn ?? DateTime.now()), Colors.black54),
            ),
            Positioned(right: 10, top: 10, child: _etiquetaFoto(Icons.check, 'Foto lista', ColoresDomi.verde)),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: BotonContorno(texto: 'Volver a tomar', icono: Icons.photo_camera_outlined, alto: 44, onPressed: _tomarFoto)),
          const SizedBox(width: 10),
          Expanded(
            child: BotonContorno(
              texto: 'Omitir fotografía',
              alto: 44,
              onPressed: () => setState(() {
                _foto = null;
                _omitida = true;
              }),
            ),
          ),
        ]),
      ];
    }
    if (_omitida) {
      return [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Icon(Icons.info_outline, color: ColoresDomi.gris, size: 20),
            const SizedBox(width: 10),
            const Expanded(child: Text('Confirmarás la entrega sin fotografía.', style: TextStyle(color: ColoresDomi.tinta2))),
            TextButton(
              onPressed: _tomarFoto,
              style: TextButton.styleFrom(foregroundColor: ColoresDomi.azul, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
              child: const Text('Tomar una'),
            ),
          ]),
        ),
      ];
    }
    return [
      Material(
        color: ColoresDomi.fondo2,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _tomarFoto,
          child: Container(
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFCDD1D8), width: 2),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.photo_camera_outlined, size: 28, color: ColoresDomi.tinta),
              ),
              const SizedBox(height: 8),
              const Text('Tomar fotografía', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
              const Text('Toca para abrir la cámara', style: TextStyle(fontSize: 13, color: ColoresDomi.gris)),
            ]),
          ),
        ),
      ),
      TextButton(
        onPressed: () => setState(() => _omitida = true),
        style: TextButton.styleFrom(
          foregroundColor: ColoresDomi.azul,
          minimumSize: const Size(double.infinity, 44),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: const Text('Omitir fotografía'),
      ),
    ];
  }

  Widget _etiquetaFoto(IconData i, String t, Color fondo) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(t, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _fila(String a, String b, {bool verde = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a, style: const TextStyle(fontSize: 14, color: ColoresDomi.gris)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(b,
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: FontWeight.w700, color: verde ? ColoresDomi.verde : ColoresDomi.tinta)),
          ),
        ]),
      );
}
