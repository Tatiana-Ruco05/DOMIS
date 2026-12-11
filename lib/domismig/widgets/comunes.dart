import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../demo/datos_demo.dart';
import '../formato.dart';
import '../marca.dart';
import '../modelos.dart';
import '../tema.dart';

// ─── Botones con contorno y variantes ──────────────────────────────────────

/// Botón con borde (blanco por dentro). Variantes: gris, azul o rojo.
class BotonContorno extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onPressed;
  final Color borde;
  final Color color;
  final double alto;

  const BotonContorno({
    super.key,
    required this.texto,
    this.icono,
    required this.onPressed,
    this.borde = ColoresDomi.linea,
    this.color = ColoresDomi.tinta,
    this.alto = 56,
  });

  const BotonContorno.azul({super.key, required this.texto, this.icono, required this.onPressed, this.alto = 56})
      : borde = ColoresDomi.azul,
        color = ColoresDomi.azul;

  const BotonContorno.rojo({super.key, required this.texto, this.icono, required this.onPressed, this.alto = 56})
      : borde = const Color(0xFFF2B8B2),
        color = ColoresDomi.rojo;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: alto,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          backgroundColor: ColoresDomi.blanco,
          side: BorderSide(color: borde, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(alto < 50 ? 14 : 16)),
          textStyle: TextStyle(fontSize: alto < 50 ? 15 : 17, fontWeight: FontWeight.w700),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          if (icono != null) ...[Icon(icono, size: 20), const SizedBox(width: 6)],
          Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
        ]),
      ),
    );
  }
}

/// Botón relleno compacto (44 px) para acciones dentro de tarjetas.
class BotonChico extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onPressed;
  final Color fondo;
  final Color color;
  const BotonChico({
    super.key,
    required this.texto,
    this.icono,
    required this.onPressed,
    this.fondo = ColoresDomi.marca,
    this.color = ColoresDomi.blanco,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: fondo,
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icono != null) ...[Icon(icono, size: 18), const SizedBox(width: 6)],
          Text(texto),
        ]),
      ),
    );
  }
}

// ─── Interruptor, chip, avatar ─────────────────────────────────────────────

/// Interruptor verde de 60x36 (como el prototipo).
class InterruptorDomi extends StatelessWidget {
  final bool valor;
  final ValueChanged<bool> onChanged;
  final String etiqueta;
  const InterruptorDomi({super.key, required this.valor, required this.onChanged, required this.etiqueta});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: valor,
      label: etiqueta,
      button: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!valor);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 60,
          height: 36,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: valor ? ColoresDomi.verde : const Color(0xFFB7BCC6),
            borderRadius: BorderRadius.circular(18),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutBack,
            alignment: valor ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x38000000), blurRadius: 6, offset: Offset(0, 2))],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChipDomi extends StatelessWidget {
  final String texto;
  final Color fondo;
  final Color color;
  final IconData? icono;
  const ChipDomi(this.texto, {super.key, required this.fondo, required this.color, this.icono});

  const ChipDomi.marca(this.texto, {super.key, this.icono})
      : fondo = ColoresDomi.marca50,
        color = ColoresDomi.marcaTinta;
  const ChipDomi.verde(this.texto, {super.key, this.icono})
      : fondo = ColoresDomi.verde50,
        color = ColoresDomi.verdeTinta;
  const ChipDomi.rojo(this.texto, {super.key, this.icono})
      : fondo = ColoresDomi.rojo50,
        color = ColoresDomi.rojoTinta;
  const ChipDomi.azul(this.texto, {super.key, this.icono})
      : fondo = ColoresDomi.azul50,
        color = const Color(0xFF1849A9);
  const ChipDomi.gris(this.texto, {super.key, this.icono})
      : fondo = ColoresDomi.fondo2,
        color = ColoresDomi.tinta2;
  const ChipDomi.tinta(this.texto, {super.key, this.icono})
      : fondo = ColoresDomi.tinta,
        color = ColoresDomi.blanco;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icono != null) ...[Icon(icono, size: 13, color: color), const SizedBox(width: 4)],
        Flexible(
          child: Text(texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }
}

