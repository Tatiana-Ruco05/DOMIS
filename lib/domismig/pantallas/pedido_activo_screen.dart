import 'dart:async';

import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/controles.dart';
import '../widgets/mapa_domi.dart';
import 'chat_screen.dart';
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

  Future<void> _confirmarRecogida(Pedido pedido) async {
    if (pedido.pagoRecogida > 0) {
      final confirmada = await showDialog<bool>(
        context: context,
        builder: (dialogo) => AlertDialog(
          title: const Text('Confirmar recogida'),
          content: Text('¿Recibiste el pedido #${pedido.id} y pagaste ${pesos(pedido.pagoRecogida)}?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogo), child: const Text('Volver')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogo, true),
              child: const Text('Confirmar pago y recogida'),
            ),
          ],
        ),
      );
      if (confirmada != true) return;
    }
    if (mounted && _e.activo?.id == pedido.id) _e.confirmarRecogida();
  }

  Future<void> _reportarProblema(Pedido pedido, bool recogida) async {
    final motivo = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (hoja) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: [
            const ListTile(title: Text('¿Qué pasó con el pedido?', style: TextStyle(fontWeight: FontWeight.w700))),
            for (final opcion in [
              if (recogida) 'El pedido no está listo' else 'El cliente no contesta',
              'La dirección es incorrecta',
              'Otro problema',
            ])
              ListTile(title: Text(opcion), onTap: () => Navigator.pop(hoja, opcion)),
          ],
        ),
      ),
    );
    if (motivo == null || !mounted) return;

    final etapa = recogida ? 'Recogida' : 'Entrega';
    final borrador = 'Pedido #${pedido.id}\nEtapa: $etapa\nMotivo: $motivo';
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(borrador: borrador)));
  }

  Future<void> _cancelar() async {
    final motivo = await showDialog<String>(context: context, builder: (_) => const _DialogoCancelar());
    if (motivo == null || !mounted) return;
    final error = _e.cancelarServicio(motivo);
    if (error != null) avisar(context, error, icono: Icons.error_outline, color: ColoresDomi.rojoTinta);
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
    final altoMapa = MediaQuery.sizeOf(context).height * 0.3;

    return Column(children: [
      _Cabecera(recogida: recogida),
      SizedBox(
        height: altoMapa + 26,
        child: Stack(children: [
          Positioned.fill(
            child: MapaDomi(
              key: _mapa,
              yo: yo,
              destino: destino.punto,
              esRecogida: recogida,
              margen: const EdgeInsets.fromLTRB(48, 40, 48, 56),
            ),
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
                  const SizedBox(height: 12),
                  _TiempoEstimado(
                    desde: (recogida ? _e.aceptadoEn : _e.recogidoEn) ?? DateTime.now(),
                    minutos: recogida ? p.ruta.recogidaMin : p.ruta.entregaMin,
                  ),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Rotulo('Pedido'),
                        Text('#${p.id}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                      ]),
                    ),
                    recogida ? const ChipDomi.marca('Ve a recoger') : const ChipDomi.tinta('Ve a entregar'),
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
                        const Expanded(child: Text('Pagaste en la recogida', style: TextStyle(fontSize: 14, color: ColoresDomi.gris))),
                        const SizedBox(width: 8),
                        Text(pesos(p.pagoRecogida),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresDomi.tinta2)),
                      ]),
                    ),
                  ],
                  if (recogida) ...[
                    const SizedBox(height: 16),
                    BotonContorno.rojo(texto: 'Cancelar servicio', icono: Icons.close, alto: 48, onPressed: _cancelar),
                  ],
                ]),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: ColoresDomi.linea))),
                child: Column(children: [
                  TextButton.icon(
                    onPressed: () => _reportarProblema(p, recogida),
                    icon: const Icon(Icons.support_agent, size: 20),
                    label: const Text('Reportar problema'),
                  ),
                  Row(children: [
                    Expanded(
                      flex: 10,
                      child: BotonContorno.azul(
                        texto: 'Navegar',
                        icono: Icons.navigation_outlined,
                        onPressed: () => _navegar(p, recogida),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 15,
                      child: recogida
                          ? BotonDomi(texto: 'Confirmar recogida', onPressed: () => _confirmarRecogida(p))
                          : BotonDomi(
                              texto: _e.etapa == Etapa.llegada ? 'Confirmar entrega' : 'Ya llegué',
                              onPressed: _yaLlegue,
                            ),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Barra verde: "Servicio en curso" (recogida) o "Hacia el destino" (entrega).
class _Cabecera extends StatelessWidget {
  final bool recogida;
  const _Cabecera({required this.recogida});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ColoresDomi.marca,
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 14),
      child: Column(children: [
        Text(recogida ? 'Servicio en curso' : 'Hacia el destino',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white)),
        Text(recogida ? 'Etapa 1 de 2 · Recogida' : 'Etapa 2 de 2 · Entrega',
            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
      ]),
    );
  }
}

/// "Tiempo estimado 00:12:30": cuenta regresiva desde que empezó la etapa.
/// ETAPA DE DISEÑO: los minutos salen de la ruta de prueba; en la etapa real
/// los da el servicio de rutas.
class _TiempoEstimado extends StatefulWidget {
  final DateTime desde;
  final int minutos;
  const _TiempoEstimado({required this.desde, required this.minutos});

  @override
  State<_TiempoEstimado> createState() => _TiempoEstimadoState();
}

class _TiempoEstimadoState extends State<_TiempoEstimado> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resta = widget.desde.add(Duration(minutes: widget.minutos)).difference(DateTime.now());
    final s = resta.isNegative ? 0 : resta.inSeconds;
    String dos(int v) => v.toString().padLeft(2, '0');
    final texto = '${dos(s ~/ 3600)}:${dos(s % 3600 ~/ 60)}:${dos(s % 60)}';
    return Semantics(
      label: s == 0 ? 'Tiempo estimado cumplido' : 'Tiempo estimado: ${s ~/ 60} minutos',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const Expanded(child: Text('Tiempo estimado', style: TextStyle(fontSize: 14, color: ColoresDomi.tinta2))),
          const SizedBox(width: 8),
          const Icon(Icons.timer_outlined, size: 20, color: ColoresDomi.tinta),
          const SizedBox(width: 6),
          Text(texto,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: ColoresDomi.tinta, fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      ),
    );
  }
}

/// Pide el motivo para cancelar el servicio. Devuelve el motivo o null.
class _DialogoCancelar extends StatefulWidget {
  const _DialogoCancelar();

  @override
  State<_DialogoCancelar> createState() => _DialogoCancelarState();
}

class _DialogoCancelarState extends State<_DialogoCancelar> {
  static const _motivos = [
    'El negocio está cerrado',
    'No puedo llegar al punto de recogida',
    'Problema con el vehículo',
    'Otro motivo',
  ];
  String? _motivo;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('¿Cancelar el servicio?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('El pedido vuelve a la central. Cuéntanos por qué:'),
        const SizedBox(height: 8),
        RadioGroup<String>(
          groupValue: _motivo,
          onChanged: (v) => setState(() => _motivo = v),
          child: Column(children: [
            for (final m in _motivos)
              RadioListTile<String>(
                value: m,
                title: Text(m, style: const TextStyle(fontSize: 15)),
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: ColoresDomi.rojo,
              ),
          ]),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
        FilledButton(
          onPressed: _motivo == null ? null : () => Navigator.pop(context, _motivo),
          style: FilledButton.styleFrom(backgroundColor: ColoresDomi.rojo),
          child: const Text('Cancelar servicio'),
        ),
      ],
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

