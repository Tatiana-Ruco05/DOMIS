import 'dart:async';
import '../shared/accesos_perfil.dart' show avisarFotoRequerida, esFotoRequerida, esSinContactoEmergencia, guardarContactoEmergencia;
import '../user/auth_estilos.dart' show decoracionCampoAuth, AvisoErrorAuth;
import '../../contracts/validacion_usuario.dart' show validarTelefono;
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_client.dart';
import '../../services/api/coverage_service.dart';
import '../../services/api/favorite_service.dart';
import '../../services/api/http_client.dart';
import '../../services/map_config.dart';
import '../../services/location_permission.dart';
import '../../services/logger_service.dart';
import '../shared/action_key.dart';
import '../shared/cuenta_no_activa_dialog.dart';
import '../shared/ui_compartida.dart' show ColoresApp, OpcionRadio, CajaAviso;
import '../../contracts/ayuda.dart';
import '../../core/formato_dinero.dart' show formatearPesos;
import '../../services/config_cliente_service.dart';
import '../../widgets/vehiculo_mapa.dart';
import 'buscar_direccion_screen.dart';
import 'elegir_punto_mapa_screen.dart';
import 'rastreo_screen.dart';
import 'viaje_detalle_screen.dart';
import '../../core/formato_hora.dart';
import '../../core/modo_domicilios.dart';

const Color _kPrimary = Color(0xFF2563EB);
const Color _kOrigen = Color(0xFF16A34A);
const Color _kDestino = Color(0xFFDC2626);
const Color _kBorde = Color(0xFFE8E8E8);

class NuevoEnvioScreen extends StatefulWidget {
  /// Cliente HTTP para geocodificación (Nominatim). Inyectable en pruebas.
  final http.Client? geoClient;

  /// En pruebas se omite el mapa (descarga tiles de la red).
  final bool mostrarMapa;

  /// Abre pidiendo fecha y hora ("Programar para más tarde" desde la búsqueda
  /// sin ofertas); el borrador del envío ya viene precargado.
  final bool programar;

  const NuevoEnvioScreen({super.key, this.geoClient, this.mostrarMapa = true, this.programar = false});

  @override
  State<NuevoEnvioScreen> createState() => _NuevoEnvioScreenState();
}

class _NuevoEnvioScreenState extends State<NuevoEnvioScreen> {
  static const String _prefOrigen = 'nuevo_envio_origen';
  static const String _prefDestino = 'nuevo_envio_destino';
  static const String _prefOrigenLL = 'nuevo_envio_origen_ll';
  static const String _prefDestinoLL = 'nuevo_envio_destino_ll';
  static const String _prefDescripcion = 'nuevo_envio_descripcion';
  static const String _prefPrecio = 'nuevo_envio_precio';

  final _origenCtrl = TextEditingController();
  final _destinoCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();
  final _precioCtrl = TextEditingController();
  final _receptorNombreCtrl = TextEditingController();
  final _receptorTelefonoCtrl = TextEditingController();
  String? _errorReceptor;
  /// Vehículo pedido para el envío; informativo, no filtra a los conductores.
  // En modo domicilios el vehículo es siempre moto (el selector se oculta).
  String? _tipoVehiculoRequerido = kModoDomicilios ? 'Moto' : null;
  String? _tipoCarga;

  /// Ayuda para cargar/descargar: si se pide, los dos pisos son obligatorios.
  bool _requiereAyuda = false;
  int? _pisoOrigen;
  int? _pisoDestino;

  final _mapCtrl = MapController();

  LatLng? _origenLatLng;
  LatLng? _destinoLatLng;
  LatLng _center = const LatLng(2.4448, -76.6147); // Popayán
  bool _mapaListo = false;
  bool _loading = false;
  Timer? _draftTimer;
  final ActionKey _requestKey = ActionKey();

  // Estado de "usar mi ubicación".
  bool _loadingLocation = false;
  bool _locParaOrigen = true;
  LocationIssue? _locIssue;
  String? _locError;

  // Búsqueda / geocodificación en curso por punto.
  bool _resolviendoOrigen = false;
  bool _resolviendoDestino = false;

  // Cada selección de un punto incrementa su versión: un resultado tardío
  // (GPS o dirección) de una selección anterior ya no se aplica.
  int _versionOrigen = 0;
  int _versionDestino = 0;

  bool _precioTocado = false;

  /// null = enviar ahora. Con fecha, se reserva (POST /api/trips/reserve);
  /// el backend exige al menos `RESERVATION_MIN_LEAD_TIME_MINUTES` de
  /// anticipación (400 si no se cumple, con el mensaje del servidor).
  DateTime? _fechaHoraProgramada;

  // Nominatim (política de uso): User-Agent que identifica la app, máx. 1
  // petición/s y sin respuestas obsoletas.
  static const Map<String, String> _nominatimHeaders = {
    'User-Agent': 'CentralGV/1.0 (co.centrallogisticagv.app)',
    'Accept-Language': 'es',
  };
  // Sesgo (no restricción) hacia Popayán: sin bounded=1 sigue hallando otras ciudades.
  static const String _sesgoPopayan = '&countrycodes=co&viewbox=-77.1,2.95,-76.1,1.95';

  /// Nominatim no ordena por cercanía aunque tenga el viewbox: primero lo más
  /// cerca de Popayán (o del origen ya elegido).
  List<Map<String, dynamic>> _porCercania(List<dynamic> data) {
    final ref = _origenLatLng ?? const LatLng(2.4448, -76.6147);
    double d(Map<String, dynamic> m) {
      final lat = double.tryParse('${m['lat']}') ?? 0;
      final lon = double.tryParse('${m['lon']}') ?? 0;
      return (lat - ref.latitude) * (lat - ref.latitude) + (lon - ref.longitude) * (lon - ref.longitude);
    }
    return data.cast<Map<String, dynamic>>().toList()..sort((a, b) => d(a).compareTo(d(b)));
  }
  static const Duration _nominatimGap = Duration(milliseconds: 1000);
  late final http.Client _geoClient = widget.geoClient ?? http.Client();
  DateTime _lastGeoRequest = DateTime.fromMillisecondsSinceEpoch(0);

  // Opciones del mapa y capa de tiles creadas una sola vez.
  late final MapOptions _mapOptions = MapOptions(
    initialCenter: _center,
    initialZoom: 13,
    onTap: _onMapTapped,
    onMapReady: () {
      _mapaListo = true;
      // El borrador pudo cargarse antes de que el mapa estuviera listo.
      final p = _destinoLatLng ?? _origenLatLng;
      if (p != null) _encuadrar(p);
    },
  );
  late final TileLayer _tileLayer = TileLayer(urlTemplate: MapConfig.tileUrl, userAgentPackageName: 'co.centrallogisticagv.app');