/// Foto de perfil circular. Sin foto: ilustración por defecto.
class AvatarDomi extends StatelessWidget {
  final double tamano;
  final bool anillo;
  const AvatarDomi({super.key, this.tamano = 44, this.anillo = false});

  @override
  Widget build(BuildContext context) {
    const url = DomiciliarioDemo.fotoUrl;
    final interior = ClipOval(
      child: url != null
          ? Image.network(url, width: tamano, height: tamano, fit: BoxFit.cover)
          : CustomPaint(size: Size.square(tamano), painter: _IlustracionAvatar()),
    );
    return Semantics(
      label: 'Foto de ${DomiciliarioDemo.nombre}',
      image: true,
      child: Container(
        padding: anillo ? const EdgeInsets.all(4) : EdgeInsets.zero,
        decoration: anillo
            ? const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x2414161F), blurRadius: 10, offset: Offset(0, 3))],
              )
            : null,
        child: interior,
      ),
    );
  }
}

class _IlustracionAvatar extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 64);
    c.drawRect(const Rect.fromLTWH(0, 0, 64, 64), Paint()..color = ColoresDomi.marca100);
    final cuerpo = Path()
      ..moveTo(10, 64)
      ..cubicTo(10, 51.5, 19.8, 44, 32, 44)
      ..cubicTo(44.2, 44, 54, 51.5, 54, 64)
      ..close();
    c.drawPath(cuerpo, Paint()..color = ColoresDomi.tinta);
    final cuello = Path()
      ..moveTo(27, 43)
      ..lineTo(37, 43)
      ..lineTo(37, 47.5)
      ..lineTo(32, 51)
      ..lineTo(27, 47.5)
      ..close();
    c.drawPath(cuello, Paint()..color = const Color(0xFFB97A55));
    c.drawCircle(const Offset(32, 31), 11.5, Paint()..color = const Color(0xFFC98B63));
    final casco = Path()
      ..moveTo(20, 30)
      ..cubicTo(20, 22.4, 25.4, 17.4, 32, 17.4)
      ..cubicTo(38.6, 17.4, 44, 22.4, 44, 30)
      ..lineTo(40.4, 30)
      ..cubicTo(39.3, 26.2, 36.4, 24, 32, 24)
      ..cubicTo(27.6, 24, 24.7, 26.2, 23.6, 30)
      ..close();
    c.drawPath(casco, Paint()..color = ColoresDomi.marca);
    final trazo = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawLine(const Offset(19, 30), const Offset(46.5, 30), trazo..color = ColoresDomi.marca600);
    c.drawLine(const Offset(44, 51), const Offset(48, 45), trazo..color = ColoresDomi.marca);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Etiqueta de rol "Domiciliario" con ícono de moto.
class ChipRol extends StatelessWidget {
  final bool oscuro;
  const ChipRol({super.key, this.oscuro = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: oscuro ? Colors.white.withValues(alpha: 0.1) : ColoresDomi.marca50,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.two_wheeler, size: 16, color: oscuro ? ColoresDomi.marca : ColoresDomi.marcaTinta),
        const SizedBox(width: 6),
        Text(Marca.rolUsuario,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: oscuro ? ColoresDomi.blanco : ColoresDomi.marcaTinta)),
      ]),
    );
  }
}

// ─── Encabezados y textos ──────────────────────────────────────────────────

/// Barra superior verde con título centrado y flecha para volver.
/// [alVolver] reemplaza la acción de la flecha (en las pestañas vuelve a Inicio).
PreferredSizeWidget barraDomi(
  BuildContext context,
  String titulo, {
  bool volver = true,
  VoidCallback? alVolver,
  List<Widget>? acciones,
}) {
  return AppBar(
    automaticallyImplyLeading: false,
    backgroundColor: ColoresDomi.marca,
    foregroundColor: Colors.white,
    centerTitle: true,
    leading: volver
        ? IconButton(
            tooltip: 'Volver',
            icon: const Icon(Icons.arrow_back, size: 26),
            onPressed: alVolver ?? () => Navigator.of(context).maybePop(),
          )
        : null,
    title: Text(titulo, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white)),
    actions: acciones,
  );
}

/// Título de grupo en mayúsculas (HOY · VIERNES 27 NOV).
class TituloGrupo extends StatelessWidget {
  final String texto;
  final EdgeInsets padding;
  const TituloGrupo(this.texto, {super.key, this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 8)});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(texto.toUpperCase(),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: ColoresDomi.gris)),
    );
  }
}

