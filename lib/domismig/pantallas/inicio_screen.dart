import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/logo.dart';
import 'notificaciones_screen.dart';
import 'pedidos_screen.dart';
import 'principal_screen.dart';

/// 3. Inicio: encabezado, disponibilidad, efectivo y pedidos nuevos.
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
        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: ColoresDomi.naranja,
            onRefresh: e.refrescar,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _Encabezado(onMenu: onMenu),
                const TarjetaDisponibilidad(),
                const _TarjetaEfectivo(),
                _TituloPedidos(),
                ...bloquePedidos(context, limite: 2),
                if (mas)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PedidosScreen())),
                      style: TextButton.styleFrom(
                        foregroundColor: ColoresDomi.azul,
                        minimumSize: const Size(double.infinity, 48),
                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('Ver los ${e.pedidos.length} pedidos nuevos'),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward, size: 18),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Lista de pedidos o el estado vacío / desconectado / cargando.
List<Widget> bloquePedidos(BuildContext context, {int? limite}) {
  final e = EstadoDomi.i;
  if (!e.conectado) {
    return [
      _Vacio(
        icono: Icons.two_wheeler,
        colorIcono: ColoresDomi.gris,
        fondoIcono: Colors.white,
        titulo: 'Estás desconectado',
        texto: 'Conéctate para empezar a recibir pedidos nuevos.',
        accion: BotonChico(
          texto: 'Conectarme',
          fondo: ColoresDomi.verde,
          color: Colors.white,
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
        colorIcono: ColoresDomi.naranjaTinta,
        fondoIcono: ColoresDomi.naranja50,
        titulo: 'Sin pedidos por ahora',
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconButton(tooltip: 'Abrir menú', icon: const Icon(Icons.menu, size: 26), onPressed: onMenu),
          const MarcaHorizontal(tamano: 21),
          const Spacer(),
          IconButton(
            tooltip: n > 0 ? 'Notificaciones, $n sin leer' : 'Notificaciones',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificacionesScreen())),
            icon: Badge(
              isLabelVisible: n > 0,
              label: Text('$n'),
              backgroundColor: ColoresDomi.rojo,
              child: Icon(e.nuevoId != null ? Icons.notifications_active : Icons.notifications_none, size: 26),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
          child: Row(children: [
            const AvatarDomi(tamano: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(DomiciliarioDemo.nombre,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                const Text('Domiciliario · ${DomiciliarioDemo.id}', style: TextStyle(fontSize: 13, color: ColoresDomi.gris)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Conectado / Desconectado con interruptor.
class TarjetaDisponibilidad extends StatelessWidget {
  const TarjetaDisponibilidad({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    final on = e.conectado;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      decoration: BoxDecoration(
        color: on ? ColoresDomi.verde50 : ColoresDomi.fondo2,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: on ? const Color(0xFFBFE3CB) : ColoresDomi.linea, width: 2),
      ),
      child: Row(children: [
        PuntoEstado(activo: on),
        const SizedBox(width: 14),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(on ? 'Conectado' : 'Desconectado',
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700, color: on ? ColoresDomi.verdeTinta : ColoresDomi.tinta)),
              Text(on ? 'Estás recibiendo pedidos nuevos' : 'No recibirás nuevas asignaciones',
                  style: const TextStyle(fontSize: 13, color: ColoresDomi.tinta2)),
            ]),
          ),
        ),
        InterruptorDomi(valor: on, etiqueta: 'Disponibilidad: conectado', onChanged: e.cambiarConexion),
      ]),
    );
  }
}

/// Punto verde que late (conectado) o gris (desconectado).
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

class _TarjetaEfectivo extends StatelessWidget {
  const _TarjetaEfectivo();

  @override
  Widget build(BuildContext context) {
    final ef = EstadoDomi.i.efectivo;
    const gris = Color(0xFFC3C7D1);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(color: ColoresDomi.tinta, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.account_balance_wallet_outlined, color: ColoresDomi.naranja),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('DINERO DISPONIBLE',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: gris)),
              Text(pesos(ef.disponible),
                  style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
          BotonChico(texto: 'Actualizar', icono: Icons.edit_outlined, onPressed: () => abrirEfectivo(context)),
        ]),
        const SizedBox(height: 10),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.1)),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Registrado por ti '),
                TextSpan(text: pesos(ef.registrado), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
              style: const TextStyle(fontSize: 13, color: gris),
            ),
          ),
          const Icon(Icons.schedule, size: 14, color: gris),
          const SizedBox(width: 5),
          Text(momento(ef.actualizado), style: const TextStyle(fontSize: 13, color: gris)),
        ]),
      ]),
    );
  }
}

class _TituloPedidos extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 10, 8),
      child: Row(children: [
        const Text('Pedidos nuevos', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
        if (e.conectado && !e.cargando) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: ColoresDomi.naranja, borderRadius: BorderRadius.circular(999)),
            child: Text('${e.pedidos.length}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ColoresDomi.tinta)),
          ),
        ],
        const Spacer(),
        BotonRefrescar(),
      ]),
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
  late final _ctrl = TextEditingController(text: miles(_e.efectivo.registrado));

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
    final pagos = _e.efectivo.pagosRecogidaHoy;
    final disponible = (_valor ?? 0) - pagos;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Actualizar efectivo', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
          const SizedBox(height: 6),
          const Text('Registra con cuánto dinero en efectivo cuentas para pagar en las recogidas.',
              style: TextStyle(fontSize: 15, color: ColoresDomi.gris)),
          const SizedBox(height: 18),
          const Text('Valor registrado',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ColoresDomi.tinta2)),
          const SizedBox(height: 8),
          CampoPesos(controller: _ctrl, onChanged: (_) => setState(() {}), autofocus: true),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              _filaCalc('Pagos en recogidas hoy', '− ${pesos(pagos)}'),
              const Divider(height: 1, color: ColoresDomi.linea),
              _filaCalc('Dinero disponible', pesos(disponible), fuerte: true),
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

  Widget _filaCalc(String a, String b, {bool fuerte = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Text(a, style: TextStyle(fontSize: 14, color: fuerte ? ColoresDomi.tinta : ColoresDomi.gris, fontWeight: fuerte ? FontWeight.w700 : FontWeight.w400)),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: FontWeight.w700, fontSize: fuerte ? 17 : 14, color: ColoresDomi.tinta)),
        ]),
      );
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
