/// Tipos de carga que el cliente elige al pedir un envío. El servidor manda la
/// lista en GET /api/config/cliente (`tiposCarga`); esta es el respaldo.
class TipoCarga {
  final String clave;
  final String etiqueta;
  const TipoCarga(this.clave, this.etiqueta);
}

const tiposCargaRespaldo = [
  TipoCarga('muebles_trasteo', 'Muebles / trasteo'),
  TipoCarga('electrodomesticos', 'Electrodomésticos'),
  TipoCarga('construccion', 'Materiales de construcción'),
  TipoCarga('cajas_paquetes', 'Cajas y paquetes'),
  TipoCarga('mercancia', 'Mercancía de negocio'),
  TipoCarga('otro', 'Otro'),
];

/// Lee `[{clave, etiqueta}]`; si viene vacío o inválido, usa el respaldo.
List<TipoCarga> tiposCargaDe(dynamic json) {
  if (json is! List) return tiposCargaRespaldo;
  final lista = [
    for (final e in json)
      if (e is Map && e['clave'] != null && e['etiqueta'] != null) TipoCarga('${e['clave']}', '${e['etiqueta']}'),
  ];
  return lista.isEmpty ? tiposCargaRespaldo : lista;
}

/// Etiqueta a mostrar de un viaje (`tipoCargaLabel` del servidor, o la del
/// respaldo por clave); null si el viaje no tiene tipo (viajes viejos).
String? etiquetaTipoCarga(Map? viaje) {
  if (viaje == null) return null;
  final label = viaje['tipoCargaLabel']?.toString().trim();
  if (label != null && label.isNotEmpty) return label;
  final clave = viaje['tipoCarga']?.toString();
  for (final t in tiposCargaRespaldo) {
    if (t.clave == clave) return t.etiqueta;
  }
  return null;
}
