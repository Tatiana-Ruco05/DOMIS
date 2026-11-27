import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/controles.dart';
import '../widgets/mapa_domi.dart';
import 'confirmar_screen.dart';
import 'inicio_screen.dart';
import 'navegacion_screen.dart';

/// 6 y 7. Pedido activo: etapa de recogida o de entrega (mapa arriba y la
/// información del pedido en una hoja inferior).
class PedidoActivoVista extends StatefulWidget {
  const PedidoActivoVista({super.key});

  @override
  State<PedidoActivoVista> createState() => _PedidoActivoVistaState();
}

class _PedidoActivoVistaState extends State<PedidoActivoVista> {
  final _e = EstadoDomi.i;
  final _mapa = GlobalKey<MapaDomiState>();

  Future<void> _yaRecogi() async {
    // Animación "Recogida confirmada" y luego pasa a la entrega.
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.white.withValues(alpha: 0.96),
      pageBuilder: (_, __, ___) => const _RecogidaConfirmada(),
    );
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    Navigator.of(context).pop();
    _e.confirmarRecogida();
  }

  void _yaLlegue() {
    _e.llegue();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConfirmarScreen()));
  }

  void _navegar(Pedido p, bool recogida) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => NavegacionScreen(pedido: p, haciaRecogida: recogida)));
  }

  @override
  Widget build(BuildContext context) {
    final p = _e.activo;
    if (p == null) return const SizedBox.shrink();
    final recogida = _e.etapa == Etapa.recogida;
    final destino = recogida ? p.recogida : p.entrega;
    final yo = recogida ? DemoDatos.miUbicacion : p.recogida.punto;
    final altoMapa = MediaQuery.sizeOf(context).height * 0.34;

    return Column(children: [
      SizedBox(
        height: altoMapa + 26,
        child: Stack(children: [
          Positioned.fill(
            child: MapaDomi(
              key: _mapa,
              yo: yo,
              destino: destino.punto,
              esRecogida: recogida,
              margen: EdgeInsets.fromLTRB(48, MediaQuery.paddingOf(context).top + 70, 48, 56),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 16,
            child: _PildoraEtapa(recogida: recogida),
          ),
          Positioned(
            right: 16,
            bottom: 40,
            child: BotonFlotante(
              icono: Icons.my_location,
              descripcion: 'Centrar en mi ubicación',
              onTap: () => _mapa.currentState?.recentrar(),
            ),
          ),
        ]),
      ),
      Expanded(
        child: Transform.translate(
          offset: const Offset(0, -26),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: Color(0x1414161F), blurRadius: 24, offset: Offset(0, -8))],
            ),
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 14), children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(color: ColoresDomi.linea, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BarraEtapas(enRecogida: recogida),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Rotulo('Pedido'),
                        Text('#${p.id}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                      ]),
                    ),
                    recogida ? const ChipDomi.naranja('Ve a recoger') : const ChipDomi.tinta('Ve a entregar'),
                  ]),
                  const SizedBox(height: 12),
                  TarjetaContacto(
                    recogida: recogida,
                    rotulo: recogida ? 'Entrega el pedido' : 'Recibe el pedido',
                    nombre: destino.nombre,
                    telefono: destino.contacto,
                  ),
                  const SizedBox(height: 14),
                  FilaDireccion(
                    rotulo: recogida ? 'Dirección de recogida' : 'Dirección de entrega',
                    direccion: destino.direccion,
                    referencia: destino.referencia,
                  ),
                  const SizedBox(height: 14),
                  if (recogida)
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: TarjetaDinero.pago(p.pagoRecogida)),
                        const SizedBox(width: 10),
                        Expanded(child: TarjetaDinero.domicilio(p.domicilio)),
                      ]),
                    )
                  else ...[
                    CajaValorDomicilio(pedido: p),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(children: [
                        const Icon(Icons.check_circle_outline, size: 18, color: ColoresDomi.verde),
                        const SizedBox(width: 8),
                        const Text('Pagaste en la recogida', style: TextStyle(fontSize: 14, color: ColoresDomi.gris)),
                        const Spacer(),
                        Text(pesos(p.pagoRecogida),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresDomi.tinta2)),
                      ]),
                    ),
                  ],
                ]),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: ColoresDomi.linea))),
                child: Row(children: [
                  Expanded(
                    flex: 10,
                    child: BotonContorno.azul(texto: 'Navegar', icono: Icons.navigation_outlined, onPressed: () => _navegar(p, recogida)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 15,
                    child: recogida
                        ? BotonDomi(texto: 'Ya recogí', icono: Icons.check, onPressed: _yaRecogi)
                        : BotonDomi(
                            texto: 'Ya llegué',
                            icono: Icons.flag_outlined,
                            fondo: ColoresDomi.tinta,
                            colorTexto: Colors.white,
                            onPressed: _yaLlegue,
                          ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _PildoraEtapa extends StatelessWidget {
  final bool recogida;
  const _PildoraEtapa({required this.recogida});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
      decoration: BoxDecoration(
        color: recogida ? ColoresDomi.naranja : ColoresDomi.tinta,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [BoxShadow(color: Color(0x2E14161F), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(recogida ? Icons.storefront_outlined : Icons.flag_outlined,
            size: 18, color: recogida ? ColoresDomi.tinta : Colors.white),
        const SizedBox(width: 8),
        Text(recogida ? 'Etapa 1 de 2 · Recogida' : 'Etapa 2 de 2 · Entrega',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: recogida ? ColoresDomi.tinta : Colors.white)),
      ]),
    );
  }
}

class _RecogidaConfirmada extends StatelessWidget {
  const _RecogidaConfirmada();

  @override
  Widget build(BuildContext context) {
    return const Material(
      color: Colors.transparent,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ChuloAnimado(color: ColoresDomi.naranja),
          SizedBox(height: 20),
          Text('Recogida confirmada', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
          SizedBox(height: 6),
          Text('Ahora dirígete al punto de entrega', style: TextStyle(fontSize: 16, color: ColoresDomi.tinta2)),
        ]),
      ),
    );
  }
}

/// Valor del domicilio en la entrega:
/// - fijado por la central: se muestra; "Modificar" solo si está autorizado;
/// - sin valor: el domiciliario lo ingresa.
class CajaValorDomicilio extends StatefulWidget {
  final Pedido pedido;
  const CajaValorDomicilio({super.key, required this.pedido});

  @override
  State<CajaValorDomicilio> createState() => _CajaValorDomicilioState();
}

class _CajaValorDomicilioState extends State<CajaValorDomicilio> {
  bool _editando = false;
  late final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _editar() {
    final v = widget.pedido.domicilio.valor;
    _ctrl.text = v != null ? miles(v) : '';
    setState(() => _editando = true);
  }

  void _guardar() {
    final error = EstadoDomi.i.guardarValor(soloDigitos(_ctrl.text) ?? 0);
    if (error != null) {
      avisar(context, error, icono: Icons.error_outline, color: ColoresDomi.rojoTinta);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _editando = false);
    avisar(context, 'Valor del domicilio guardado', icono: Icons.check, color: ColoresDomi.verde);
  }

  Widget _cabecera(Widget chip) => Row(children: [
        const Icon(Icons.two_wheeler, size: 16, color: ColoresDomi.verdeTinta),
        const SizedBox(width: 6),
        const Expanded(child: Rotulo('Valor del domicilio', color: ColoresDomi.verdeTinta)),
        chip,
      ]);

  @override
  Widget build(BuildContext context) {
    final d = widget.pedido.domicilio;
    final sinValor = d.valor == null;
    if (_editando || sinValor) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: ColoresDomi.verde, width: 2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _cabecera(sinValor ? const ChipDomi.gris('Sin valor registrado') : const ChipDomi.azul('Autorizado para modificar')),
          const SizedBox(height: 10),
          CampoPesos(controller: _ctrl),
          const SizedBox(height: 8),
          Text(
            sinValor
                ? 'La central no registró un valor. Ingrésalo para este servicio.'
                : 'Valor original de la central: ${pesos(d.valorOriginal)}',
            style: const TextStyle(fontSize: 13, color: ColoresDomi.tinta2),
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (!sinValor) ...[
              SizedBox(
                width: 120,
                child: BotonContorno(texto: 'Cancelar', alto: 44, onPressed: () => setState(() => _editando = false)),
              ),
              const SizedBox(width: 8),
            ],
            BotonChico(texto: 'Guardar valor', icono: Icons.check, fondo: ColoresDomi.verde, color: Colors.white, onPressed: _guardar),
          ]),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: ColoresDomi.verde50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBFE3CB), width: 2),
      ),
      child: Column(children: [
        _cabecera(d.origen == OrigenValor.central ? ChipDomi.verde(d.textoOrigen) : ChipDomi.azul(d.textoOrigen)),
        const SizedBox(height: 8),
        Row(children: [
          Text(pesos(d.valor),
              style: const TextStyle(
                  fontSize: 30, fontWeight: FontWeight.w700, color: ColoresDomi.tinta, fontFeatures: [FontFeature.tabularFigures()])),
          const Spacer(),
          if (d.editable)
            SizedBox(
              width: 132,
              child: BotonContorno(texto: 'Modificar', icono: Icons.edit_outlined, alto: 44, onPressed: _editar),
            )
          else
            const Row(children: [
              Icon(Icons.lock_outline, size: 16, color: ColoresDomi.gris),
              SizedBox(width: 4),
              Text('No modificable', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ColoresDomi.gris)),
            ]),
        ]),
      ]),
    );
  }
}

