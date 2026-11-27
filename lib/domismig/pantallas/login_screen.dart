import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../marca.dart';
import '../tema.dart';
import '../widgets/controles.dart';
import '../widgets/logo.dart';
import 'principal_screen.dart';
import 'recuperar_screen.dart';

/// 1. Inicio de sesión: correo, contraseña con mostrar/ocultar, botón y
/// enlace para recuperar la contraseña.
///
/// ETAPA DE DISEÑO: no llama al servidor. Con [kModoDemo] cualquier correo
/// válido y contraseña no vacía entran con el domiciliario de prueba.
class LoginDomiScreen extends StatefulWidget {
  const LoginDomiScreen({super.key});

  @override
  State<LoginDomiScreen> createState() => _LoginDomiScreenState();
}

class _LoginDomiScreenState extends State<LoginDomiScreen> {
  final _correo = TextEditingController(text: kModoDemo ? DomiciliarioDemo.correo : '');
  final _clave = TextEditingController();
  bool _verClave = false;
  bool _ingresando = false;
  String? _errorCorreo;
  String? _errorClave;

  @override
  void dispose() {
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  static bool _correoValido(String c) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(c.trim());

  Future<void> _ingresar() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorCorreo = _correoValido(_correo.text) ? null : 'Escribe un correo válido';
      _errorClave = _clave.text.isEmpty ? 'Escribe tu contraseña' : null;
    });
    if (_errorCorreo != null || _errorClave != null) return;

    setState(() => _ingresando = true);
    // DEMO: simula la respuesta del servidor.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _ingresando = false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PrincipalScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresDomi.blanco,
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Cabecera(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Inicia sesión',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                const SizedBox(height: 16),
                CampoDomi(
                  etiqueta: 'Correo electrónico',
                  icono: Icons.mail_outline,
                  controller: _correo,
                  hint: 'tu@correo.com',
                  teclado: TextInputType.emailAddress,
                  autofill: const [AutofillHints.email],
                  accion: TextInputAction.next,
                  error: _errorCorreo,
                ),
                const SizedBox(height: 16),
                CampoDomi(
                  etiqueta: 'Contraseña',
                  icono: Icons.lock_outline,
                  controller: _clave,
                  oculto: !_verClave,
                  autofill: const [AutofillHints.password],
                  accion: TextInputAction.done,
                  onSubmitted: (_) => _ingresar(),
                  error: _errorClave,
                  sufijo: IconButton(
                    tooltip: _verClave ? 'Ocultar contraseña' : 'Mostrar contraseña',
                    icon: Icon(_verClave ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: ColoresDomi.gris),
                    onPressed: () => setState(() => _verClave = !_verClave),
                  ),
                ),
                const SizedBox(height: 22),
                BotonDomi(
                  texto: 'Iniciar sesión',
                  textoCargando: 'Ingresando…',
                  cargando: _ingresando,
                  onPressed: _ingresar,
                ),
                const SizedBox(height: 6),
                EnlaceDomi(
                  texto: '¿Olvidaste tu contraseña?',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => RecuperarDomiScreen(correoInicial: _correo.text.trim()),
                  )),
                ),
                if (kModoDemo) ...[
                  const SizedBox(height: 12),
                  const _AvisoDemo(),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Bloque oscuro superior con el logo, el nombre, el eslogan y la ruta
/// punteada decorativa.
class _Cabecera extends StatelessWidget {
  const _Cabecera();

  @override
  Widget build(BuildContext context) {
    final arriba = MediaQuery.paddingOf(context).top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Container(
        color: ColoresDomi.tinta,
        padding: EdgeInsets.fromLTRB(28, arriba + 56, 28, 44),
        child: Stack(clipBehavior: Clip.none, children: [
          const Positioned.fill(child: CustomPaint(painter: _RutaDecorativa())),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const LogoDomi(alto: 64),
            const SizedBox(height: 14),
            const NombreMarca(tamano: 44, sobreOscuro: true),
            const SizedBox(height: 10),
            Text(Marca.eslogan,
                style: TextStyle(fontSize: 16, color: ColoresDomi.blanco.withValues(alpha: 0.72))),
          ]),
        ]),
      ),
    );
  }
}

class _RutaDecorativa extends CustomPainter {
  const _RutaDecorativa();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void punteada(Path p, Color c, double grosor) {
      final pincel = Paint()
        ..color = c
        ..strokeWidth = grosor
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final m in p.computeMetrics()) {
        for (double d = 0; d < m.length; d += 12) {
          final s = m.extractPath(d, d + 2);
          canvas.drawPath(s, pincel);
        }
      }
    }

    final naranja = Path()
      ..moveTo(w * 0.42, h * 1.15)
      ..cubicTo(w * 0.6, h * 0.9, w * 0.7, h * 1.05, w * 0.8, h * 0.78)
      ..cubicTo(w * 0.9, h * 0.5, w * 1.0, h * 0.5, w * 1.1, h * 0.55);
    punteada(naranja, ColoresDomi.naranja, 2.5);

    final gris = Path()
      ..moveTo(w * 0.68, -h * 0.05)
      ..cubicTo(w * 0.78, h * 0.18, w * 0.86, h * 0.1, w * 0.93, h * 0.3)
      ..cubicTo(w * 1.0, h * 0.42, w * 1.05, h * 0.42, w * 1.1, h * 0.4);
    punteada(gris, const Color(0xFF4A5060), 2);

    canvas.drawCircle(Offset(w * 0.8, h * 0.78), 6, Paint()..color = ColoresDomi.naranja);
    canvas.drawCircle(Offset(w * 0.93, h * 0.3), 5, Paint()..color = const Color(0xFF4A5060));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AvisoDemo extends StatelessWidget {
  const _AvisoDemo();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ColoresDomi.fondo2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(children: [
        Icon(Icons.science_outlined, size: 18, color: ColoresDomi.gris),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Versión de prueba: usa datos ficticios y no se conecta al servidor.',
            style: TextStyle(fontSize: 13, color: ColoresDomi.gris),
          ),
        ),
      ]),
    );
  }
}