/// Etiqueta pequeña en mayúsculas para campos (RECOGIDA, ENTREGA…).
class Rotulo extends StatelessWidget {
  final String texto;
  final Color color;
  const Rotulo(this.texto, {super.key, this.color = ColoresDomi.gris});

  @override
  Widget build(BuildContext context) => Text(texto.toUpperCase(),
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: color));
}

// ─── Pedido: paradas, tarjeta ──────────────────────────────────────────────

class _Punto extends StatelessWidget {
  final bool recogida;
  const _Punto({required this.recogida});

  @override
  Widget build(BuildContext context) {
    return recogida
        ? Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: ColoresDomi.marca, width: 4.5),
            ),
          )
        : Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(color: ColoresDomi.tinta, borderRadius: BorderRadius.circular(5)),
          );
  }
}

class PuntoRuta extends StatelessWidget {
  final bool recogida;
  const PuntoRuta({super.key, required this.recogida});
  @override
  Widget build(BuildContext context) => _Punto(recogida: recogida);
}

/// Recogida → entrega con línea punteada entre los dos puntos.
class ParadasRuta extends StatelessWidget {
  final String recogidaDir;
  final String entregaDir;
  final String? recogidaNombre;
  final String? entregaNombre;
  const ParadasRuta({
    super.key,
    required this.recogidaDir,
    required this.entregaDir,
    this.recogidaNombre,
    this.entregaNombre,
  });

  factory ParadasRuta.dePedido(Pedido p, {bool mini = false}) => ParadasRuta(
        recogidaDir: p.recogida.direccion,
        entregaDir: p.entrega.direccion,
        recogidaNombre: mini ? p.recogida.nombre : null,
        entregaNombre: mini ? p.entrega.nombre : null,
      );

  Widget _parada(bool recogida, String dir, String? nombre) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 2), child: _Punto(recogida: recogida)),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Rotulo('${recogida ? 'Recogida' : 'Entrega'}${nombre != null ? ' · $nombre' : ''}'),
          const SizedBox(height: 2),
          Text(dir, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.35, color: ColoresDomi.tinta)),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned(
        left: 7,
        top: 22,
        bottom: 24,
        child: CustomPaint(painter: _LineaPunteada(), size: const Size(2, double.infinity)),
      ),
      Column(children: [
        _parada(true, recogidaDir, recogidaNombre),
        const SizedBox(height: 14),
        _parada(false, entregaDir, entregaNombre),
      ]),
    ]);
  }
}

class _LineaPunteada extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0xFFC3C8D1)
      ..strokeWidth = 2;
    for (double y = 0; y < s.height; y += 8) {
      c.drawLine(Offset(1, y), Offset(1, math.min(y + 4, s.height)), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Tarjeta de pedido disponible: negocio, cliente, valor, distancia,
/// "Ver mapa" y "Aceptar". La X de arriba rechaza el pedido.
class TarjetaPedido extends StatelessWidget {
  final Pedido pedido;
  final bool nuevo;
  final VoidCallback onAceptar;
  final VoidCallback onRechazar;
  final VoidCallback onVerMapa;
  const TarjetaPedido({
    super.key,
    required this.pedido,
    required this.nuevo,
    required this.onAceptar,
    required this.onRechazar,
    required this.onVerMapa,
  });

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: nuevo ? ColoresDomi.marca : ColoresDomi.linea, width: nuevo ? 2 : 1),
        boxShadow: [
          if (nuevo) const BoxShadow(color: ColoresDomi.marca50, spreadRadius: 5),
          const BoxShadow(color: Color(0x1414161F), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: ColoresDomi.marca50, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.storefront, color: ColoresDomi.marca, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(p.recogida.nombre,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                if (nuevo) const ChipDomi('Nuevo', fondo: ColoresDomi.marca, color: ColoresDomi.blanco),
              ]),
              const SizedBox(height: 3),
              _linea(Icons.location_on_outlined, p.recogida.direccion),
              const SizedBox(height: 6),
              _linea(Icons.south, 'Cliente: ${p.entrega.nombre}', fuerte: true),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Text(p.entrega.direccion, style: const TextStyle(fontSize: 13, color: ColoresDomi.tinta2)),
              ),
            ]),
          ),
          IconButton(
            tooltip: 'Rechazar pedido #${p.id}',
            visualDensity: VisualDensity.compact,
            onPressed: onRechazar,
            icon: const Icon(Icons.close, size: 20, color: ColoresDomi.gris),
          ),
        ]),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(children: [
            const Icon(Icons.location_on, size: 16, color: ColoresDomi.marca),
            const SizedBox(width: 3),
            Flexible(
              child: Text('${p.ruta.recogidaKm.toStringAsFixed(1).replaceAll('.', ',')} km a la recogida',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ColoresDomi.tinta2)),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: TarjetaDinero.pago(p.pagoRecogida, compacta: true)),
              const SizedBox(width: 8),
              Expanded(child: TarjetaDinero.domicilio(p.domicilio, compacta: true)),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton(
                  onPressed: onVerMapa,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ColoresDomi.marca600,
                    side: const BorderSide(color: ColoresDomi.marca, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Ver mapa'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 44,
                child: FilledButton(
                  onPressed: onAceptar,
                  style: FilledButton.styleFrom(
                    backgroundColor: ColoresDomi.marca,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Aceptar'),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _linea(IconData i, String t, {bool fuerte = false}) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(i, size: 15, color: ColoresDomi.gris)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(t,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: fuerte ? FontWeight.w600 : FontWeight.w400,
                  color: fuerte ? ColoresDomi.tinta : ColoresDomi.tinta2)),
        ),
      ]);
}

