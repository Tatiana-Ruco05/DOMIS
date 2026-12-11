import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../marca.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/logo.dart';
import 'ayuda_screen.dart';
import 'billetera_screen.dart';
import 'configuraciones_screen.dart';
import 'perfil_screen.dart';

/// Menú lateral: foto, nombre, rol y UN solo botón para activar o
/// desactivar la cuenta (recibir o no pedidos). Opciones: Mi billetera,
/// Historial de domicilios, Mapa, Mi perfil, Ajustes, Ayuda y soporte y
/// Cerrar sesión.
class MenuLateral extends StatelessWidget {
  const MenuLateral({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;

    void pestana(int i) {
      Navigator.pop(context);
      e.pestana.value = i;
    }

    void abrir(Widget pantalla) {
      Navigator.pop(context);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
    }

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.8,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      child: ListenableBuilder(
        listenable: e,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              Container(
                padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 18),
                decoration: const BoxDecoration(
                  color: ColoresDomi.marca50,
                  borderRadius: BorderRadius.only(topRight: Radius.circular(28)),
                ),
                child: const Column(children: [
                  AvatarDomi(tamano: 92, anillo: true),
                  SizedBox(height: 12),
                  Text(DomiciliarioDemo.nombre,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                  SizedBox(height: 2),
                  Text(Marca.rolUsuario, style: TextStyle(fontSize: 14, color: ColoresDomi.gris)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: BotonCuenta(activa: e.conectado, onPressed: () => e.cambiarConexion(!e.conectado)),
              ),
              const Divider(height: 20, indent: 16, endIndent: 16, color: ColoresDomi.linea),
              _Opcion(icono: Icons.account_balance_wallet_outlined, texto: 'Mi billetera', onTap: () => abrir(const BilleteraScreen())),
              _Opcion(icono: Icons.assignment_outlined, texto: 'Historial de domicilios', onTap: () => pestana(1)),
              _Opcion(icono: Icons.map_outlined, texto: 'Mapa', onTap: () => pestana(2)),
              _Opcion(icono: Icons.person_outline, texto: 'Mi perfil', onTap: () => pestana(3)),
              _Opcion(icono: Icons.settings_outlined, texto: 'Ajustes', onTap: () => abrir(const ConfiguracionesScreen())),
              _Opcion(icono: Icons.help_outline, texto: 'Ayuda y soporte', onTap: () => abrir(const AyudaScreen())),
              const Divider(height: 20, indent: 16, endIndent: 16, color: ColoresDomi.linea),
              _Opcion(
                icono: Icons.logout,
                texto: 'Cerrar sesión',
                onTap: () {
                  // El menú se cierra antes del diálogo: se usa el contexto del navegador.
                  final nav = Navigator.of(context);
                  nav.pop();
                  cerrarSesion(nav.context);
                },
              ),
            ]),
          ),
          Stack(alignment: Alignment.bottomRight, children: [
            const IlustracionCiudad(alto: 120),
            Padding(
              padding: EdgeInsets.fromLTRB(0, 0, 14, 8 + MediaQuery.paddingOf(context).bottom),
              child: Text('v${DemoDatos.versionApp}',
                  style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Botón único de la cuenta: verde "Activar cuenta" cuando está inactiva,
/// con borde rojo "Desactivar cuenta" cuando está activa.
class BotonCuenta extends StatelessWidget {
  final bool activa;
  final VoidCallback onPressed;
  const BotonCuenta({super.key, required this.activa, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        liveRegion: true,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: activa ? ColoresDomi.marca : const Color(0xFF9CA3AF),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(activa ? 'Cuenta activa · recibes pedidos' : 'Cuenta inactiva · no recibes pedidos',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: activa ? ColoresDomi.marcaTinta : ColoresDomi.gris)),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: SizedBox(
          key: ValueKey(activa),
          height: 50,
          child: activa
              ? OutlinedButton.icon(
                  onPressed: onPressed,
                  icon: const Icon(Icons.power_settings_new, size: 22),
                  label: const Text('Desactivar cuenta'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ColoresDomi.rojoTinta,
                    side: const BorderSide(color: Color(0xFFF2B8B2), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                )
              : FilledButton.icon(
                  onPressed: onPressed,
                  icon: const Icon(Icons.power_settings_new, size: 22),
                  label: const Text('Activar cuenta'),
                  style: FilledButton.styleFrom(
                    backgroundColor: ColoresDomi.marca,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
        ),
      ),
    ]);
  }
}

class _Opcion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  const _Opcion({required this.icono, required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListTile(
        onTap: onTap,
        dense: true,
        visualDensity: const VisualDensity(vertical: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icono, color: ColoresDomi.tinta, size: 24),
        title: Text(texto, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ColoresDomi.tinta)),
      ),
    );
  }
}
