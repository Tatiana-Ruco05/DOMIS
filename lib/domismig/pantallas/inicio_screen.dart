import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../formato.dart';
import '../marca.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'navegacion_screen.dart';
import 'notificaciones_screen.dart';
import 'pedidos_screen.dart';
import 'principal_screen.dart';

/// 3. Inicio: encabezado verde (foto, nombre, estado de la cuenta),
/// ganancias y domicilios de hoy, y domicilios disponibles.
class InicioVista extends StatelessWidget {
  final VoidCallback onMenu;
  const InicioVista({super.key, required this.onMenu});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return ListenableBuilder(
      listenable: e,
      builder: (context, _) {
        final mas = e.conectado && !e.cargando && e.pedidos.length > 2;
        return RefreshIndicator(
          color: ColoresDomi.marca,
          onRefresh: e.refrescar,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _Encabezado(onMenu: onMenu),
              Transform.translate(offset: const Offset(0, -30), child: const _Resumen()),
              _TituloPedidos(),
              ...bloquePedidos(context, limite: 2),
              if (mas)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PedidosScreen())),
                    style: TextButton.styleFrom(
                      foregroundColor: ColoresDomi.marca600,
                      minimumSize: const Size(double.infinity, 48),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('Ver los ${e.pedidos.length} domicilios disponibles'),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward, size: 18),
                    ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Lista de pedidos o el estado vacío / cuenta inactiva / cargando.
List<Widget> bloquePedidos(BuildContext context, {int? limite}) {
  final e = EstadoDomi.i;
  if (!e.conectado) {
    return [
      _Vacio(
        icono: Icons.power_settings_new,
        colorIcono: ColoresDomi.gris,
        fondoIcono: Colors.white,
        titulo: 'Tu cuenta está inactiva',
        texto: 'Actívala para empezar a recibir domicilios.',
        accion: BotonChico(
          texto: 'Activar cuenta',
          fondo: ColoresDomi.marca,
          onPressed: () => e.cambiarConexion(true),
        ),
      ),
    ];
  }
  if (e.cargando) return const [TarjetaEsqueleto(), TarjetaEsqueleto()];
  if (e.pedidos.isEmpty) {
    return const [
      _Vacio(
        icono: Icons.inventory_2_outlined,
        colorIcono: ColoresDomi.marcaTinta,
        fondoIcono: ColoresDomi.marca50,
        titulo: 'Sin domicilios por ahora',
        texto: 'Te avisaremos con sonido en cuanto llegue uno.',
      ),
    ];
  }
  final lista = limite != null ? e.pedidos.take(limite) : e.pedidos;
  return [
    for (final p in lista)
      TarjetaPedido(
        key: ValueKey(p.id),
        pedido: p,
        nuevo: e.nuevoId == p.id,
        onAceptar: () => aceptarPedido(context, p),
        onRechazar: () => _confirmarRechazo(context, p),
        onVerMapa: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => NavegacionScreen(pedido: p, haciaRecogida: true))),
      ),
  ];
}

Future<void> _confirmarRechazo(BuildContext context, Pedido p) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('¿Rechazar el pedido #${p.id}?', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
      content: const Text('El pedido vuelve a la central para que lo asigne a otro domiciliario.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(backgroundColor: ColoresDomi.rojo),
          child: const Text('Rechazar'),
        ),
      ],
    ),
  );
  if (ok == true) EstadoDomi.i.rechazar(p);
}

