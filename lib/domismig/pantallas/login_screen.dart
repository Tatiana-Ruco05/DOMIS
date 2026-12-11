import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../marca.dart';
import '../tema.dart';
import '../widgets/controles.dart';
import '../widgets/logo.dart';
import 'principal_screen.dart';
import 'recuperar_screen.dart';

/// 1. Inicio de sesión: logo, correo, contraseña con mostrar/ocultar,
/// "Recordar sesión", botón y enlace para recuperar la contraseña.
///
/// ETAPA DE DISEÑO: no llama al servidor. Con [kModoDemo] cualquier correo
/// válido y contraseña no vacía entran con el domiciliario de prueba.
/// "Recordar sesión" se guardará con el token en la etapa de backend.
class LoginDomiScreen extends StatefulWidget {
  const LoginDomiScreen({super.key});

  @override
  State<LoginDomiScreen> createState() => _LoginDomiScreenState();
}

class _LoginDomiScreenState extends State<LoginDomiScreen> {
  final _correo = TextEditingController(text: kModoDemo ? DomiciliarioDemo.correo : '');
  final _clave = TextEditingController();
  bool _verClave = false;
  bool _recordar = true;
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
    await EstadoDomi.i.restaurarDemo();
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
          SizedBox(height: MediaQuery.paddingOf(context).top + 36),
          const Center(child: LogoDomi(alto: 84)),
          const SizedBox(height: 10),
          const Center(child: NombreMarca(tamano: 44)),
          const SizedBox(height: 6),
          const Text(Marca.eslogan,
              textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: ColoresDomi.tinta2)),
          const SizedBox(height: 8),
          const IlustracionCiudad(alto: 150),
          Container(
            color: ColoresDomi.marca,
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
              decoration: const BoxDecoration(
                color: ColoresDomi.blanco,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  CampoDomi(
                    etiqueta: 'Correo electrónico',
                    conEtiqueta: false,
                    icono: Icons.mail_outline,
                    controller: _correo,
                    teclado: TextInputType.emailAddress,
                    autofill: const [AutofillHints.email],
                    accion: TextInputAction.next,
                    error: _errorCorreo,
                  ),
                  const SizedBox(height: 14),
                  CampoDomi(
                    etiqueta: 'Contraseña',
                    conEtiqueta: false,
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
                  const SizedBox(height: 4),
                  Material(
                    color: ColoresDomi.blanco,
                    child: CheckboxListTile(
                      value: _recordar,
                      onChanged: (v) => setState(() => _recordar = v ?? false),
                      title: const Text('Recordar sesión', style: TextStyle(fontSize: 15, color: ColoresDomi.tinta)),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeColor: ColoresDomi.marca,
                    ),
                  ),
                  const SizedBox(height: 8),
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
          ),
        ]),
      ),
    );
  }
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
