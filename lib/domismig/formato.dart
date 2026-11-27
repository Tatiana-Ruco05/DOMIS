import '../core/formato_dinero.dart';

/// Pesos colombianos sin decimales: 7000 → "$7.000". null → [siNulo].
String pesos(int? v, {String siNulo = 'Sin registrar'}) => v == null ? siNulo : formatearPesos(v);

/// 9:05 a. m.
String hora(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'a. m.' : 'p. m.'}';
}

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

/// 27 nov 2026
String fecha(DateTime d) => '${d.day} ${_meses[d.month - 1]} ${d.year}';

bool _mismoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "Hoy · viernes 27 nov", "Ayer · jueves 26 nov" o "martes 24 nov".
String grupoDia(DateTime d) {
  final hoy = DateTime.now();
  final base = '${_dias[d.weekday - 1]} ${d.day} ${_meses[d.month - 1]}';
  if (_mismoDia(d, hoy)) return 'Hoy · $base';
  if (_mismoDia(d, hoy.subtract(const Duration(days: 1)))) return 'Ayer · $base';
  return base;
}

/// "Hoy" / "Ayer" / fecha corta (para notificaciones).
String grupoCorto(DateTime d) {
  final hoy = DateTime.now();
  if (_mismoDia(d, hoy)) return 'Hoy';
  if (_mismoDia(d, hoy.subtract(const Duration(days: 1)))) return 'Ayer';
  return fecha(d);
}

/// "Ahora", "Hace 3 min" o la hora.
String haceCuanto(DateTime d) {
  final dif = DateTime.now().difference(d);
  if (dif.inSeconds < 50) return 'Ahora';
  if (dif.inMinutes < 60) return 'Hace ${dif.inMinutes < 1 ? 1 : dif.inMinutes} min';
  return hora(d);
}

/// "Hoy, 7:42 a. m." o "26 nov, 7:42 a. m.".
String momento(DateTime d) {
  final hoy = DateTime.now();
  final dia = _mismoDia(d, hoy) ? 'Hoy' : '${d.day} ${_meses[d.month - 1]}';
  return '$dia, ${hora(d)}';
}

/// Separador de miles mientras se escribe: 120000 → "120.000".
String miles(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

int? soloDigitos(String s) => int.tryParse(s.replaceAll(RegExp(r'\D'), ''));
