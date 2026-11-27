import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../services/api/http_client.dart';
import '../../services/notificacion_local.dart' show abrirPlayStore;
import '../home_by_role.dart' show esAppCliente;
import 'ui_compartida.dart' show BotonPrincipal, CajaIcono, ColoresApp;

/// Hay que actualizar si gerencia fijó una mínima (> 0) y esta compilación es menor.
bool versionObsoleta(int actual, int minima) => minima > 0 && actual < minima;

Future<int> _versionActual() async => int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;

Future<int> _versionMinima() async {
  final data = await HttpClient.get('/api/config/version');
  final v = data[esAppCliente ? 'cliente' : 'conductor'];
  return v is num ? v.toInt() : 0;
}

/// Primero la actualización inmediata de Play; si no se puede (APK suelto, sin Play), abre la ficha.
Future<void> _actualizar() async {
  try {
    await InAppUpdate.performImmediateUpdate();
  } catch (_) {
    await abrirPlayStore();
  }
}

/// Opcional: si Play tiene una versión nueva la descarga en segundo plano. Silencioso fuera de Play.
Future<void> _ofrecerActualizacion() async {
  try {
    final info = await InAppUpdate.checkForUpdate();
    if (info.updateAvailability == UpdateAvailability.updateAvailable && info.flexibleUpdateAllowed) {
      await InAppUpdate.startFlexibleUpdate();
      await InAppUpdate.completeFlexibleUpdate();
    }
  } catch (_) {}
}

/// Envuelve toda la app (MaterialApp.builder): al abrir y al volver del segundo plano
/// consulta la versión mínima y, si esta compilación es menor, tapa todo con un bloqueo.
/// Sin red no bloquea. Las funciones se inyectan para poder probarlo.
class GuardiaVersion extends StatefulWidget {
  final Widget child;
  final Future<int> Function()? versionActual;
  final Future<int> Function()? versionMinima;
  final Future<void> Function()? actualizar;
  final Future<void> Function()? ofrecerActualizacion;

  const GuardiaVersion({
    super.key,
    required this.child,
    this.versionActual,
    this.versionMinima,
    this.actualizar,
    this.ofrecerActualizacion,
  });

  @override
  State<GuardiaVersion> createState() => _GuardiaVersionState();
}

class _GuardiaVersionState extends State<GuardiaVersion> with WidgetsBindingObserver {
  bool _bloqueado = false;
  bool _ofrecida = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_revisar());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_revisar());
  }

  Future<void> _revisar() async {
    try {
      final minima = await (widget.versionMinima ?? _versionMinima)();
      final actual = await (widget.versionActual ?? _versionActual)();
      final obsoleta = versionObsoleta(actual, minima);
      if (mounted && obsoleta != _bloqueado) setState(() => _bloqueado = obsoleta);
      if (!obsoleta && !_ofrecida) {
        _ofrecida = true;
        await (widget.ofrecerActualizacion ?? _ofrecerActualizacion)();
      }
    } catch (_) {
      // Sin red o servidor caído: nunca se bloquea.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(child: widget.child),
      if (_bloqueado)
        Positioned.fill(
          child: PopScope(
            canPop: false,
            child: Scaffold(
              backgroundColor: Colors.white,
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const CajaIcono(icono: Icons.system_update, color: ColoresApp.azul),
                      const SizedBox(height: 20),
                      const Text('Hay una nueva versión de Central GV',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      const Text('Actualízala para seguir usando la app.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: ColoresApp.gris)),
                      const SizedBox(height: 24),
                      BotonPrincipal(texto: 'Actualizar', icono: Icons.download, onPressed: () => (widget.actualizar ?? _actualizar)()),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
