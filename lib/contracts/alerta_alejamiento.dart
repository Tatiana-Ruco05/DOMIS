/// Alerta "se fue sin iniciar el viaje": el conductor estuvo cerca del origen
/// y ahora se aleja sin haber marcado "Iniciar viaje".
const double kRadioCercaOrigenKm = 1.0;
const double kRadioAlejadoOrigenKm = 1.5;

/// Recuerda que estuvo cerca: queda en true una vez que bajó de [kRadioCercaOrigenKm].
bool estuvoCercaDelOrigen(bool anterior, double? distKm) =>
    anterior || (distKm != null && distKm < kRadioCercaOrigenKm);

/// True si estuvo cerca del origen y ahora está a más de [kRadioAlejadoOrigenKm].
/// Nunca alerta si jamás estuvo cerca o si no hay GPS.
bool seAlejoSinIniciar({required bool estuvoCerca, required double? distKm}) =>
    estuvoCerca && distKm != null && distKm > kRadioAlejadoOrigenKm;
