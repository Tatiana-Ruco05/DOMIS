import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../contracts/ayuda.dart' show pisosAyuda;
import '../../core/direccion_corta.dart';
import '../../core/formato_dinero.dart';
import '../../widgets/mapa_viaje.dart';
import '../../widgets/media_image.dart';
import '../shared/ui_compartida.dart';

/// "Viaje aceptado" del conductor: chip "Ve a recoger", mapa de la recogida,
/// ruta corta (calle + barrio), precio con el desglose de la ayuda y la fila
/// del cliente con chat. Sin botón de llamar: el teléfono se ve en el chat.
class ViajeAceptadoScreen extends StatelessWidget {
  final String nombreCliente;
  final double ratingCliente;
  final String? avatarUrl;
  final String origen;
  final String destino;
  /// Total acordado ya formateado (viaje + ayuda).
  final String precioAcordado;
  /// Parte de la ayuda dentro del total; 0 = sin desglose.
  final num montoAyuda;
  /// Piso de recogida (1–4) cuando el cliente pidió ayuda.
  final int? pisoAyuda;
  /// Total en número para calcular "Viaje" = total − ayuda.
  final num? precioTotal;
  final bool isStarting;
  final bool isCancelling;
  final VoidCallback? onMensaje;
  final VoidCallback? onIniciarViaje;
  final VoidCallback? onCancelarViaje;
  final LatLng? origenPos;
  final LatLng? destinoPos;
  final LatLng? vehiculoPos;
  final String? tipoVehiculo;
  final List<LatLng>? ruta;
  final String textoAccion;

  const ViajeAceptadoScreen({
    super.key,
    this.nombreCliente = 'Cliente',
    this.ratingCliente = 5.0,
    this.avatarUrl,
    this.origen = 'Origen',
    this.destino = 'Destino',
    this.precioAcordado = '—',
    this.montoAyuda = 0,
    this.pisoAyuda,
    this.precioTotal,
    this.isStarting = false,
    this.isCancelling = false,
    this.onMensaje,
    this.onIniciarViaje,
    this.onCancelarViaje,
    this.origenPos,
    this.destinoPos,
    this.vehiculoPos,
    this.tipoVehiculo,
    this.ruta,
    this.textoAccion = 'Voy en camino a recoger',
  });

  bool get _busy => isStarting || isCancelling;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: ColoresApp.textoOscuro),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Pedido aceptado',
            style: TextStyle(color: ColoresApp.textoOscuro, fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: ChipEstado.azul('Ve a recoger', icono: Icons.navigation_rounded),
            ),
            const SizedBox(height: 10),
            const EncabezadoEstado(
              titulo: '¡Oferta aceptada!',
              detalle: 'Ve al punto de recogida. Avísale al cliente cuando salgas.',
              icono: Icons.local_shipping_rounded,
            ),
            const SizedBox(height: 14),
            _mapa(),
            const SizedBox(height: 14),
            TarjetaBlanca(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _parada(ColoresApp.verde, 'Recoge', origen),
                const SizedBox(height: 12),
                _parada(ColoresApp.rojo, 'Entrega', destino),
              ]),
            ),
            const SizedBox(height: 12),
            TarjetaBlanca(child: _precio()),
            const SizedBox(height: 12),
            TarjetaBlanca(child: _cliente()),
          ],
        ),
      ),
      bottomNavigationBar: BarraInferiorFija(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          BotonPrincipal(
            key: const Key('btn_voy_en_camino'),
            texto: textoAccion,
            icono: Icons.navigation_rounded,
            cargando: isStarting,
            onPressed: (_busy || onIniciarViaje == null) ? null : onIniciarViaje,
          ),
          const SizedBox(height: 10),
          BotonSecundario(
            key: const Key('btn_cancelar_viaje_aceptado'),
            texto: 'Cancelar pedido',
            color: ColoresApp.rojo,
            cargando: isCancelling,
            onPressed: (_busy || onCancelarViaje == null) ? null : onCancelarViaje,
          ),
        ]),
      ),
    );
  }

  Widget _mapa() => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 200,
          child: MapaViaje(
            key: const Key('mapa_recogida'),
            origen: origenPos,
            vehiculo: vehiculoPos,
            dibujarVehiculo: true,
            tipoVehiculo: tipoVehiculo,
            etiquetaVehiculo: 'Tú',
            ruta: ruta,
          ),
        ),
      );

  Widget _parada(Color color, String titulo, String dir) {
    final cb = calleYBarrio(dir);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
            Text(cb.calle,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            if (cb.barrio.isNotEmpty)
              Text(cb.barrio,
                  style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
          ]),
        ),
      ],
    );
  }

  Widget _fila(String label, String valor, {Color? color}) => Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: ColoresApp.textoSecundario))),
          Text(valor,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: color ?? ColoresApp.textoOscuro,
                  fontFeatures: cifrasTabulares)),
        ],
      );

  Widget _precio() {
    final conAyuda = montoAyuda > 0 && precioTotal != null;
    final piso = pisoAyuda == null ? null : pisosAyuda[pisoAyuda];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (conAyuda) ...[
        _fila('Pedido', formatearPesos(precioTotal! - montoAyuda)),
        const SizedBox(height: 8),
        _fila(piso == null ? 'Ayuda para cargar' : 'Ayuda para cargar · $piso', formatearPesos(montoAyuda),
            color: ColoresApp.verdeOscuro),
        const Divider(height: 20, color: ColoresApp.divisor),
      ],
      Row(children: [
        const Expanded(
            child: Text('Total acordado',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro))),
        Text(precioAcordado,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: ColoresApp.textoOscuro, fontFeatures: cifrasTabulares)),
      ]),
    ]);
  }

  Widget _cliente() => Row(children: [
        MediaAvatar(
          path: avatarUrl,
          name: nombreCliente,
          radius: 24,
          backgroundColor: ColoresApp.azulTenue,
          foregroundColor: ColoresApp.azul,
          fontSize: 16,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nombreCliente,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
            const SizedBox(height: 2),
            Text('Cliente · ${ratingCliente.toStringAsFixed(1)} ★',
                style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario)),
          ]),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: onMensaje,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: ColoresApp.azulTenue, shape: BoxShape.circle),
            child: const Icon(Icons.chat_bubble_outline_rounded, size: 20, color: ColoresApp.azul),
          ),
        ),
      ]);
}