class _Encabezado extends StatelessWidget {
  final VoidCallback onMenu;
  const _Encabezado({required this.onMenu});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    final n = e.sinLeer;
    return Container(
      padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 4, 8, 48),
      decoration: const BoxDecoration(
        color: ColoresDomi.marca,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(children: [
        Row(children: [
          IconButton(
            tooltip: 'Abrir menú',
            icon: const Icon(Icons.menu, size: 28, color: Colors.white),
            onPressed: onMenu,
          ),
          const Spacer(),
          IconButton(
            tooltip: n > 0 ? 'Notificaciones, $n sin leer' : 'Notificaciones',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificacionesScreen())),
            icon: Badge(
              isLabelVisible: n > 0,
              label: Text('$n'),
              backgroundColor: ColoresDomi.rojo,
              child: Icon(e.nuevoId != null ? Icons.notifications_active : Icons.notifications_none,
                  size: 28, color: Colors.white),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
          child: Row(children: [
            const AvatarDomi(tamano: 76, anillo: true),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(DomiciliarioDemo.nombre,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
                Text(Marca.rolUsuario, style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: 8),
                _ChipEstado(activa: e.conectado, onTap: onMenu),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// "Disponible" / "Cuenta inactiva". Al tocarlo abre el menú, donde está el
/// único botón para activar o desactivar la cuenta.
class _ChipEstado extends StatelessWidget {
  final bool activa;
  final VoidCallback onTap;
  const _ChipEstado({required this.activa, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: activa ? 'Disponible. Toca para cambiar el estado de tu cuenta' : 'Cuenta inactiva. Toca para activarla',
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 5, 8, 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              PuntoEstado(activo: activa),
              Flexible(
                child: Text(activa ? 'Disponible' : 'Cuenta inactiva',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700, color: activa ? ColoresDomi.marcaTinta : ColoresDomi.gris)),
              ),
              const SizedBox(width: 2),
              Icon(Icons.keyboard_arrow_down, size: 18, color: activa ? ColoresDomi.marcaTinta : ColoresDomi.gris),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Ganancias de hoy y domicilios realizados hoy.
class _Resumen extends StatelessWidget {
  const _Resumen();

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        Expanded(child: _Cifra(icono: Icons.payments_outlined, valor: pesos(e.gananciasHoy), texto: 'Ganancias hoy')),
        const SizedBox(width: 12),
        Expanded(
            child: _Cifra(icono: Icons.assignment_turned_in_outlined, valor: '${e.realizadosHoy}', texto: 'Domicilios realizados')),
      ]),
    );
  }
}

class _Cifra extends StatelessWidget {
  final IconData icono;
  final String valor;
  final String texto;
  const _Cifra({required this.icono, required this.valor, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x1F14161F), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Column(children: [
        Icon(icono, color: ColoresDomi.marca, size: 28),
        const SizedBox(height: 6),
        Text(valor,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: ColoresDomi.marca600, fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(height: 2),
        Text(texto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: ColoresDomi.tinta2)),
      ]),
    );
  }
}

class _TituloPedidos extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 10, 8),
      child: Row(children: [
        const Icon(Icons.campaign_outlined, color: ColoresDomi.marca, size: 24),
        const SizedBox(width: 8),
        const Flexible(
          child: Text('Domicilios disponibles',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
        ),
        if (e.conectado && !e.cargando) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: ColoresDomi.marca, borderRadius: BorderRadius.circular(999)),
            child: Text('${e.pedidos.length}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ],
        const Spacer(),
        BotonRefrescar(),
      ]),
    );
  }
}

/// Punto verde que late (cuenta activa) o gris (inactiva).
class PuntoEstado extends StatefulWidget {
  final bool activo;
  const PuntoEstado({super.key, required this.activo});
  @override
  State<PuntoEstado> createState() => _PuntoEstadoState();
}

class _PuntoEstadoState extends State<PuntoEstado> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.activo ? ColoresDomi.verde : const Color(0xFF9CA3AF);
    return SizedBox(
      width: 24,
      height: 24,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(alignment: Alignment.center, children: [
          if (widget.activo)
            Container(
              width: 12 + 12 * _c.value,
              height: 12 + 12 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.35 * (1 - _c.value))),
            ),
          Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ]),
      ),
    );
  }
}

