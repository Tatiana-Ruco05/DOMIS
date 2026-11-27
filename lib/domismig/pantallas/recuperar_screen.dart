import 'package:flutter/material.dart';

import '../tema.dart';
import '../widgets/controles.dart';

/// 2. Recuperar contraseña: se escribe el correo y se "envía" un enlace.
///
/// ETAPA DE DISEÑO: no llama al servidor. El mensaje de confirmación es el
/// mismo exista o no el correo (así lo hará también el backend).
/// El tiempo de vencimiento (30 min) es una sugerencia pendiente de confirmar.
class RecuperarDomiScreen extends StatefulWidget {
  final String correoInicial;
  const RecuperarDomiScreen({super.key, this.correoInicial = ''});

  @override
  State<RecuperarDomiScreen> createState() => _RecuperarDomiScreenState();
}

class _RecuperarDomiScreenState extends State<RecuperarDomiScreen> {
  late final _correo = TextEditingController(text: widget.correoInicial);
  bool _enviando = false;
  bool _enviado = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_correo.text.trim());
    setState(() => _error = ok ? null : 'Escribe un correo válido');
    if (!ok) return;
    setState(() => _enviando = true);
    await Future<void>.delayed(const Duration(milliseconds: 800)); // DEMO
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _enviado = true;
    });
  }

  void _reenviar() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Te enviamos el enlace de nuevo.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.chevron_left, size: 30),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: _enviado ? _confirmacion() : _formulario(),
          ),
        ),
      ),
    );
  }

  Widget _formulario() {
    return Column(
      key: const ValueKey('form'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconoGrande(icono: Icons.lock_outline, color: ColoresDomi.naranja, fondo: ColoresDomi.naranja50),
        const SizedBox(height: 20),
        const Text('Recupera tu contraseña',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
        const SizedBox(height: 8),
        const Text(
          'Escribe el correo con el que te registraste y te enviaremos un enlace para crear una nueva.',
          style: TextStyle(fontSize: 16, color: ColoresDomi.gris, height: 1.4),
        ),
        const SizedBox(height: 24),
        CampoDomi(
          etiqueta: 'Correo electrónico',
          icono: Icons.mail_outline,
          controller: _correo,
          hint: 'tu@correo.com',
          teclado: TextInputType.emailAddress,
          autofill: const [AutofillHints.email],
          accion: TextInputAction.send,
          onSubmitted: (_) => _enviar(),
          error: _error,
        ),
        const SizedBox(height: 22),
        BotonDomi(texto: 'Enviar enlace', textoCargando: 'Enviando…', cargando: _enviando, onPressed: _enviar),
      ],
    );
  }

  Widget _confirmacion() {
    return Column(
      key: const ValueKey('ok'),
      children: [
        const SizedBox(height: 24),
        const IconoGrande(icono: Icons.send_outlined, color: ColoresDomi.verde, fondo: ColoresDomi.verde50),
        const SizedBox(height: 20),
        const Text('Revisa tu correo',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 16, color: ColoresDomi.gris, height: 1.4),
            children: [
              const TextSpan(text: 'Enviamos un enlace para crear una nueva contraseña a '),
              TextSpan(
                  text: _correo.text.trim(),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
              const TextSpan(text: '. El enlace vence en 30 minutos.'),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        BotonDomi(texto: 'Volver a iniciar sesión', onPressed: () => Navigator.of(context).pop()),
        const SizedBox(height: 6),
        EnlaceDomi(texto: 'No me llegó, reenviar', onPressed: _reenviar),
      ],
    );
  }
}