/// Tarjeta "cargando" mientras se actualizan los pedidos.
class TarjetaEsqueleto extends StatefulWidget {
  const TarjetaEsqueleto({super.key});
  @override
  State<TarjetaEsqueleto> createState() => _TarjetaEsqueletoState();
}

class _TarjetaEsqueletoState extends State<TarjetaEsqueleto> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _barra(double ancho, double alto, {double radio = 6}) => Container(
        width: ancho,
        height: alto,
        decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(radio)),
      );

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: ColoresDomi.linea, width: 1.5),
        ),
        child: LayoutBuilder(builder: (_, c) {
          final w = c.maxWidth;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _barra(110, 18),
            const SizedBox(height: 18),
            _barra(w * 0.86, 14),
            const SizedBox(height: 10),
            _barra(w * 0.7, 14),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(flex: 10, child: _barra(double.infinity, 52, radio: 16)),
              const SizedBox(width: 10),
              Expanded(flex: 14, child: _barra(double.infinity, 52, radio: 16)),
            ]),
          ]);
        }),
      ),
    );
  }
}

// ─── Pedido activo: etapas, contacto, dirección, dinero ────────────────────

/// Barra de progreso de 2 etapas (recogida / entrega).
class BarraEtapas extends StatelessWidget {
  final bool enRecogida;
  const BarraEtapas({super.key, required this.enRecogida});

  Widget _seg(Color color, Widget etiqueta) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 6, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(height: 6),
          etiqueta,
        ]),
      );

  Widget _texto(String t, Color c, [IconData? i]) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (i != null) ...[Icon(i, size: 14, color: c), const SizedBox(width: 4)],
        Text(t.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c)),
      ]);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: enRecogida ? 'Progreso: etapa 1 de 2, recogida' : 'Progreso: etapa 2 de 2, entrega',
      child: Row(children: [
        _seg(enRecogida ? ColoresDomi.marca : ColoresDomi.verde,
            enRecogida ? _texto('1 · Recogida', ColoresDomi.marcaTinta) : _texto('Recogido', ColoresDomi.verdeTinta, Icons.check)),
        const SizedBox(width: 6),
        _seg(enRecogida ? ColoresDomi.linea : ColoresDomi.tinta,
            enRecogida ? _texto('2 · Entrega', const Color(0xFF8A90A0), Icons.lock_outline) : _texto('2 · Entrega', ColoresDomi.tinta)),
      ]),
    );
  }
}

Future<void> llamar(BuildContext context, String numero) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: numero.replaceAll(' ', '')));
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo llamar al $numero')));
  }
}