/// Botón que gira mientras se actualizan los pedidos.
class BotonRefrescar extends StatelessWidget {
  BotonRefrescar({super.key});
  final _e = EstadoDomi.i;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _e,
      builder: (_, __) => IconButton(
        tooltip: 'Actualizar pedidos',
        onPressed: _e.conectado && !_e.cargando ? _e.refrescar : null,
        icon: AnimatedRotation(
          turns: _e.cargando ? 2 : 0,
          duration: Duration(milliseconds: _e.cargando ? 1100 : 0),
          child: const Icon(Icons.refresh, size: 26),
        ),
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  final IconData icono;
  final Color colorIcono;
  final Color fondoIcono;
  final String titulo;
  final String texto;
  final Widget? accion;
  const _Vacio({
    required this.icono,
    required this.colorIcono,
    required this.fondoIcono,
    required this.titulo,
    required this.texto,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: fondoIcono, borderRadius: BorderRadius.circular(24)),
          child: Icon(icono, size: 32, color: colorIcono),
        ),
        const SizedBox(height: 10),
        Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
        const SizedBox(height: 4),
        Text(texto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: ColoresDomi.tinta2)),
        if (accion != null) ...[const SizedBox(height: 12), accion!],
      ]),
    );
  }
}

// ─── Hoja "Actualizar efectivo" ────────────────────────────────────────────

void abrirEfectivo(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => const _HojaEfectivo(),
  );
}

class _HojaEfectivo extends StatefulWidget {
  const _HojaEfectivo();
  @override
  State<_HojaEfectivo> createState() => _HojaEfectivoState();
}

class _HojaEfectivoState extends State<_HojaEfectivo> {
  final _e = EstadoDomi.i;
  late final _ctrl = TextEditingController(text: miles(_e.efectivo.disponible.clamp(0, _e.efectivo.registrado)));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  int? get _valor => soloDigitos(_ctrl.text);

  void _guardar() {
    final v = _valor;
    if (v == null) {
      avisar(context, 'Ingresa un valor válido', icono: Icons.error_outline, color: ColoresDomi.rojoTinta);
      return;
    }
    _e.actualizarEfectivo(v);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Actualizar saldo', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
          const SizedBox(height: 6),
          const Text('¿Cuánto efectivo tienes ahora para pagar en las recogidas?',
              style: TextStyle(fontSize: 15, color: ColoresDomi.gris)),
          const SizedBox(height: 18),
          const Text('Efectivo actual',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ColoresDomi.tinta2)),
          const SizedBox(height: 8),
          CampoPesos(controller: _ctrl, onChanged: (_) => setState(() {}), autofocus: true),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Expanded(
                child: Text('Nuevo saldo disponible', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Text(pesos(_valor), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: BotonContorno(texto: 'Cancelar', onPressed: () => Navigator.pop(context))),
            const SizedBox(width: 10),
            Expanded(
              child: BotonVerde(texto: 'Guardar', icono: Icons.check, onPressed: _guardar),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Botón verde de confirmación (Guardar / Confirmar).
class BotonVerde extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onPressed;
  const BotonVerde({super.key, required this.texto, this.icono, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: icono != null ? Icon(icono, size: 20) : const SizedBox.shrink(),
        label: Text(texto),
        style: FilledButton.styleFrom(
          backgroundColor: ColoresDomi.verde,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Campo grande para pesos: "$ 120.000", solo números, con puntos de miles.
class CampoPesos extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  const CampoPesos({super.key, required this.controller, this.onChanged, this.autofocus = false});

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder borde(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: 2));
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, _FormatoMiles()],
      onChanged: onChanged,
      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: ColoresDomi.tinta),
      decoration: InputDecoration(
        hintText: '0',
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 16, right: 6),
          child: Text(r'$', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.gris)),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: borde(ColoresDomi.linea),
        focusedBorder: borde(ColoresDomi.verde),
      ),
    );
  }
}

class _FormatoMiles extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final v = int.tryParse(newValue.text);
    if (v == null) return newValue.copyWith(text: '');
    final t = miles(v);
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}
