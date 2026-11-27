import 'dart:io';

import 'package:flutter/material.dart';

import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';

/// 11. Historial: pedidos entregados y cancelados agrupados por día.
class HistorialScreen extends StatelessWidget {
  const HistorialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Historial', volver: false),
      body: ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final grupos = <String, List<PedidoHistorial>>{};
          for (final h in e.historial) {
            grupos.putIfAbsent(grupoDia(h.fecha), () => []).add(h);
          }
          if (grupos.isEmpty) {
            return const Center(child: Text('Aún no tienes pedidos en tu historial.', style: TextStyle(color: ColoresDomi.gris)));
          }
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            for (final g in grupos.entries) ...[
              TituloGrupo(g.key),
              for (final h in g.value) _TarjetaHistorial(h),
            ],
          ]);
        },
      ),
    );
  }
}

class _TarjetaHistorial extends StatelessWidget {
  final PedidoHistorial h;
  const _TarjetaHistorial(this.h);

  @override
  Widget build(BuildContext context) {
    final ok = h.estado == EstadoFinal.entregado;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetalleScreen(h: h))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ok ? ColoresDomi.verde50 : ColoresDomi.rojo50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(ok ? Icons.check : Icons.close, color: ok ? ColoresDomi.verde : ColoresDomi.rojo),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Wrap: en pantallas angostas la etiqueta baja de línea en vez de desbordarse.
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('#${h.id}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                    ok ? const ChipDomi.verde('Entregado') : const ChipDomi.rojo('Cancelado'),
                  ]),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.location_on_outlined, size: 16, color: ColoresDomi.gris),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(h.entregaDireccion,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, color: ColoresDomi.tinta2)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text('${fecha(h.fecha)} · ${hora(h.fecha)}', style: const TextStyle(fontSize: 13, color: ColoresDomi.gris)),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(h.domicilio != null ? pesos(h.domicilio) : '—',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                Text(h.domicilio != null ? 'Domicilio' : 'Sin valor', style: const TextStyle(fontSize: 12, color: ColoresDomi.gris)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 12. Detalle de un pedido del historial.
class DetalleScreen extends StatelessWidget {
  final PedidoHistorial h;
  const DetalleScreen({super.key, required this.h});

  @override
  Widget build(BuildContext context) {
    final ok = h.estado == EstadoFinal.entregado;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Pedido #${h.id}'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ok ? ColoresDomi.verde50 : ColoresDomi.rojo50,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(children: [
            Icon(ok ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                color: ok ? ColoresDomi.verde : ColoresDomi.rojo, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ok ? 'Entregado' : 'Cancelado',
                    style: TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700, color: ok ? ColoresDomi.verdeTinta : ColoresDomi.rojoTinta)),
                Text(ok ? '${fecha(h.fecha)} a las ${hora(h.fecha)}' : (h.motivo ?? 'Cancelado por la central.'),
                    style: const TextStyle(fontSize: 14, color: ColoresDomi.tinta2)),
              ]),
            ),
          ]),
        ),
        _Seccion(titulo: 'Recorrido', child: _LineaTiempo(h: h)),
        _Seccion(
          titulo: 'Puntos del servicio',
          child: ParadasRuta(
            recogidaDir: h.recogidaDireccion,
            entregaDir: h.entregaDireccion,
            recogidaNombre: h.recogidaNombre,
            entregaNombre: h.entregaNombre,
          ),
        ),
        _Seccion(
          titulo: 'Valores',
          child: Column(children: [
            _fila('Pagado en la recogida', pesos(h.pagoRecogida)),
            const Divider(height: 1, color: ColoresDomi.linea),
            _fila('Valor del domicilio', h.domicilio != null ? pesos(h.domicilio) : 'Sin valor registrado', verde: true),
          ]),
        ),
        _Seccion(
          titulo: 'Evidencia de entrega',
          child: h.fotoRuta != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(File(h.fotoRuta!), height: 200, width: double.infinity, fit: BoxFit.cover),
                )
              : h.conFoto
                  ? const _FotoDemo()
                  : Text(ok ? 'Se entregó sin fotografía.' : 'No aplica: el pedido fue cancelado.',
                      style: const TextStyle(color: ColoresDomi.gris)),
        ),
      ]),
    );
  }

  Widget _fila(String a, String b, {bool verde = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Text(a, style: const TextStyle(fontSize: 14, color: ColoresDomi.gris)),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: FontWeight.w700, color: verde ? ColoresDomi.verde : ColoresDomi.tinta)),
        ]),
      );
}

class _Seccion extends StatelessWidget {
  final String titulo;
  final Widget child;
  const _Seccion({required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

class _LineaTiempo extends StatelessWidget {
  final PedidoHistorial h;
  const _LineaTiempo({required this.h});

  @override
  Widget build(BuildContext context) {
    final cancelado = h.estado == EstadoFinal.cancelado;
    return Column(children: [
      for (var i = 0; i < h.linea.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 20,
              child: Column(children: [
                const SizedBox(height: 3),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cancelado && i == h.linea.length - 1 ? ColoresDomi.rojo : ColoresDomi.verde,
                  ),
                ),
                if (i < h.linea.length - 1) Expanded(child: Container(width: 2, color: ColoresDomi.linea)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: i < h.linea.length - 1 ? 16 : 0),
                child: Row(children: [
                  Text(h.linea[i].evento, style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                  const Spacer(),
                  Text(hora(h.linea[i].en), style: const TextStyle(color: ColoresDomi.gris)),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// Foto de evidencia ilustrada (los pedidos de prueba no tienen foto real).
class _FotoDemo extends StatelessWidget {
  const _FotoDemo();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 180,
        color: const Color(0xFFE9DFD3),
        child: Stack(children: [
          Positioned(left: 0, right: 0, bottom: 0, height: 45, child: Container(color: const Color(0xFFB9A894))),
          Align(
            alignment: const Alignment(0, 0.2),
            child: Container(width: 100, height: 130, color: const Color(0xFF7A4E35)),
          ),
          Align(
            alignment: const Alignment(0.15, 0.62),
            child: Container(
              width: 54,
              height: 38,
              decoration: BoxDecoration(color: const Color(0xFFD99A5B), borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const Positioned(left: 10, bottom: 10, child: ChipDomi('Foto de prueba', fondo: Colors.black54, color: Colors.white)),
        ]),
      ),
    );
  }
}