/// Contacto (quien entrega o quien recibe) con botón verde para llamar.
class TarjetaContacto extends StatelessWidget {
  final bool recogida;
  final String rotulo;
  final String nombre;
  final String telefono;
  const TarjetaContacto({
    super.key,
    required this.recogida,
    required this.rotulo,
    required this.nombre,
    required this.telefono,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: recogida ? ColoresDomi.marca100 : ColoresDomi.tinta,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(recogida ? Icons.storefront_outlined : Icons.person_outline,
              color: recogida ? ColoresDomi.marcaTinta : Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rotulo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ColoresDomi.gris)),
            Text(nombre, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
            Row(children: [
              const Icon(Icons.phone_outlined, size: 14, color: ColoresDomi.tinta2),
              const SizedBox(width: 5),
              Flexible(child: Text(telefono, style: const TextStyle(fontSize: 14, color: ColoresDomi.tinta2))),
            ]),
          ]),
        ),
        Material(
          color: ColoresDomi.verde,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => llamar(context, telefono),
            child: Tooltip(
              message: 'Llamar a $nombre',
              child: const SizedBox(width: 48, height: 48, child: Icon(Icons.phone, color: Colors.white, size: 22)),
            ),
          ),
        ),
      ]),
    );
  }
}

class FilaDireccion extends StatelessWidget {
  final String rotulo;
  final String direccion;
  final String referencia;
  const FilaDireccion({super.key, required this.rotulo, required this.direccion, this.referencia = ''});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(Icons.location_on_outlined, color: ColoresDomi.azul, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Rotulo(rotulo),
            const SizedBox(height: 2),
            Text(direccion,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, color: ColoresDomi.tinta)),
            if (referencia.isNotEmpty)
              Text(referencia, style: const TextStyle(fontSize: 13, color: ColoresDomi.tinta2)),
          ]),
        ),
      ]),
    );
  }
}

/// Tarjeta de dinero: azul (pagas en la recogida) o verde (domicilio).
class TarjetaDinero extends StatelessWidget {
  final bool esPago;
  final String monto;
  final String nota;
  final bool vacio;
  final bool compacta;
  const TarjetaDinero({
    super.key,
    required this.esPago,
    required this.monto,
    required this.nota,
    this.vacio = false,
    this.compacta = false,
  });

  factory TarjetaDinero.pago(int v, {bool compacta = false}) => TarjetaDinero(
        esPago: true,
        monto: v == 0 && compacta ? 'Sin pago' : pesos(v),
        nota: v > 0 ? 'Entrega este valor al recoger' : 'No debes pagar nada',
        compacta: compacta,
      );

  factory TarjetaDinero.domicilio(ValorDomicilio d, {bool compacta = false}) => TarjetaDinero(
        esPago: false,
        monto: pesos(d.valor, siNulo: compacta ? 'Por definir' : 'Sin registrar'),
        nota: d.textoOrigen,
        vacio: d.valor == null,
        compacta: compacta,
      );

  @override
  Widget build(BuildContext context) {
    final tinta = esPago ? const Color(0xFF1849A9) : ColoresDomi.verdeTinta;
    return Container(
      padding: compacta ? const EdgeInsets.all(10) : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: esPago ? ColoresDomi.azul50 : ColoresDomi.verde50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: esPago ? const Color(0xFFC7D7F8) : const Color(0xFFBFE3CB), width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(esPago ? Icons.north_east : Icons.two_wheeler, size: 15, color: tinta),
          const SizedBox(width: 5),
          Flexible(child: Rotulo(esPago ? 'Pagas en la recogida' : 'Valor del domicilio', color: tinta)),
        ]),
        const SizedBox(height: 4),
        Text(monto,
            style: TextStyle(
              fontSize: vacio ? 17 : (compacta ? 19 : 23),
              fontWeight: FontWeight.w700,
              color: vacio ? ColoresDomi.tinta2 : ColoresDomi.tinta,
              fontFeatures: const [FontFeature.tabularFigures()],
            )),
        if (!compacta) ...[
          const SizedBox(height: 2),
          Text(nota, style: const TextStyle(fontSize: 12, color: ColoresDomi.tinta2)),
        ],
      ]),
    );
  }
}

// ─── Animaciones ───────────────────────────────────────────────────────────

