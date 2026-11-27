import 'dart:async';

/// Cuenta atrás tras terminar un viaje: al llegar a 0 reanuda la búsqueda.
/// Un solo Timer: dos eventos seguidos (socket + sondeo) producen una sola
/// reactivación.
class ReactivacionConductor {
  ReactivacionConductor({required this.alReactivar, required this.alCambiar});

  final void Function() alReactivar;
  final void Function(int? restante) alCambiar;
  Timer? _timer;
  int? restante;

  bool get activa => _timer != null;

  void iniciar(int segundos) {
    if (_timer != null) return;
    if (segundos <= 0) return alReactivar();
    restante = segundos;
    alCambiar(restante);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      restante = restante! - 1;
      if (restante! <= 0) return ahora();
      alCambiar(restante);
    });
  }

  /// "Reactivar ahora" o fin de la cuenta atrás.
  void ahora() {
    if (_timer == null) return;
    cancelar();
    alReactivar();
  }

  /// Al desconectarse o al salir de la pantalla.
  void cancelar() {
    _timer?.cancel();
    _timer = null;
    if (restante != null) {
      restante = null;
      alCambiar(null);
    }
  }
}
