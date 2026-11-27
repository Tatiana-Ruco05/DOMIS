import 'package:flutter/material.dart';
import '../../widgets/media_image.dart';
import '../shared/ui_compartida.dart';

class EntregaConfirmadaScreen extends StatelessWidget {
  final String nombreCliente;
  final double ratingCliente;
  final String? avatarUrl;

  /// Precio total acordado (viaje + ayuda), ya formateado.
  final String precioAcordado;

  /// Solo el viaje (sin la ayuda), formateado. Si es null se muestra
  /// [precioAcordado].
  final String? viaje;

  /// Ayuda para cargar, formateada. Null o vacío = sin ayuda (no se muestra).
  final String? ayuda;
  final String comision;
  final String porcentajeComision;
  final String gananciaTotal;

  /// Ruta corta ("Calle · Barrio"). Vacías = no se muestra la tarjeta.
  final String origen;
  final String destino;
  final String? viajeId;
  final VoidCallback? onVerResumen;
  final VoidCallback? onVolverInicio;

  /// Abre la calificación del cliente (antes sólo se llegaba a ella con
  /// "Volver al inicio", que no lo decía).
  final VoidCallback? onCalificarCliente;

  const EntregaConfirmadaScreen({
    super.key,
    this.nombreCliente = 'Cliente',
    this.ratingCliente = 5.0,
    this.avatarUrl,
    this.precioAcordado = '—',
    this.viaje,
    this.ayuda,
    this.comision = '—',
    this.porcentajeComision = '10%',
    this.gananciaTotal = '—',
    this.origen = '',
    this.destino = '',
    this.viajeId,
    this.onVerResumen,
    this.onVolverInicio,
    this.onCalificarCliente,
  });

  bool get _conAyuda => ayuda != null && ayuda!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      body: Column(
        children: [
          _buildBanner(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Column(
                children: [
                  _buildGananciaCard(),
                  if (origen.isNotEmpty || destino.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildRutaCard(),
                  ],
                  const SizedBox(height: 14),
                  _buildClienteCard(),
                ],
              ),
            ),
          ),
          _buildBottomButtons(context),
        ],
      ),
    );
  }

  Widget _buildBanner() {
    final sub = viajeId != null && viajeId!.isNotEmpty
        ? 'Pedido #$viajeId · $nombreCliente confirmó'
        : '$nombreCliente confirmó la recepción del pedido';
    return Container(
      width: double.infinity,
      color: ColoresApp.verde,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 28),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.25)),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 34),
          ),
          const SizedBox(height: 14),
          const Text('¡Entrega confirmada!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(sub,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, height: 1.4)),
        ],
      ),
    );
  }

  Widget _buildGananciaCard() {
    return TarjetaBlanca(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tu ganancia',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ColoresApp.textoSecundario, letterSpacing: 0.4)),
          const SizedBox(height: 6),
          _fila('Pedido', viaje ?? precioAcordado),
          if (_conAyuda)
            _fila('Ayuda para cargar', ayuda!, nota: 'Sin comisión', notaColor: ColoresApp.verde),
          _fila('Comisión $porcentajeComision${_conAyuda ? ' (solo del pedido)' : ''}', comision,
              valorColor: ColoresApp.rojo),
          const Divider(color: ColoresApp.divisor, height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Text('Te queda',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(gananciaTotal,
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.w800, color: ColoresApp.verde, fontFeatures: cifrasTabulares)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fila(String label, String valor, {String? nota, Color? notaColor, Color valorColor = ColoresApp.textoOscuro}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 14, color: ColoresApp.textoSecundario)),
                if (nota != null)
                  Text(nota, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: notaColor ?? ColoresApp.textoSecundario)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(valor,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: valorColor, fontFeatures: cifrasTabulares)),
        ],
      ),
    );
  }

  Widget _buildRutaCard() {
    return TarjetaBlanca(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        children: [
          if (origen.isNotEmpty) _puntoRuta(ColoresApp.verde, 'Recogiste en', origen),
          if (origen.isNotEmpty && destino.isNotEmpty) const Divider(color: ColoresApp.divisor, height: 12),
          if (destino.isNotEmpty) _puntoRuta(ColoresApp.rojo, 'Entregaste en', destino),
        ],
      ),
    );
  }

  Widget _puntoRuta(Color color, String label, String dir) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: ColoresApp.textoSecundario)),
              Text(dir,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClienteCard() {
    return TarjetaBlanca(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          MediaAvatar(
            path: avatarUrl,
            name: nombreCliente,
            radius: 22,
            backgroundColor: ColoresApp.verdeFondo,
            foregroundColor: ColoresApp.verdeOscuro,
            fontSize: 14,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombreCliente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Text('Cliente · ', style: TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
                    Text(ratingCliente.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
                    const Icon(Icons.star_rounded, color: ColoresApp.ambar, size: 14),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons(BuildContext context) {
    return Container(
      // Por encima de la barra de navegación del teléfono.
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ColoresApp.divisor)),
      ),
      child: Column(
        children: [
          if (onCalificarCliente != null) ...[
            BotonPrincipal(
              texto: 'Calificar al cliente',
              icono: Icons.star_rounded,
              color: ColoresApp.verde,
              onPressed: onCalificarCliente,
            ),
            const SizedBox(height: 10),
          ],
          if (onVerResumen != null) ...[
            BotonSecundario(texto: 'Ver resumen del pedido', color: ColoresApp.verdeOscuro, onPressed: onVerResumen),
            const SizedBox(height: 4),
          ],
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: onVolverInicio ?? () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Volver al inicio',
                  style: TextStyle(color: ColoresApp.azul, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
