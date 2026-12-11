import 'package:flutter/material.dart';

import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'inicio_screen.dart';

/// Mi billetera: efectivo registrado menos los pagos desde el último registro.
class BilleteraScreen extends StatelessWidget {
  const BilleteraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Mi billetera'),
      body: ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final ef = e.efectivo;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [ColoresDomi.marca, ColoresDomi.marca600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x331B9A43), blurRadius: 16, offset: Offset(0, 6))],
              ),
              child: Column(children: [
                Row(children: [
                  const Icon(Icons.account_balance_wallet, color: Colors.white, size: 54),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('Saldo disponible',
                          style: TextStyle(fontSize: 15, color: Colors.white.withValues(alpha: 0.9))),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(pesos(ef.disponible),
                            style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                fontFeatures: [FontFeature.tabularFigures()])),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                SizedBox(
                  height: 46,
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => abrirEfectivo(context),
                    icon: const Icon(Icons.sync, size: 20),
                    label: const Text('Actualizar saldo'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ColoresDomi.marca600,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text('Registrado por ti ${pesos(ef.registrado)} · ${momento(ef.actualizado)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85))),
              ]),
            ),
            const SizedBox(height: 22),
            Row(children: [
              const Expanded(
                child: Text('Movimientos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
              ),
              if (e.movimientos.length > 3)
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MovimientosScreen())),
                  style: TextButton.styleFrom(foregroundColor: ColoresDomi.marca600),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Ver todos', style: TextStyle(fontWeight: FontWeight.w700)),
                    Icon(Icons.chevron_right, size: 20),
                  ]),
                ),
            ]),
            const SizedBox(height: 6),
            if (e.movimientos.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Aún no tienes movimientos.', textAlign: TextAlign.center, style: TextStyle(color: ColoresDomi.gris)),
              )
            else
              _ListaMovimientos(e.movimientos.take(3).toList()),
          ]);
        },
      ),
    );
  }
}

/// Todos los movimientos.
class MovimientosScreen extends StatelessWidget {
  const MovimientosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Movimientos'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [_ListaMovimientos(e.movimientos)],
      ),
    );
  }
}

class _ListaMovimientos extends StatelessWidget {
  final List<Movimiento> lista;
  const _ListaMovimientos(this.lista);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        for (var i = 0; i < lista.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 66, color: ColoresDomi.linea),
          _FilaMovimiento(lista[i]),
        ],
      ]),
    );
  }
}

class _FilaMovimiento extends StatelessWidget {
  final Movimiento m;
  const _FilaMovimiento(this.m);

  @override
  Widget build(BuildContext context) {
    final ingreso = m.tipo == TipoMovimiento.ingreso;
    final color = ingreso ? ColoresDomi.marca : ColoresDomi.azul;
    final signo = ingreso ? '+' : '-';
    return Semantics(
      label: '${m.concepto}, ${ingreso ? 'ingreso' : 'salida'} de ${pesos(m.valor)}, ${fecha(m.fecha)} ${hora(m.fecha)}'
          '${m.pendiente ? ', pendiente' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(ingreso ? Icons.add : Icons.remove, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.concepto, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresDomi.tinta)),
              const SizedBox(height: 2),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('${fecha(m.fecha)} · ${hora(m.fecha)}', style: const TextStyle(fontSize: 13, color: ColoresDomi.gris)),
                if (m.pendiente) const ChipDomi.azul('Pendiente'),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Text('$signo ${pesos(m.valor)}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ingreso ? ColoresDomi.marca600 : ColoresDomi.rojoTinta,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ]),
      ),
    );
  }
}
