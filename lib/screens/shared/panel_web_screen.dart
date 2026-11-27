import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_client.dart';
import '../user/auth_screen.dart';
import 'ui_compartida.dart';

const urlPanelWeb = 'https://paginaexpress.vercel.app';

/// Inicio de moderadores y admin en la app: su gestión vive en el panel web.
class PanelWebScreen extends StatefulWidget {
  const PanelWebScreen({super.key});

  @override
  State<PanelWebScreen> createState() => _PanelWebScreenState();
}

class _PanelWebScreenState extends State<PanelWebScreen> {
  bool _saliendo = false;

  Future<void> _salir() async {
    if (_saliendo) return;
    setState(() => _saliendo = true);
    await ApiClient.instance.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TarjetaBlanca(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.desktop_windows_rounded, size: 48, color: ColoresApp.azul),
                  const SizedBox(height: 16),
                  const Text(
                    'Tu cuenta se gestiona desde el panel web',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Las funciones de moderador y administrador están en el panel. '
                    'Seguirás recibiendo los avisos importantes aquí.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  BotonPrincipal(
                    texto: 'Abrir el panel',
                    onPressed: () => launchUrl(Uri.parse(urlPanelWeb), mode: LaunchMode.externalApplication),
                  ),
                  const SizedBox(height: 10),
                  BotonSecundario(texto: 'Cerrar sesión', icono: Icons.logout, onPressed: _saliendo ? null : _salir),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
