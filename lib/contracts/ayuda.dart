/// Ayuda para cargar/descargar y precio sugerido por km (contrato del
/// servidor): el cliente pide ayuda con los pisos de recogida y entrega, cada
/// conductor cotiza la ayuda en su oferta (`montoAyuda`) y esa parte no paga
/// comisión. El 10 % se cobra sobre (precioFinal − montoAyuda).
library;

import '../core/formato_dinero.dart';
import '../widgets/vehiculo_mapa.dart' show tipoVehiculoMapaDe;

/// Comisión de la plataforma sobre el viaje (sin la ayuda).
const double porcentajeComisionViaje = 10;

/// Pisos que acepta el servidor: 1 = casa o 1.er piso … 4 = 4.º o más.
const Map<int, String> pisosAyuda = {
  1: 'Casa o 1.er piso',
  2: '2.º piso',
  3: '3.er piso',
  4: '4.º piso o más',
};

String _pisoCorto(int? p) => switch (p) {
      1 => 'casa o 1.er piso',
      2 => '2.º piso',
      3 => '3.er piso',
      4 => '4.º piso o más',
      _ => '—',
    };

int? _int(dynamic v) => montoDe(v)?.toInt();

bool requiereAyudaDe(Map<String, dynamic>? v) => v?['requiereAyuda'] == true;

/// `montoAyuda` del viaje u oferta; 0 si no viene (respuestas viejas).
num montoAyudaDe(Map<String, dynamic>? v) => montoDe(v?['montoAyuda']) ?? 0;

/// "Con ayuda · recoge 3.er piso · entrega 2.º piso"; null si no pidió ayuda.
String? textoChipAyuda(Map<String, dynamic>? v) {
  if (!requiereAyudaDe(v)) return null;
  return 'Con ayuda · recoge ${_pisoCorto(_int(v!['pisoOrigen']))} · entrega ${_pisoCorto(_int(v['pisoDestino']))}';
}

/// Total de una oferta: `montoTotal` del servidor o monto + montoAyuda.
num totalOferta(Map<String, dynamic> o) =>
    montoDe(o['montoTotal']) ?? (montoDe(o['monto']) ?? 0) + montoAyudaDe(o);

/// Comisión del viaje: la del servidor si la trae; si no, 10 % de
/// (precioFinal − montoAyuda). Redondeada a pesos.
num comisionViaje(num precioFinal, {num montoAyuda = 0, num? comisionServidor}) =>
    comisionServidor ?? ((precioFinal - montoAyuda) * porcentajeComisionViaje / 100).round();

/// Clave de `tarifaKm`/`arranque` para un tipo de vehículo; `default` si no hay.
String claveTarifaVehiculo(String? tipo) =>
    (tipo == null || tipo.trim().isEmpty) ? 'default' : tipoVehiculoMapaDe(tipo).name;

/// arranque + km × tarifa, redondeado a $1.000. null si la tarifa y el
/// arranque son 0 (gerencia no los configuró) o no hay distancia.
int? precioSugerido({required num arranque, required num tarifaKm, required double? km}) {
  if (km == null || (arranque <= 0 && tarifaKm <= 0)) return null;
  final total = arranque + km * tarifaKm;
  if (total <= 0) return null;
  return ((total / 1000).round() * 1000).toInt();
}

/// Lee `{piaggio, furgon, camioneta, default}` del servidor como números.
Map<String, num> mapaTarifas(dynamic raw) => {
      if (raw is Map)
        for (final e in raw.entries)
          if (montoDe(e.value) != null) e.key.toString(): montoDe(e.value)!,
    };

/// Valor del mapa para la clave, o el `default`, o 0.
num tarifaPara(Map<String, num> m, String clave) => m[clave] ?? m['default'] ?? 0;

/// Regreso en vacío (viaje intermunicipal a un destino sin cobertura): `pct` %
/// de km en línea recta × tarifa, redondeado a $1.000, igual que el servidor.
/// Con el destino cubierto o sin tarifa, 0.
int recargoRegresoVacio({required double km, required num tarifaKm, required num pct}) {
  if (km <= 0 || tarifaKm <= 0 || pct <= 0) return 0;
  final kmRedondeado = (km * 10).round() / 10;
  return ((kmRedondeado * tarifaKm * pct / 100 / 1000).round() * 1000).toInt();
}
