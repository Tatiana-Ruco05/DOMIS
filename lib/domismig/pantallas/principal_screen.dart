import 'dart:async';

import 'package:flutter/material.dart';

import '../estado.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'aceptado_screen.dart';
import 'historial_screen.dart';
import 'mapa_screen.dart';
import 'inicio_screen.dart';
import 'menu_lateral.dart';
import 'pedido_activo_screen.dart';
import 'pedidos_screen.dart';
import 'perfil_screen.dart';

/// Contenedor principal después de iniciar sesión: barra inferior
/// (Inicio · Historial · Mapa · Perfil), menú lateral y aviso de pedido nuevo.
///
/// Regla: con un pedido activo, Inicio muestra la etapa en curso
/// (recogida o entrega) en lugar de la lista de pedidos.
class PrincipalScreen extends StatefulWidget {
  const PrincipalScreen({super.key});

  @override
  State<PrincipalScreen> createState() => _PrincipalScreenState();
}

class _PrincipalScreenState extends State<PrincipalScreen> {
  final _e = EstadoDomi.i;
  final _scaffold = GlobalKey<ScaffoldState>();
  StreamSubscription<String>? _subAvisos;

  @override
  void initState() {
    super.initState();
    _subAvisos = _e.avisos.listen((t) {
      if (mounted) avisar(context, t);
    });
    _e.alIniciarSesion();
  }

  @override
  void dispose() {
    _subAvisos?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _e.pestana,
      builder: (context, indice, _) => PopScope(
        canPop: indice == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _e.pestana.value = 0;
        },
        child: Scaffold(
          key: _scaffold,
          drawer: const MenuLateral(),
          body: Stack(children: [
            IndexedStack(index: indice, children: [
              ListenableBuilder(
                listenable: _e,
                builder: (_, __) {
                  final enCurso = _e.activo != null && _e.etapa != null && _e.etapa != Etapa.aceptado;
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    child: enCurso
                        ? PedidoActivoVista(key: ValueKey('activo-${_e.etapa == Etapa.recogida}'))
                        : InicioVista(onMenu: () => _scaffold.currentState?.openDrawer()),
                  );
                },
              ),
              const HistorialScreen(),
              const MapaScreen(),
              const PerfilScreen(),
            ]),
            const _AvisoEntrante(),
          ]),
          bottomNavigationBar: BarraInferiorDomi(indice: indice, onTap: (i) => _e.pestana.value = i),
        ),
      ),
    );
  }
}

/// Aceptar un pedido desde cualquier pantalla (tarjetas de Inicio y lista).
void aceptarPedido(BuildContext context, Pedido p) {
  final error = EstadoDomi.i.aceptar(p);
  if (error != null) {
    avisar(context, error, icono: Icons.error_outline, color: ColoresDomi.rojoTinta);
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AceptadoScreen()));
}

/// Banner superior "Nuevo pedido asignado" (con la app abierta).
class _AvisoEntrante extends StatelessWidget {
  const _AvisoEntrante();

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return ValueListenableBuilder<Pedido?>(
      valueListenable: e.entrante,
      builder: (context, p, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, a) => SlideTransition(
            position: Tween(begin: const Offset(0, -1.2), end: Offset.zero)
                .animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
            child: child,
          ),
          child: p == null
              ? const SizedBox.shrink()
              : SafeArea(
                  key: ValueKey(p.id),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Material(
                      color: ColoresDomi.tinta,
                      elevation: 10,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Row(children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: ColoresDomi.marca, borderRadius: BorderRadius.circular(14)),
                            child: const Icon(Icons.notifications_active_outlined, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Nuevo pedido asignado',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                              Text('#${p.id} · Recoge en ${p.recogida.nombre}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Color(0xFFD4D7DF), fontSize: 13)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 38,
                            child: FilledButton(
                              onPressed: () {
                                e.entrante.value = null;
                                e.pestana.value = 0;
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PedidosScreen()));
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: ColoresDomi.marca,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                textStyle: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              child: const Text('Ver'),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