  @override
  void initState() {
    super.initState();
    _init();
    unawaited(_cargarContacto());
    if (widget.programar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _elegirFechaHora();
      });
    }
  }

  /// Zonas de cobertura; null si no se pudieron cargar (no se avisa nada y
  /// el backend sigue validando al solicitar).
  List<Map<String, dynamic>>? _zonas;

  /// El backend valida la cobertura del origen y del destino
  /// (`errorDeCobertura` en trip_controller: request y reserve, 422).
  bool get _origenFueraDeCobertura => _fueraDeCobertura(_origenLatLng);
  bool get _destinoFueraDeCobertura => _fueraDeCobertura(_destinoLatLng);

  bool _fueraDeCobertura(LatLng? p) {
    final zonas = _zonas;
    if (p == null || zonas == null) return false;
    return !isInsideCoverage(zonas, p.latitude, p.longitude);
  }

  Future<void> _cargarCobertura() async {
    try {
      final zonas = await CoverageService.getCoverage();
      if (mounted) setState(() => _zonas = zonas);
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio: no se pudo cargar la cobertura', e);
    }
  }

  // Contacto de emergencia: la tarjeta sale solo si el perfil no lo tiene.
  final _contactoKey = GlobalKey();
  final _emNombreCtrl = TextEditingController();
  final _emTelefonoCtrl = TextEditingController();
  bool _sinContacto = false;
  bool _guardandoContacto = false;
  String? _errorContacto;

  Future<void> _cargarContacto() async {
    try {
      final p = await ApiClient.instance.getProfile();
      // Solo si el perfil trae el campo (vacío); si no vino, el servidor decide al publicar.
      final sin = p.containsKey('contactoEmergenciaTelefono') &&
          ((p['contactoEmergenciaNombre'] as String?)?.trim().isEmpty ?? true) &&
          ((p['contactoEmergenciaTelefono'] as String?)?.trim().isEmpty ?? true);
      if (mounted && sin) setState(() => _sinContacto = true);
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio: no se pudo leer el contacto de emergencia', e);
    }
  }

  /// Guarda el contacto de la tarjeta; true si quedó listo para publicar.
  Future<bool> _guardarContacto() async {
    final nombre = _emNombreCtrl.text.trim();
    final telefono = _emTelefonoCtrl.text.trim();
    final err = nombre.isEmpty ? 'El nombre del contacto es obligatorio' : validarTelefono(telefono);
    if (err != null) {
      setState(() => _errorContacto = err);
      return false;
    }
    setState(() {
      _guardandoContacto = true;
      _errorContacto = null;
    });
    try {
      await guardarContactoEmergencia(nombre, telefono);
      if (mounted) setState(() => _sinContacto = false);
      return true;
    } catch (e) {
      if (mounted) {
        setState(() => _errorContacto = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', ''));
      }
      return false;
    } finally {
      if (mounted) setState(() => _guardandoContacto = false);
    }
  }

  Future<void> _init() async {
    unawaited(_cargarCobertura());
    unawaited(ConfigClienteService.instance.cargar().then((_) { if (mounted) setState(() {}); }));
    await _loadDraft();
    if (!mounted) return;
    _origenCtrl.addListener(_saveDraft);
    _destinoCtrl.addListener(_saveDraft);
    _descripcionCtrl.addListener(_saveDraft);
    _precioCtrl.addListener(_saveDraft);
    // Sin origen guardado: proponer la ubicación actual como punto de recogida.
    if (_origenLatLng == null) _getCurrentLocation(isOrigen: true);
  }

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final origen = _parseLL(prefs.getString(_prefOrigenLL));
      final destino = _parseLL(prefs.getString(_prefDestinoLL));
      final origenTxt = prefs.getString(_prefOrigen) ?? '';
      final destinoTxt = prefs.getString(_prefDestino) ?? '';
      if (!mounted) return;
      setState(() {
        // Un punto sin coordenadas no sirve para solicitar: se descarta.
        if (origen != null && origenTxt.trim().isNotEmpty) {
          _origenLatLng = origen;
          _origenCtrl.text = origenTxt;
        }
        if (destino != null && destinoTxt.trim().isNotEmpty) {
          _destinoLatLng = destino;
          _destinoCtrl.text = destinoTxt;
        }
        _descripcionCtrl.text = prefs.getString(_prefDescripcion) ?? '';
        _precioCtrl.text = formatearMiles(prefs.getString(_prefPrecio) ?? '');
      });
      final p = _destinoLatLng ?? _origenLatLng;
      if (p != null) _encuadrar(p);
      _actualizarRuta();
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._loadDraft error', e);
    }
  }

  static LatLng? _parseLL(String? raw) {
    if (raw == null) return null;
    final parts = raw.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0]);
    final lng = double.tryParse(parts[1]);
    if (lat == null || lng == null) return null;
    return LatLng(lat, lng);
  }

  static String _llToPref(LatLng? p) => p == null ? '' : '${p.latitude},${p.longitude}';

  void _saveDraft() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 500), () {
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString(_prefOrigen, _origenCtrl.text);
        prefs.setString(_prefDestino, _destinoCtrl.text);
        prefs.setString(_prefOrigenLL, _llToPref(_origenLatLng));
        prefs.setString(_prefDestinoLL, _llToPref(_destinoLatLng));
        prefs.setString(_prefDescripcion, _descripcionCtrl.text);
        prefs.setString(_prefPrecio, _precioCtrl.text);
      });
    });
  }

  @override
  void dispose() {
    _origenCtrl.removeListener(_saveDraft);
    _destinoCtrl.removeListener(_saveDraft);
    _descripcionCtrl.removeListener(_saveDraft);
    _precioCtrl.removeListener(_saveDraft);
    _draftTimer?.cancel();
    _origenCtrl.dispose();
    _destinoCtrl.dispose();
    _descripcionCtrl.dispose();
    _precioCtrl.dispose();
    _receptorNombreCtrl.dispose();
    _receptorTelefonoCtrl.dispose();
    _emNombreCtrl.dispose();
    _emTelefonoCtrl.dispose();
    _mapCtrl.dispose();
    if (widget.geoClient == null) _geoClient.close();
    super.dispose();
  }

  // ── Puntos ────────────────────────────────────────────────────────────────

  static String _coords(LatLng p) =>
      '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';

  static bool _fueraDeColombia(Position p) =>
      p.latitude < -4.3 || p.latitude > 13.5 || p.longitude < -79.1 || p.longitude > -66.8;

  /// Fija un punto de inmediato (con [texto] provisional) y devuelve su versión.
  int _setPunto(bool isOrigen, LatLng p, String texto, {bool mover = true}) {
    setState(() {
      if (isOrigen) {
        _origenLatLng = p;
        _origenCtrl.text = texto;
        _versionOrigen++;
        // Elegir el origen a mano resuelve el aviso de ubicación.
        if (_locParaOrigen) {
          _locError = null;
          _locIssue = null;
        }
      } else {
        _destinoLatLng = p;
        _destinoCtrl.text = texto;
        _versionDestino++;
        if (!_locParaOrigen) {
          _locError = null;
          _locIssue = null;
        }
      }
    });
    if (mover) _encuadrar(p);
    _actualizarRuta();
    return isOrigen ? _versionOrigen : _versionDestino;
  }

  // Ruta por las calles (Mapbox Directions). Sin ruta no se dibuja ninguna línea.
  List<LatLng>? _ruta;
  double? _rutaKm;
  int? _rutaMin;
  String? _rutaClave;

  Future<void> _actualizarRuta() async {
    final o = _origenLatLng;
    final d = _destinoLatLng;
    final clave = o == null || d == null ? null : '${_coords(o)};${_coords(d)}';
    if (clave == _rutaClave) return;
    _rutaClave = clave;
    if (_ruta != null) setState(() { _ruta = null; _rutaKm = null; _rutaMin = null; });
    if (clave == null || _distanciaKm(o!, d!) < 0.05) return;
    await MapConfig.ensureLoaded();
    final token = MapConfig.mapboxAccessToken;
    if (token.isEmpty || clave != _rutaClave) return;
    try {
      final uri = Uri.parse('https://api.mapbox.com/directions/v5/mapbox/driving/'
          '${o.longitude},${o.latitude};${d.longitude},${d.latitude}'
          '?geometries=geojson&overview=full&access_token=$token');
      final res = await _geoClient.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return;
      final r = (jsonDecode(res.body)['routes'] as List).first as Map<String, dynamic>;
      final puntos = [
        for (final c in r['geometry']['coordinates'] as List)
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ];
      if (!mounted || clave != _rutaClave || puntos.length < 2) return;
      setState(() {
        _ruta = puntos;
        _rutaKm = (r['distance'] as num).toDouble() / 1000;
        _rutaMin = ((r['duration'] as num) / 60).ceil();
      });
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._actualizarRuta error', e);
    }
  }

  void _encuadrar(LatLng ultimo) {
    _center = ultimo;
    if (!widget.mostrarMapa || !_mapaListo) return;
    try {
      final o = _origenLatLng;
      final d = _destinoLatLng;
      if (o != null && d != null && _distanciaKm(o, d) > 0.05) {
        _mapCtrl.fitCamera(CameraFit.bounds(
          bounds: LatLngBounds.fromPoints([o, d]),
          // Arriba deja libre la tarjeta de distancia y tiempo.
          padding: const EdgeInsets.fromLTRB(40, 76, 60, 30),
        ));
      } else {
        _mapCtrl.move(ultimo, 15);
      }
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._encuadrar error', e);
    }
  }

  /// Busca la dirección del punto sin bloquear: si falla, el punto se queda
  /// con el texto provisional (coordenadas).
  Future<void> _resolverDireccion(bool isOrigen, LatLng p, int version) async {
    setState(() => isOrigen ? _resolviendoOrigen = true : _resolviendoDestino = true);
    final dir = await _reverseGeocode(p);
    if (!mounted) return;
    final vigente = version == (isOrigen ? _versionOrigen : _versionDestino);
    setState(() {
      if (isOrigen) {
        _resolviendoOrigen = false;
        if (vigente && dir != null) _origenCtrl.text = dir;
      } else {
        _resolviendoDestino = false;
        if (vigente && dir != null) _destinoCtrl.text = dir;
      }
    });
  }

  Future<void> _getCurrentLocation({bool isOrigen = true}) async {
    if (_loadingLocation) return;
    final version = isOrigen ? _versionOrigen : _versionDestino;
    setState(() {
      _loadingLocation = true;
      _locParaOrigen = isOrigen;
      _locError = null;
      _locIssue = null;
    });
    try {
      await LocationPermissionHelper.ensure(openSettings: false);
      var pos = await LocationPermissionHelper.currentPosition();
      // La última posición conocida puede ser vieja (otra ciudad, un emulador
      // en California): se pide una lectura nueva antes de descartarla.
      if (_fueraDeColombia(pos)) {
        try {
          pos = await LocationPermissionHelper.currentPosition(allowLastKnown: false);
        } on LocationException catch (_) {}
      }
      if (!mounted) return;
      // El usuario eligió el punto a mano mientras esperaba: no sobrescribir.
      if (version != (isOrigen ? _versionOrigen : _versionDestino)) return;
      final latLng = LatLng(pos.latitude, pos.longitude);
      if (_fueraDeColombia(pos)) {
        // Si el punto ya está puesto (borrador o elegido a mano), se conserva sin avisar.
        if ((isOrigen ? _origenLatLng : _destinoLatLng) != null) return;
        setState(() {
          _locIssue = LocationIssue.unavailable;
          _locError = 'Tu ubicación parece estar fuera de Colombia.';
        });
        return;
      }
      final v = _setPunto(isOrigen, latLng, 'Mi ubicación actual (${_coords(latLng)})');
      unawaited(_resolverDireccion(isOrigen, latLng, v));
    } on LocationException catch (e) {
      if (mounted) {
        setState(() {
          _locIssue = e.issue;
          _locError = e.message;
        });
      }
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._getCurrentLocation error', e);
      if (mounted) {
        setState(() {
          _locIssue = LocationIssue.unavailable;
          _locError = LocationPermissionHelper.msgUnavailable;
        });
      }
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  /// GET a Nominatim respetando 1 petición/s y con timeout.
  Future<http.Response> _nominatimGet(Uri uri) async {
    final wait = _nominatimGap - DateTime.now().difference(_lastGeoRequest);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    _lastGeoRequest = DateTime.now();
    return _geoClient.get(uri, headers: _nominatimHeaders).timeout(const Duration(seconds: 10));
  }

  /// Dirección legible del punto, o null si no se pudo obtener.
  Future<String?> _reverseGeocode(LatLng latLng) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${latLng.latitude}&lon=${latLng.longitude}&format=json&accept-language=es',
      );
      final res = await _nominatimGet(uri);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final name = data['display_name'] as String?;
        if (name != null && name.trim().isNotEmpty) return name;
      }
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._reverseGeocode error', e);
    }
    return null;
  }

  void _elegirEnMapa(LatLng latLng, {required bool isOrigen}) {
    final v = _setPunto(isOrigen, latLng, 'Ubicación seleccionada en el mapa (${_coords(latLng)})', mover: false);
    _encuadrar(latLng);
    unawaited(_resolverDireccion(isOrigen, latLng, v));
  }

  void _onMapTapped(TapPosition tap, LatLng latLng) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Marcar este punto como...'),
        children: [
          SimpleDialogOption(
            onPressed: () { Navigator.pop(ctx); _elegirEnMapa(latLng, isOrigen: true); },
            child: const ListTile(leading: Icon(Icons.trip_origin, color: _kOrigen), title: Text('Origen (recogida)'), dense: true, contentPadding: EdgeInsets.zero),
          ),
          SimpleDialogOption(
            onPressed: () { Navigator.pop(ctx); _elegirEnMapa(latLng, isOrigen: false); },
            child: const ListTile(leading: Icon(Icons.location_on, color: _kDestino), title: Text('Destino (entrega)'), dense: true, contentPadding: EdgeInsets.zero),
          ),
        ],
      ),
    );
  }

  /// Opciones para elegir un punto (al tocar la fila de origen o destino).
  Future<void> _elegirPunto({required bool isOrigen}) async {
    final opcion = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  isOrigen ? '¿Dónde recogemos?' : '¿A dónde lo llevamos?',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black87),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.search, color: _kPrimary),
                title: const Text('Buscar dirección'),
                subtitle: const Text('Escribe calle, barrio o lugar'),
                onTap: () => Navigator.pop(ctx, 'search'),
              ),
              ListTile(
                leading: const Icon(Icons.map_outlined, color: _kPrimary),
                title: const Text('Elegir en el mapa'),
                subtitle: const Text('Mueve el mapa hasta el punto exacto'),
                onTap: () => Navigator.pop(ctx, 'map'),
              ),
              ListTile(
                leading: const Icon(Icons.my_location, color: _kPrimary),
                title: const Text('Usar mi ubicación actual'),
                onTap: () => Navigator.pop(ctx, 'auto'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || opcion == null) return;
    if (opcion == 'auto') _getCurrentLocation(isOrigen: isOrigen);
    if (opcion == 'map') _showMapPicker(isOrigen: isOrigen);
    if (opcion == 'search') _searchAddress(isOrigen: isOrigen);
  }

  static const String _recentKey = 'recent_addresses';

  Future<void> _searchAddress({bool isOrigen = true}) async {
    try {
      final recent = await _loadRecentSearches();
      if (!mounted) return;
      final ref = _origenLatLng ?? const LatLng(2.4448, -76.6147);
      final selected = await Navigator.of(context).push<Object>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => BuscarDireccionScreen(
          esOrigen: isOrigen,
          buscar: _buscarLugares,
          recientes: recent,
          distanciaDe: (m) {
            final lat = double.tryParse('${m['lat']}');
            final lon = double.tryParse('${m['lon']}');
            if (lat == null || lon == null) return null;
            final km = _distanciaKm(ref, LatLng(lat, lon));
            return km > 99 ? '+99 km' : _formatKm(km);
          },
        ),
      ));
      if (selected == null || !mounted) return;
      if (selected == BuscarDireccionScreen.miUbicacion) return await _getCurrentLocation(isOrigen: isOrigen);
      if (selected == BuscarDireccionScreen.elegirEnMapa) return await _showMapPicker(isOrigen: isOrigen);
      if (selected is! Map<String, dynamic>) return;
      _saveRecentSearch(selected);
      final lat = double.tryParse(selected['lat']?.toString() ?? '');
      final lon = double.tryParse(selected['lon']?.toString() ?? '');
      if (lat != null && lon != null) {
        _setPunto(isOrigen, LatLng(lat, lon), selected['display_name'] as String? ?? '');
      }
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._searchAddress error', e);
      if (mounted) _snack('No se pudo buscar la dirección. Revisa tu conexión o elige en el mapa.');
    }
  }

  Future<List<Map<String, dynamic>>> _loadRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_recentKey);
      if (raw == null) return [];
      return raw.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveRecentSearch(Map<String, dynamic> address) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_recentKey) ?? [];
    final id = address['place_id'] ?? address['display_name'];
    raw.removeWhere((e) {
      try { return (jsonDecode(e) as Map<String, dynamic>)['place_id'] == id; } catch (_) { return false; }
    });
    raw.insert(0, jsonEncode(address));
    if (raw.length > 10) raw.removeLast();
    await prefs.setStringList(_recentKey, raw);
  }

  Future<List<Map<String, dynamic>>> _buscarLugares(String q) async {
    final uri = Uri.parse(
      'https://nominatim.openstreetmap.org/search?q=${Uri.encodeQueryComponent(q)}&format=json&limit=5&accept-language=es$_sesgoPopayan',
    );
    final res = await _nominatimGet(uri);
    if (res.statusCode != 200) return const [];
    return _porCercania(jsonDecode(res.body) as List<dynamic>);
  }

  Future<void> _showMapPicker({bool isOrigen = true}) async {
    final inicial = (isOrigen ? _origenLatLng : _destinoLatLng) ?? _center;
    final elegido = await Navigator.of(context).push<PuntoElegido>(MaterialPageRoute(
      builder: (_) => ElegirPuntoMapaScreen(
        esOrigen: isOrigen,
        inicial: inicial,
        origen: isOrigen ? null : _origenLatLng,
        direccionDe: _reverseGeocode,
        buscar: _buscarLugares,
        capaMosaicos: widget.mostrarMapa ? _tileLayer : null,
      ),
    ));
    if (elegido == null || !mounted) return;
    _setPunto(isOrigen, elegido.punto, elegido.direccion);
  }

  // ── Validación y envío ────────────────────────────────────────────────────

  int? get _precio {
    final v = int.tryParse(_precioCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
    return (v == null || v <= 0) ? null : v;
  }

  bool get _origenOk => _origenLatLng != null && _origenCtrl.text.trim().isNotEmpty;
  bool get _destinoOk => _destinoLatLng != null && _destinoCtrl.text.trim().isNotEmpty;
  bool get _pisosOk => kModoDomicilios || !_requiereAyuda || (_pisoOrigen != null && _pisoDestino != null);
  /// Obligatorio elegir el tipo de carga; con "Otro", la descripción es obligatoria.
  bool get _cargaOk =>
      kModoDomicilios ||
      _tipoCarga != null && (_tipoCarga != 'otro' || _descripcionCtrl.text.trim().isNotEmpty);
  bool get _formValido => _origenOk && _destinoOk && _precio != null && _pisosOk && _cargaOk;

  List<String> get _faltantes => [
        if (!_origenOk) 'origen',
        if (!_destinoOk) 'destino',
        if (_precio == null) 'precio',
        if (!_pisosOk) 'pisos',
        if (!_cargaOk) _tipoCarga == 'otro' ? 'qué envías (en la descripción)' : 'tipo de carga',
      ];

  /// Precio sugerido del viaje (sin ayuda) para el vehículo elegido; null si
  /// gerencia no configuró tarifa ni arranque o aún no hay ruta por calles.
  int? get _sugerido {
    if (kModoDomicilios) return null;
    final reglas = ConfigClienteService.instance.actual;
    final clave = claveTarifaVehiculo(_tipoVehiculoRequerido);
    final base = precioSugerido(
      arranque: tarifaPara(reglas.arranque, clave),
      tarifaKm: tarifaPara(reglas.tarifaKm, clave),
      km: _rutaKm,
    );
    return base == null ? null : base + _recargoRegreso;
  }

  /// Regreso vacío estimado: solo si gerencia activó lo intermunicipal y el
  /// destino cae fuera de toda zona. El servidor confirma el valor al publicar.
  int get _recargoRegreso {
    final reglas = ConfigClienteService.instance.actual;
    final o = _origenLatLng;
    final d = _destinoLatLng;
    if (kModoDomicilios || !reglas.intermunicipalActivo || o == null || d == null || !_destinoFueraDeCobertura) return 0;
    return recargoRegresoVacio(
      km: _distanciaKm(o, d),
      tarifaKm: tarifaPara(reglas.tarifaKm, claveTarifaVehiculo(_tipoVehiculoRequerido)),
      pct: reglas.regresoVacioPct,
    );
  }

  Future<void> _solicitar() async {
    if (_loading || _guardandoContacto) return; // doble toque
    if (!_origenOk || !_destinoOk) {
      _snack('Selecciona origen y destino');
      return;
    }
    final precio = _precio;
    if (precio == null) {
      setState(() => _precioTocado = true);
      _snack('Ingresa un precio válido');
      return;
    }
    if (!kModoDomicilios && _tipoCarga == null) {
      setState(() => _precioTocado = true);
      _snack('Elige el tipo de carga');
      return;
    }
    if (!_cargaOk) {
      setState(() => _precioTocado = true);
      _snack('Describe tu carga (elegiste "Otro")');
      return;
    }
    if (!_pisosOk) {
      _snack('Indica en qué piso se recoge y en qué piso se entrega');
      return;
    }

    if (_sinContacto && !await _guardarContacto()) return;
    if (!mounted) return;

    setState(() => _loading = true);
    final programada = _fechaHoraProgramada;
    final body = {
      'origen': {
        'direccion': _origenCtrl.text.trim(),
        'lat': _origenLatLng!.latitude,
        'lng': _origenLatLng!.longitude,
      },
      'destino': {
        'direccion': _destinoCtrl.text.trim(),
        'lat': _destinoLatLng!.latitude,
        'lng': _destinoLatLng!.longitude,
      },
      'descripcion': _descripcionCtrl.text.trim().isEmpty ? null : _descripcionCtrl.text.trim(),
      'precioCliente': precio,
      if (_receptorNombreCtrl.text.trim().isNotEmpty) 'receptorNombre': _receptorNombreCtrl.text.trim(),
      if (_receptorTelefonoCtrl.text.trim().isNotEmpty) 'receptorTelefono': _receptorTelefonoCtrl.text.trim(),
      if (_tipoVehiculoRequerido != null) 'tipoVehiculoRequerido': _tipoVehiculoRequerido,
      'tipoCarga': kModoDomicilios ? (_tipoCarga ?? 'otro') : _tipoCarga,
      'requiereAyuda': kModoDomicilios ? false : _requiereAyuda,
      if (_requiereAyuda) 'pisoOrigen': _pisoOrigen,
      if (_requiereAyuda) 'pisoDestino': _pisoDestino,
      if (programada != null) 'fechaProgramada': _formatFecha(programada),
      if (programada != null) 'horaProgramada': _formatHora(programada),
    };
    try {
      // Misma clave si el usuario reintenta tras un fallo de red: el backend
      // no crea un segundo viaje/reserva.
      final key = _requestKey.keyFor(body);
      Map<String, dynamic>? creado;
      if (programada != null) {
        creado = await ApiClient.instance.reserveTrip(body, idempotencyKey: key);
      } else {
        await ApiClient.instance.requestTrip(body, idempotencyKey: key);
      }
      _requestKey.settle();

      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // Una reserva no aparece en GET /trips/active (a propósito: no
          // bloquea pedir otro viaje ya), así que RastreoScreen no la vería.
          // El detalle sí la trae por id.
          final tripId = creado?['id']?.toString();
          if (tripId != null) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ViajeDetalleScreen(tripId: tripId)));
          } else {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RastreoScreen()));
          }
        });
      }
    } catch (e) {
      _requestKey.settle(e);
      if (mounted) _handleRequestError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _formatFecha(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String _formatHora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// Abre el date/time picker nativo. El backend exige una anticipación
  /// mínima (400 con su mensaje si no se cumple); aquí solo se evita el
  /// pasado (`firstDate: hoy`).
  Future<void> _elegirFechaHora() async {
    final ahora = DateTime.now();
    final base = _fechaHoraProgramada ?? ahora.add(const Duration(hours: 3));
    final fecha = await showDatePicker(
      context: context,
      initialDate: base.isBefore(ahora) ? ahora : base,
      firstDate: ahora,
      lastDate: ahora.add(const Duration(days: 30)),
    );
    if (fecha == null || !mounted) return;
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
      // es_CO trae la hora en 24 h; es_US la trae en 12 h (a. m./p. m.).
      // es_CO usa 24 h; es_US da 12 h con los textos en español.
      builder: (ctx, child) => Localizations.localeOf(ctx).languageCode == 'es'
          ? Localizations.override(context: ctx, locale: const Locale('es', 'US'), child: child)
          : child!,
    );
    if (hora == null || !mounted) return;
    setState(() => _fechaHoraProgramada = DateTime(fecha.year, fecha.month, fecha.day, hora.hour, hora.minute));
  }

  // ── Rutas favoritas (GET/POST/DELETE /api/favorites) ────────────────────────

  Future<void> _mostrarFavoritos() async {
    List<Map<String, dynamic>> favoritos;
    try {
      favoritos = await FavoriteService.getFavorites();
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._mostrarFavoritos error', e);
      if (mounted) _snack('No se pudieron cargar tus rutas favoritas.');
      return;
    }
    if (!mounted) return;
    if (favoritos.isEmpty) {
      _snack('Aún no tienes rutas favoritas. Elige origen y destino y toca "Guardar ruta".');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('Mis rutas', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black87)),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: favoritos.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final ruta = favoritos[i];
                      final origen = ruta['origen'] as Map<String, dynamic>? ?? const {};
                      final destino = ruta['destino'] as Map<String, dynamic>? ?? const {};
                      return ListTile(
                        leading: const Icon(Icons.star, color: _kPrimary),
                        title: Text(ruta['nombre']?.toString() ?? ''),
                        subtitle: Text(
                          '${origen['direccion'] ?? ''}  →  ${destino['direccion'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: _kDestino),
                          tooltip: 'Borrar',
                          onPressed: () async {
                            try {
                              await FavoriteService.deleteFavorite(ruta['id']);
                              favoritos.removeAt(i);
                              setSheetState(() {});
                            } catch (e) {
                              LoggerService.instance.warning('nuevo_envio._mostrarFavoritos borrar error', e);
                              if (mounted) _snack('No se pudo borrar la ruta.');
                            }
                          },
                        ),
                        onTap: () => _usarFavorita(ctx, origen, destino),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _usarFavorita(BuildContext ctx, Map<String, dynamic> origen, Map<String, dynamic> destino) {
    final oLat = double.tryParse(origen['lat']?.toString() ?? '');
    final oLng = double.tryParse(origen['lng']?.toString() ?? '');
    final dLat = double.tryParse(destino['lat']?.toString() ?? '');
    final dLng = double.tryParse(destino['lng']?.toString() ?? '');
    if (oLat == null || oLng == null || dLat == null || dLng == null) return;
    Navigator.pop(ctx);
    // Mismo mecanismo que al elegir una dirección buscada o en el mapa.
    _setPunto(true, LatLng(oLat, oLng), origen['direccion']?.toString() ?? '');
    _setPunto(false, LatLng(dLat, dLng), destino['direccion']?.toString() ?? '');
  }

  Future<void> _guardarRuta() async {
    final ctrl = TextEditingController();
    final nombre = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Guardar ruta'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Ej: Casa - Trabajo'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kPrimary),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    // Se dispone en el siguiente frame: el diálogo aún se está cerrando
    // (animación de salida) cuando `showDialog` resuelve.
    WidgetsBinding.instance.addPostFrameCallback((_) => ctrl.dispose());
    if (nombre == null || nombre.trim().isEmpty || !mounted) return;
    if (!_origenOk || !_destinoOk) return;
    try {
      await FavoriteService.createFavorite(
        nombre: nombre.trim(),
        origenDireccion: _origenCtrl.text.trim(),
        origenLat: _origenLatLng!.latitude,
        origenLng: _origenLatLng!.longitude,
        destinoDireccion: _destinoCtrl.text.trim(),
        destinoLat: _destinoLatLng!.latitude,
        destinoLng: _destinoLatLng!.longitude,
      );
      if (mounted) _snack('Ruta guardada.');
    } catch (e) {
      LoggerService.instance.warning('nuevo_envio._guardarRuta error', e);
      if (mounted) _snack('No se pudo guardar la ruta.');
    }
  }

  void _handleRequestError(Object e) {
    if (esFotoRequerida(e)) {
      avisarFotoRequerida(context);
      return;
    }
    if (e is ApiException && e.code == 'RECEPTOR_IGUAL_CLIENTE') {
      setState(() => _errorReceptor = e.message);
      return;
    }
    if (esSinContactoEmergencia(e)) {
      // El dato local estaba desactualizado: muestra la tarjeta y baja hasta ella.
      setState(() => _sinContacto = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _contactoKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
      });
      return;
    }
    if (e is ApiException && e.statusCode == 409) {
      // El backend responde 409 { error, viajeId } cuando el cliente ya tiene
      // un viaje activo: ofrecer ir directamente al seguimiento.
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ya tienes un viaje activo'),
          content: Text(
            e.message.isNotEmpty
                ? e.message
                : 'Debes cancelarlo o esperar a que termine antes de solicitar otro.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const RastreoScreen()),
                );
              },
              child: const Text('Ver mi viaje'),
            ),
          ],
        ),
      );
      return;
    }
    if (e is ApiException && esCuentaNoActiva(e)) {
      mostrarCuentaNoActivaDialog(context, e);
      return;
    }
    _snack(e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', ''));
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  static double _distanciaKm(LatLng a, LatLng b) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180.0;
    final dLat = rad(b.latitude - a.latitude);
    final dLon = rad(b.longitude - a.longitude);
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return r * 2 * math.asin(math.sqrt(h));
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.mostrarMapa) ...[
                      _buildMapSection(),
                      const SizedBox(height: 20),
                    ],
                    const _StepLabel(numero: 1, label: 'Ruta'),
                    const SizedBox(height: 8),
                    _buildRutaCard(),
                    const SizedBox(height: 8),
                    _buildRutasFavoritasRow(),
                    const SizedBox(height: 24),
                    if (!kModoDomicilios) ...[
                      _buildProgramar(),
                      const SizedBox(height: 24),
                    ],
                    if (!kModoDomicilios) ...[
                      const _StepLabel(numero: 3, label: '¿Qué vas a enviar?'),
                      const SizedBox(height: 8),
                      _buildTipoCarga(),
                    ],
                    _buildDescripcion(),
                    const SizedBox(height: 24),
                    const _StepLabel(numero: 4, label: '¿Quién recibe?', opcional: true),
                    const SizedBox(height: 8),
                    _buildReceptor(),
                    const SizedBox(height: 24),
                    if (!kModoDomicilios) ...[
                    const _StepLabel(numero: 5, label: '¿Qué vehículo necesitas?', opcional: true),
                    const SizedBox(height: 8),
                    _buildVehiculo(),
                    const SizedBox(height: 24),
                    const _StepLabel(numero: 6, label: '¿El conductor debe ayudar a cargar y descargar?'),
                    const SizedBox(height: 8),
                    _buildAyuda(),
                    const SizedBox(height: 24),
                    ],
                    const _StepLabel(numero: 7, label: kModoDomicilios ? 'Valor del domicilio' : 'Tu oferta'),
                    const SizedBox(height: 8),
                    _buildPrecio(),
                    if (_sinContacto) ...[
                      const SizedBox(height: 24),
                      _buildContactoEmergencia(),
                    ],
                    const SizedBox(height: 28),
                    _buildBoton(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Volver',
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.chevron_left_rounded, size: 28, color: Colors.black87),
            ),
          ),
          const Text(
            'Nuevo domicilio',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black87, letterSpacing: -0.2),
          ),
        ],
      ),
    );
  }

  Widget _avisoFueraDeCobertura(Key key, String texto) {
    return Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(52, 0, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: Colors.orange.shade800),
          const SizedBox(width: 6),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 12, color: Colors.orange.shade900)),
          ),
        ],
      ),
    );
  }

  Widget _buildRutaCard() {
    final o = _origenLatLng;
    final d = _destinoLatLng;
    final cargandoOrigen = _loadingLocation && _locParaOrigen;
    final cargandoDestino = _loadingLocation && !_locParaOrigen;
    return _Card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _PuntoRow(
            key: const Key('fila_origen'),
            color: _kOrigen,
            icon: Icons.trip_origin,
            label: 'Origen',
            placeholder: '¿Dónde recogemos?',
            valor: _origenOk ? _origenCtrl.text : null,
            estado: cargandoOrigen
                ? 'Obteniendo tu ubicación…'
                : (_resolviendoOrigen ? 'Buscando la dirección…' : null),
            onTap: () => _elegirPunto(isOrigen: true),
          ),
          if (_locError != null && _locParaOrigen) _buildLocError(isOrigen: true),
          if (_origenOk && _origenFueraDeCobertura)
            _avisoFueraDeCobertura(
              const Key('aviso_fuera_cobertura'),
              'Este punto de recogida está fuera de nuestra zona de cobertura. '
              'Elige otro origen.',
            ),
          const Divider(height: 1, indent: 52, color: Color(0xFFF0F0F0)),
          _PuntoRow(
            key: const Key('fila_destino'),
            color: _kDestino,
            icon: Icons.location_on,
            label: 'Destino',
            placeholder: '¿A dónde lo llevamos?',
            valor: _destinoOk ? _destinoCtrl.text : null,
            estado: cargandoDestino
                ? 'Obteniendo tu ubicación…'
                : (_resolviendoDestino ? 'Buscando la dirección…' : null),
            onTap: () => _elegirPunto(isOrigen: false),
          ),
          if (_locError != null && !_locParaOrigen) _buildLocError(isOrigen: false),
          if (_destinoOk && _destinoFueraDeCobertura)
            _avisoFueraDeCobertura(
              const Key('aviso_destino_fuera_cobertura'),
              ConfigClienteService.instance.actual.intermunicipalActivo
                  ? 'Viaje intermunicipal: el destino está fuera de nuestras zonas. '
                      'El precio sugerido incluye el regreso del conductor; se confirma al publicar.'
                  : 'El destino está fuera de nuestra zona de cobertura. '
                      'Elige otro destino.',
            ),
          if (o != null && d != null) ...[
            const Divider(height: 1, color: Color(0xFFF0F0F0)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.route_outlined, size: 18, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _rutaKm != null
                          ? 'Por las calles: ${_formatKm(_rutaKm!)} · unos $_rutaMin min'
                          : 'Distancia aprox.: ${_formatKm(_distanciaKm(o, d))} en línea recta',
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _formatKm(double km) {
    if (km < 1) return '${(km * 1000).round()} m';
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  Widget _buildLocError({required bool isOrigen}) {
    final acciones = <Widget>[
      OutlinedButton.icon(
        key: const Key('btn_reintentar_ubicacion'),
        onPressed: () => _getCurrentLocation(isOrigen: isOrigen),
        style: OutlinedButton.styleFrom(
          foregroundColor: _kPrimary,
          backgroundColor: Colors.white,
          side: const BorderSide(color: _kBorde),
        ),
        icon: const Icon(Icons.my_location, size: 16),
        label: const Text('Reintentar'),
      ),
      if (_locIssue == LocationIssue.serviceDisabled)
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kPrimary),
          onPressed: LocationPermissionHelper.openLocationSettings,
          child: const Text('Activar ubicación'),
        ),
      if (_locIssue == LocationIssue.deniedForever)
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kPrimary),
          onPressed: LocationPermissionHelper.openAppSettings,
          child: const Text('Abrir ajustes'),
        ),
      TextButton.icon(
        onPressed: () => _searchAddress(isOrigen: isOrigen),
        icon: const Icon(Icons.search, size: 16),
        label: const Text('Buscar dirección'),
      ),
    ];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 18, color: Color(0xFFC2410C)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$_locError También puedes buscar la dirección o tocar el mapa.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF7C2D12), height: 1.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 0, crossAxisAlignment: WrapCrossAlignment.center, children: acciones),
        ],
      ),
    );
  }

  Widget _buildRutasFavoritasRow() {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        OutlinedButton.icon(
          key: const Key('btn_mis_rutas'),
          style: OutlinedButton.styleFrom(
            foregroundColor: ColoresApp.azul,
            side: const BorderSide(color: _kBorde),
          ),
          onPressed: _mostrarFavoritos,
          icon: const Icon(Icons.star_border, size: 18),
          label: const Text('Mis rutas'),
        ),
        if (_origenOk && _destinoOk)
          TextButton.icon(
            key: const Key('btn_guardar_ruta'),
            onPressed: _guardarRuta,
            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: const Text('Guardar ruta'),
          ),
      ],
    );
  }

  static const List<String> _diasSemana = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

  Widget _buildProgramar() {
    final programada = _fechaHoraProgramada;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepLabel(numero: 2, label: 'Cuándo'),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          key: const Key('segmento_ahora_programar'),
          segments: const [
            ButtonSegment(value: false, label: Text('Ahora')),
            ButtonSegment(value: true, label: Text('Programar')),
          ],
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: ColoresApp.azul.withValues(alpha: 0.12),
            selectedForegroundColor: ColoresApp.azul,
            side: const BorderSide(color: _kBorde),
          ),
          selected: {programada != null},
          onSelectionChanged: (s) {
            if (s.first) {
              _elegirFechaHora();
            } else {
              setState(() => _fechaHoraProgramada = null);
            }
          },
        ),
        if (programada != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.event_outlined, size: 18, color: Colors.grey[600]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_diasSemana[programada.weekday - 1]} ${_formatFecha(programada)} ${hora12(programada)}',
                  style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                ),
              ),
              TextButton(onPressed: _elegirFechaHora, child: const Text('Cambiar')),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTipoCarga() {
    final faltaTipo = _precioTocado && _tipoCarga == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in ConfigClienteService.instance.actual.tiposCarga)
            ChoiceChip(
              key: Key('tipo_carga_${t.clave}'),
              label: Text(t.etiqueta),
              selected: _tipoCarga == t.clave,
              selectedColor: ColoresApp.azulTenue,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              side: const BorderSide(color: ColoresApp.borde),
              checkmarkColor: ColoresApp.azul,
              onSelected: (_) => setState(() => _tipoCarga = t.clave),
            ),
        ]),
        if (faltaTipo) ...[
          const SizedBox(height: 6),
          const Text('Elige el tipo de carga.', style: TextStyle(fontSize: 12, color: _kDestino)),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildDescripcion() {
    return _Card(
      child: TextField(
        controller: _descripcionCtrl,
        onChanged: (_) {
          if (_tipoCarga == 'otro') setState(() {});
        },
        style: const TextStyle(fontSize: 14, color: Colors.black87),
        minLines: 1,
        maxLines: 4,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          counterText: '',
          hintText: _tipoCarga == 'otro'
              ? 'Cuéntanos qué vas a enviar (obligatorio)'
              : 'Ej: 3 cajas medianas, una nevera, 200 kg aprox.',
        ),
      ),
    );
  }

  Widget _buildReceptor() {
    return _Card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              key: const Key('campo_receptor_nombre'),
              controller: _receptorNombreCtrl,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: 'Nombre de quien recibe',
              ),
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFF0F0F0)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              key: const Key('campo_receptor_telefono'),
              controller: _receptorTelefonoCtrl,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
              keyboardType: TextInputType.phone,
              onChanged: (_) {
                if (_errorReceptor != null) setState(() => _errorReceptor = null);
              },
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: 'Teléfono de quien recibe',
                errorText: _errorReceptor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVehiculo() {
    return Row(
      children: [
        for (final t in TipoVehiculoMapa.values) ...[
          if (t.index > 0) const SizedBox(width: 10),
          Expanded(child: _opcionVehiculo(t)),
        ],
      ],
    );
  }

  /// Tarjeta de un vehículo; tocar la elegida otra vez la quita (cualquiera).
  Widget _opcionVehiculo(TipoVehiculoMapa t) {
    final seleccionado = _tipoVehiculoRequerido == t.nombre;
    return GestureDetector(
      key: Key('opcion_vehiculo_${t.name}'),
      onTap: () => setState(() => _tipoVehiculoRequerido = seleccionado ? null : t.nombre),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: seleccionado ? const Color(0xFFEFF6FF) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: seleccionado ? _kPrimary : _kBorde, width: seleccionado ? 1.4 : 1),
        ),
        child: Column(
          children: [
            VehiculoMapa(
              tipo: t,
              color: seleccionado ? _kPrimary : const Color(0xFF9CA3AF),
              tamano: 40,
            ),
            const SizedBox(height: 6),
            Text(
              t.nombre,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: seleccionado ? FontWeight.w700 : FontWeight.w600,
                color: seleccionado ? _kPrimary : Colors.black87,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              t.subtitulo,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 10, color: Colors.black54, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAyuda() {
    Widget pisos(String titulo, int? valor, ValueChanged<int> onSel, String keyPrefijo) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black87)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in pisosAyuda.entries)
                ChoiceChip(
                  key: Key('${keyPrefijo}_${e.key}'),
                  label: Text(e.value),
                  selected: valor == e.key,
                  selectedColor: ColoresApp.azulTenue,
                  backgroundColor: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  side: const BorderSide(color: ColoresApp.borde),
                  checkmarkColor: ColoresApp.azul,
                  onSelected: (_) => setState(() => onSel(e.key)),
                ),
            ]),
          ],
        );
    final faltanPisos = _requiereAyuda && !_pisosOk && _precioTocado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpcionRadio(
          key: const Key('ayuda_no'),
          texto: 'No, yo bajo todo y el conductor solo transporta',
          elegida: !_requiereAyuda,
          onTap: () => setState(() => _requiereAyuda = false),
        ),
        const SizedBox(height: 8),
        OpcionRadio(
          key: const Key('ayuda_si'),
          texto: 'Sí, que el conductor me ayude',
          elegida: _requiereAyuda,
          onTap: () => setState(() => _requiereAyuda = true),
        ),
        if (_requiereAyuda) ...[
          const SizedBox(height: 14),
          pisos('¿En qué piso se recoge?', _pisoOrigen, (p) => _pisoOrigen = p, 'piso_origen'),
          const SizedBox(height: 12),
          pisos('¿En qué piso se entrega?', _pisoDestino, (p) => _pisoDestino = p, 'piso_destino'),
          const SizedBox(height: 12),
          if (faltanPisos) ...[
            const Text('Elige los dos pisos.', style: TextStyle(fontSize: 12, color: _kDestino)),
            const SizedBox(height: 8),
          ],
          const CajaAviso(texto: 'La ayuda la cotiza cada conductor en su oferta.'),
        ],
      ],
    );
  }

  Widget _buildSugerido(int sugerido) {
    final vehiculo = _tipoVehiculoRequerido == null ? '' : ' para $_tipoVehiculoRequerido';
    return Container(
      key: const Key('tarjeta_precio_sugerido'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorde),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Precio sugerido$vehiculo: ${formatearPesos(sugerido)}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.black87)),
            if (_recargoRegreso > 0)
              Text('Incluye regreso vacío +${formatearPesos(_recargoRegreso)}',
                  key: const Key('linea_regreso_vacio'),
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            if (_requiereAyuda)
              Text('Solo el viaje; la ayuda va aparte en cada oferta.',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ]),
        ),
        TextButton(
          key: const Key('usar_precio_sugerido'),
          onPressed: () => setState(() {
            _precioCtrl.text = formatearMiles(sugerido.toString());
            _precioTocado = true;
          }),
          child: const Text('Usar este precio'),
        ),
      ]),
    );
  }

  Widget _buildPrecio() {
    final sugerido = _sugerido;
    final error = _precioTocado && _precio == null ? 'Ingresa el valor que ofreces (mayor a \$0).' : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sugerido != null) _buildSugerido(sugerido),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: error != null ? _kDestino : _kBorde, width: error != null ? 1.4 : 1),
          ),
          child: Row(
            children: [
              const Text('\$', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.black54)),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('campo_precio'),
                  controller: _precioCtrl,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.black87),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    hintText: '0',
                  ),
                  inputFormatters: [MilesInputFormatter()],
                  onChanged: (_) => setState(() => _precioTocado = true),
                ),
              ),
              Text('COP', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[500])),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          error ?? 'Es el valor que propones. Los conductores pueden aceptarlo o enviarte una contraoferta.',
          style: TextStyle(fontSize: 12, height: 1.3, color: error != null ? _kDestino : Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildContactoEmergencia() {
    return Container(
      key: _contactoKey,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ColoresApp.azul.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: _kDestino.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              alignment: Alignment.center,
              child: const Text('SOS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _kDestino)),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Contacto de emergencia', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Falta este dato para publicar', style: TextStyle(fontSize: 12.5, color: Colors.black54)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          const CajaAviso(
            icono: Icons.shield_outlined,
            color: ColoresApp.azul,
            fondo: ColoresApp.azulTenue,
            texto: 'Por tu seguridad 🛡️ — Solo lo llamamos si activas el SOS durante un viaje. No se lo mostramos al conductor.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('campo_emergencia_nombre'),
            controller: _emNombreCtrl,
            enabled: !_guardandoContacto,
            textCapitalization: TextCapitalization.words,
            decoration: decoracionCampoAuth(label: 'Nombre', icono: Icons.person_outline),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('campo_emergencia_telefono'),
            controller: _emTelefonoCtrl,
            enabled: !_guardandoContacto,
            keyboardType: TextInputType.phone,
            decoration: decoracionCampoAuth(label: 'Teléfono', icono: Icons.phone_outlined),
          ),
          if (_errorContacto != null) ...[const SizedBox(height: 8), AvisoErrorAuth(mensaje: _errorContacto!)],
          const SizedBox(height: 8),
          Text('Queda guardado en tu perfil; no te lo volvemos a pedir.', style: TextStyle(fontSize: 11.5, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildBoton() {
    final faltan = _faltantes;
    final habilitado = !_loading && !_guardandoContacto && _formValido;
    final reservando = _fechaHoraProgramada != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52,
          child: ElevatedButton(
            key: const Key('btn_solicitar'),
            onPressed: habilitado ? _solicitar : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _kPrimary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFBFD0F5),
              disabledForegroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: (_loading || _guardandoContacto)
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                      const SizedBox(width: 12),
                      Text(reservando ? 'Reservando…' : 'Enviando solicitud…', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ],
                  )
                : Text(_sinContacto ? 'Guardar y publicar envío' : (reservando ? 'Reservar viaje' : (kModoDomicilios ? 'Pedir domicilio' : 'Solicitar viaje')), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
        if (faltan.isNotEmpty && !_loading) ...[
          const SizedBox(height: 8),
          Text(
            'Para continuar indica: ${_listaHumana(faltan)}.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ],
    );
  }

  static String _listaHumana(List<String> items) {
    if (items.length == 1) return items.first;
    return '${items.sublist(0, items.length - 1).join(', ')} y ${items.last}';
  }

  /// Tarjeta sobre el mapa con lo que importa del envío: distancia y tiempo.
  Widget _estadoRuta() {
    final lista = _rutaKm != null;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: _kPrimary, borderRadius: BorderRadius.circular(9)),
              child: const Icon(Icons.local_shipping_outlined, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lista
                        ? '${_formatKm(_rutaKm!)} · $_rutaMin min'
                        : '~${_formatKm(_distanciaKm(_origenLatLng!, _destinoLatLng!))}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    lista ? 'Ruta por las calles' : 'Calculando la ruta…',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapSection() {
    final o = _origenLatLng;
    final d = _destinoLatLng;
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorde),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapCtrl,
            options: _mapOptions,
            children: [
              _tileLayer,
              if (o != null && d != null && _ruta != null)
                PolylineLayer(polylines: [
                  Polyline(
                    points: _ruta!,
                    color: _kPrimary,
                    strokeWidth: 5,
                    borderColor: Colors.white,
                    borderStrokeWidth: 2,
                  ),
                ]),
              MarkerLayer(markers: [
                if (o != null)
                  Marker(point: o, width: 30, height: 30, child: const _PuntoRuta(color: _kOrigen, letra: 'A')),
                if (d != null)
                  Marker(point: d, width: 30, height: 30, child: const _PuntoRuta(color: _kDestino, letra: 'B')),
              ]),
            ],
          ),
          if (o != null && d != null)
            Positioned(left: 10, top: 10, right: 64, child: _estadoRuta()),
          Positioned(
            right: 10,
            top: 10,
            child: _MapButton(
              tooltip: 'Usar mi ubicación como origen',
              loading: _loadingLocation,
              onTap: () => _getCurrentLocation(isOrigen: true),
            ),
          ),
          if (o == null || d == null) Positioned(
            left: 10,
            bottom: 10,
            right: 60,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.touch_app_outlined, size: 14, color: Colors.black54),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Toca el mapa para marcar un punto',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey[800]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────────

/// Punto A/B del mapa: círculo de color con borde blanco y sombra.
class _PuntoRuta extends StatelessWidget {
  final Color color;
  final String letra;
  const _PuntoRuta({required this.color, required this.letra});

  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Text(letra, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
      );
}

/// Formatea dígitos con separador de miles colombiano: 150000 -> 150.000.
String formatearMiles(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (digits.isEmpty) return '';
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return buf.toString();
}

class MilesInputFormatter extends TextInputFormatter {
  static const int maxDigitos = 9;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > maxDigitos) return oldValue;
    final text = formatearMiles(digits);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class _StepLabel extends StatelessWidget {
  final int numero;
  final String label;
  final bool opcional;
  const _StepLabel({required this.numero, required this.label, this.opcional = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: _kPrimary, shape: BoxShape.circle),
          child: Text('$numero', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black87),
          ),
        ),
        if (opcional) ...[
          const SizedBox(width: 6),
          Text('(opcional)', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
        ],
      ],
    );
  }
}

class _PuntoRow extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final String placeholder;
  final String? valor;
  final String? estado;
  final VoidCallback onTap;

  const _PuntoRow({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
    required this.placeholder,
    required this.valor,
    required this.estado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final vacio = valor == null;
    return Semantics(
      button: true,
      label: '$label: ${valor ?? placeholder}',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: TextStyle(fontSize: 11, letterSpacing: 0.4, color: Colors.grey[500], fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      valor ?? placeholder,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: vacio ? FontWeight.w500 : FontWeight.w600,
                        color: vacio ? Colors.grey[500] : Colors.black87,
                      ),
                    ),
                    if (estado != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: ColoresApp.azul)),
                          const SizedBox(width: 8),
                          Flexible(child: Text(estado!, style: TextStyle(fontSize: 12, color: Colors.grey[600]))),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(vacio ? Icons.add_circle_outline : Icons.edit_outlined, size: 20, color: vacio ? _kPrimary : Colors.grey[500]),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  final String tooltip;
  final bool loading;
  final VoidCallback onTap;
  const _MapButton({required this.tooltip, required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 2,
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: loading ? null : onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: loading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ColoresApp.azul))
                  : const Icon(Icons.my_location, size: 20, color: _kPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _Card({required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorde),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
