import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/logo.dart';
import 'configuraciones_screen.dart';
import 'inicio_screen.dart';
import 'perfil_screen.dart';

/// Menú lateral: foto circular, nombre, "Domiciliario", interruptor
/// conectado/desconectado. Opciones: Historial de pedidos, Configuraciones
/// y Cerrar sesión (no hay "Mis pedidos").
class MenuLateral extends StatelessWidget {
  const MenuLateral({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.84,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      child: ListenableBuilder(
        listenable: e,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 12, 12, 20),
            decoration: const BoxDecoration(
              color: ColoresDomi.tinta,
              borderRadius: BorderRadius.only(topRight: Radius.circular(28), bottomRight: Radius.circular(28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Cerrar menú',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const AvatarDomi(tamano: 76, anillo: true),
              const SizedBox(height: 12),
              const Text(DomiciliarioDemo.nombre,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 8),
              const ChipRol(oscuro: true),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  PuntoEstado(activo: e.conectado),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(e.conectado ? 'Conectado' : 'Desconectado',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                  InterruptorDomi(valor: e.conectado, etiqueta: 'Disponibilidad: conectado', onChanged: e.cambiarConexion),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          _Opcion(
            icono: Icons.history,
            texto: 'Historial de pedidos',
            onTap: () {
              Navigator.pop(context);
              e.pestana.value = 1;
            },
          ),
          _Opcion(
            icono: Icons.tune,
            texto: 'Configuraciones',
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConfiguracionesScreen()));
            },
          ),
          const Spacer(),
          _Opcion(
            icono: Icons.logout,
            texto: 'Cerrar sesión',
            peligro: true,
            onTap: () {
              // El menú se cierra antes del diálogo: se usa el contexto del navegador.
              final nav = Navigator.of(context);
              nav.pop();
              cerrarSesion(nav.context);
            },
          ),
          const Divider(height: 1, color: ColoresDomi.linea),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Row(children: [
                const MarcaHorizontal(tamano: 15),
                const Spacer(),
                Text('v${DemoDatos.versionApp}', style: const TextStyle(fontSize: 12, color: ColoresDomi.gris)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  final bool peligro;
  const _Opcion({required this.icono, required this.texto, required this.onTap, this.peligro = false});

  @override
  Widget build(BuildContext context) {
    final color = peligro ? ColoresDomi.rojoTinta : ColoresDomi.tinta;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: peligro ? ColoresDomi.rojo50 : ColoresDomi.fondo2, borderRadius: BorderRadius.circular(12)),
          child: Icon(icono, color: color, size: 22),
        ),
        title: Text(texto, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color)),
        trailing: peligro ? null : const Icon(Icons.chevron_right, color: ColoresDomi.gris),
      ),
    );
  }
}