/// Círculo con chulo que aparece animado (éxito).
class ChuloAnimado extends StatefulWidget {
  final Color color;
  final double tamano;
  const ChuloAnimado({super.key, this.color = ColoresDomi.verde, this.tamano = 112});

  @override
  State<ChuloAnimado> createState() => _ChuloAnimadoState();
}

class _ChuloAnimadoState extends State<ChuloAnimado> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        size: Size.square(widget.tamano),
        painter: _ChuloPainter(_c.value, widget.color),
      ),
    );
  }
}

class _ChuloPainter extends CustomPainter {
  final double t;
  final Color color;
  _ChuloPainter(this.t, this.color);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 112);
    final anillo = Curves.easeOutBack.transform((t / 0.5).clamp(0, 1));
    c.drawCircle(const Offset(56, 56), 52 * anillo.clamp(0, 1.2), Paint()..color = color.withValues(alpha: 0.12));
    c.drawCircle(const Offset(56, 56), 44 * anillo, Paint()..color = color);
    final pt = ((t - 0.4) / 0.5).clamp(0.0, 1.0);
    if (pt <= 0) return;
    final path = Path()
      ..moveTo(36, 57)
      ..lineTo(49, 70)
      ..lineTo(76, 42);
    final m = path.computeMetrics().first;
    c.drawPath(
      m.extractPath(0, m.length * Curves.easeOut.transform(pt)),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_ChuloPainter o) => o.t != t;
}

/// Confeti alrededor del chulo (entrega completada).
class Confeti extends StatefulWidget {
  const Confeti({super.key});
  @override
  State<Confeti> createState() => _ConfetiState();
}

class _ConfetiState extends State<Confeti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(size: const Size(300, 300), painter: _ConfetiPainter(_c.value)),
      ),
    );
  }
}

class _ConfetiPainter extends CustomPainter {
  final double t;
  _ConfetiPainter(this.t);
  static const _colores = [ColoresDomi.marca, Color(0xFFF2B33D), ColoresDomi.verde, Color(0xFFFFD166), ColoresDomi.marca100];

  @override
  void paint(Canvas c, Size s) {
    final centro = s.center(Offset.zero);
    final avance = Curves.easeOutCubic.transform(t);
    final opacidad = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
    for (var i = 0; i < 22; i++) {
      final a = i / 22 * math.pi * 2;
      final d = (90 + (i % 4) * 22) * avance;
      final pos = centro + Offset(math.cos(a) * d, math.sin(a) * d + 30 * t * t);
      final p = Paint()..color = _colores[i % _colores.length].withValues(alpha: opacidad.clamp(0, 1));
      c.save();
      c.translate(pos.dx, pos.dy);
      c.rotate(i * 0.65 + t * 4);
      if (i % 3 == 0) {
        c.drawCircle(Offset.zero, 4, p);
      } else {
        c.drawRect(const Rect.fromLTWH(-4, -2.5, 8, 5), p);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfetiPainter o) => o.t != t;
}

// ─── Barra inferior ────────────────────────────────────────────────────────

class BarraInferiorDomi extends StatelessWidget {
  final int indice;
  final ValueChanged<int> onTap;
  const BarraInferiorDomi({super.key, required this.indice, required this.onTap});

  /// Orden de las pestañas (ver `EstadoDomi.pestana`).
  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Inicio'),
    (Icons.history, Icons.history, 'Historial'),
    (Icons.map_outlined, Icons.map, 'Mapa'),
    (Icons.person_outline, Icons.person, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x1414161F), blurRadius: 12, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
          child: Row(children: [
            for (var i = 0; i < _tabs.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == indice,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(i == indice ? _tabs[i].$2 : _tabs[i].$1,
                            size: 26, color: i == indice ? ColoresDomi.marca : ColoresDomi.gris),
                        const SizedBox(height: 3),
                        Text(_tabs[i].$3,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == indice ? FontWeight.w700 : FontWeight.w500,
                              color: i == indice ? ColoresDomi.marca : ColoresDomi.gris,
                            )),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Muestra un mensaje corto abajo.
void avisar(BuildContext context, String texto, {IconData icono = Icons.info_outline, Color? color}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(milliseconds: 2400),
      backgroundColor: color ?? ColoresDomi.tinta,
      content: Row(children: [
        Icon(icono, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    ));
}
