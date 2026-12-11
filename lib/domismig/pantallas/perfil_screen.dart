import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../marca.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'chat_screen.dart';
import 'configuraciones_screen.dart';
import 'login_screen.dart';

/// Cierra la sesión y vuelve al inicio de sesión.
Future<void> cerrarSesion(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('¿Cerrar sesión?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
      content: Text(EstadoDomi.i.activo != null
          ? 'Tienes un pedido activo. Podrás retomarlo cuando vuelvas a entrar en este dispositivo.'
          : 'Dejarás de recibir pedidos hasta que vuelvas a entrar.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(backgroundColor: ColoresDomi.rojoTinta),
          child: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  EstadoDomi.i.cerrarSesion();
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginDomiScreen()),
    (_) => false,
  );
}

/// 14. Mi perfil: foto, nombre, rol y datos (SIN cédula: regla del
/// proyecto). Botones de Chat, Configuración y Cerrar sesión.
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Mi perfil', alVolver: () => e.pestana.value = 0),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Row(children: [
              AvatarDomi(tamano: 84, anillo: true),
              SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(DomiciliarioDemo.nombre,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                  SizedBox(height: 2),
                  Text(Marca.rolUsuario, style: TextStyle(fontSize: 14, color: ColoresDomi.gris)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            const Divider(height: 1, color: ColoresDomi.linea),
            const SizedBox(height: 4),
            const FilaInfo(icono: Icons.phone_outlined, rotulo: 'Teléfono', valor: DomiciliarioDemo.telefono),
            const FilaInfo(icono: Icons.mail_outline, rotulo: 'Correo', valor: DomiciliarioDemo.correo),
            const FilaInfo(icono: Icons.location_on_outlined, rotulo: 'Dirección', valor: DomiciliarioDemo.direccion),
            const FilaInfo(icono: Icons.two_wheeler, rotulo: 'Placa', valor: DomiciliarioDemo.placa),
            const FilaInfo(icono: Icons.badge_outlined, rotulo: 'ID de domiciliario', valor: DomiciliarioDemo.id),
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatScreen())),
                icon: const Icon(Icons.chat_bubble_outline, size: 20),
                label: const Text('Chat'),
                style: FilledButton.styleFrom(
                  backgroundColor: ColoresDomi.marca,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        GrupoFilas(margen: EdgeInsets.zero, children: [
          FilaAccion(
            icono: Icons.settings_outlined,
            texto: 'Configuración',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConfiguracionesScreen())),
          ),
          FilaAccion(icono: Icons.logout, texto: 'Cerrar sesión', peligro: true, onTap: () => cerrarSesion(context)),
        ]),
      ]),
    );
  }
}

/// Grupo de filas en una tarjeta blanca con separadores.
class GrupoFilas extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets margen;
  const GrupoFilas({super.key, required this.children, this.margen = const EdgeInsets.symmetric(horizontal: 16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margen,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 64, color: ColoresDomi.linea),
          children[i],
        ],
      ]),
    );
  }
}

class _IconoFila extends StatelessWidget {
  final IconData icono;
  final bool peligro;
  const _IconoFila(this.icono, {this.peligro = false});

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: peligro ? ColoresDomi.rojo50 : ColoresDomi.fondo2, borderRadius: BorderRadius.circular(12)),
        child: Icon(icono, size: 20, color: peligro ? ColoresDomi.rojoTinta : ColoresDomi.tinta2),
      );
}

class FilaInfo extends StatelessWidget {
  final IconData icono;
  final String rotulo;
  final String valor;
  const FilaInfo({super.key, required this.icono, required this.rotulo, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        _IconoFila(icono),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rotulo, style: const TextStyle(fontSize: 12, color: ColoresDomi.gris)),
            Text(valor, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresDomi.tinta)),
          ]),
        ),
      ]),
    );
  }
}

class FilaAccion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? subtitulo;
  final VoidCallback onTap;
  final bool peligro;
  final Widget? alFinal;
  const FilaAccion({
    super.key,
    required this.icono,
    required this.texto,
    this.subtitulo,
    required this.onTap,
    this.peligro = false,
    this.alFinal,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          _IconoFila(icono, peligro: peligro),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(texto,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600, color: peligro ? ColoresDomi.rojoTinta : ColoresDomi.tinta)),
              if (subtitulo != null) Text(subtitulo!, style: const TextStyle(fontSize: 13, color: ColoresDomi.gris)),
            ]),
          ),
          alFinal ?? (peligro ? const SizedBox.shrink() : const Icon(Icons.chevron_right, color: ColoresDomi.gris)),
        ]),
      ),
    );
  }
}
