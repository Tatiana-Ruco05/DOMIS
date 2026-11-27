import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'configuraciones_screen.dart';
import 'inicio_screen.dart';
import 'login_screen.dart';

/// Cierra la sesión y vuelve al inicio de sesión.
Future<void> cerrarSesion(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('¿Cerrar sesión?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
      content: Text(EstadoDomi.i.activo != null
          ? 'Tienes un pedido activo. Si cierras sesión, la central será avisada.'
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

/// 14. Perfil: foto, nombre, rol, disponibilidad y datos (sin cédula).
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Perfil', volver: false),
      body: ListenableBuilder(
        listenable: e,
        builder: (context, _) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child: Column(children: [
              const AvatarDomi(tamano: 96, anillo: true),
              const SizedBox(height: 12),
              const Text(DomiciliarioDemo.nombre,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
              const SizedBox(height: 8),
              const ChipRol(),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                decoration: BoxDecoration(
                  color: e.conectado ? ColoresDomi.verde50 : ColoresDomi.fondo2,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(children: [
                  PuntoEstado(activo: e.conectado),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(e.conectado ? 'Conectado' : 'Desconectado',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: e.conectado ? ColoresDomi.verdeTinta : ColoresDomi.tinta)),
                  ),
                  InterruptorDomi(valor: e.conectado, etiqueta: 'Disponibilidad: conectado', onChanged: e.cambiarConexion),
                ]),
              ),
            ]),
          ),
          const TituloGrupo('Mis datos'),
          const GrupoFilas(children: [
            FilaInfo(icono: Icons.mail_outline, rotulo: 'Correo', valor: DomiciliarioDemo.correo),
            FilaInfo(icono: Icons.phone_outlined, rotulo: 'Teléfono', valor: DomiciliarioDemo.telefono),
            FilaInfo(icono: Icons.badge_outlined, rotulo: 'ID de domiciliario', valor: DomiciliarioDemo.id),
          ]),
          const TituloGrupo('Cuenta'),
          GrupoFilas(children: [
            FilaAccion(icono: Icons.history, texto: 'Historial de pedidos', onTap: () => e.pestana.value = 1),
            FilaAccion(
              icono: Icons.tune,
              texto: 'Configuraciones',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConfiguracionesScreen())),
            ),
            FilaAccion(icono: Icons.logout, texto: 'Cerrar sesión', peligro: true, onTap: () => cerrarSesion(context)),
          ]),
        ]),
      ),
    );
  }
}

/// Grupo de filas en una tarjeta blanca con separadores.
class GrupoFilas extends StatelessWidget {
  final List<Widget> children;
  const GrupoFilas({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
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
