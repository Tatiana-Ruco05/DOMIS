/// Recorta una dirección de Nominatim a lo útil para el conductor:
/// "Calle 13, Comuna 6, Perímetro Urbano Popayán, Popayán, Centro, Cauca,
/// RAP Pacífico, 190003, Colombia" → "Calle 13, Centro".
String direccionCorta(String dir) {
  final partes = dir.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  // Ciudades que aparecen como "Perímetro Urbano X": el trozo "X" suelto sobra.
  final ciudades = {
    for (final p in partes)
      if (p.startsWith('Perímetro Urbano ')) p.substring('Perímetro Urbano '.length).toLowerCase(),
  };
  final utiles = partes.where((p) {
    if (p == 'Colombia' || RegExp(r'^\d+$').hasMatch(p)) return false;
    if (p.startsWith('RAP ') || p.startsWith('Perímetro Urbano') || p.startsWith('Comuna ') || p.startsWith('Región ')) return false;
    final minus = p.toLowerCase();
    return !_departamentos.contains(minus) && !ciudades.contains(minus);
  }).toList();
  return utiles.isEmpty ? dir : utiles.take(2).join(', ');
}

const _departamentos = {'cauca', 'valle del cauca', 'nariño', 'huila', 'tolima', 'cundinamarca', 'antioquia'};

/// Calle (primera parte de [direccionCorta]) y barrio (lo que sigue a la
/// primera coma, o '' si no hay). Para mostrar la calle en negrita y el
/// barrio debajo en gris.
({String calle, String barrio}) calleYBarrio(String dir) {
  final c = direccionCorta(dir.trim());
  final i = c.indexOf(',');
  if (i < 0) return (calle: c, barrio: '');
  return (calle: c.substring(0, i).trim(), barrio: c.substring(i + 1).trim());
}
