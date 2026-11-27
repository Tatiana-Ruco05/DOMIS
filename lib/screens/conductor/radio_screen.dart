import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../../core/formato_hora.dart';
import '../../core/navegador_global.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../../services/api/radio_api.dart';
import '../../services/socket_service_client.dart';
import '../../widgets/error_carga.dart';
import '../shared/ui_compartida.dart';

/// Push `radio` (la central habló): abre el radio en ese canal.
void abrirRadioGlobal(String? canal) {
  navegadorGlobal.currentState?.push(MaterialPageRoute(builder: (_) => RadioScreen(canalInicial: canal)));
}

/// Central GV: radio de voz con la central. Se mantiene pulsado el botón para
/// grabar (hasta 15 s) y al soltar se envía. Los canales solo existen mientras
/// el domi tiene un pedido activo (`pedido-<id>`; en Plus también su sector).
class RadioScreen extends StatefulWidget {
  /// Canal que se abre primero (p. ej. `pedido-12` desde el pedido en curso).
  final String? canalInicial;

  const RadioScreen({super.key, this.canalInicial});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  static const _maxSegundos = 15;
  static const _minSegundos = 0.5;

  List<Map<String, dynamic>> _canales = [];
  String? _canal;
  List<Map<String, dynamic>> _mensajes = [];
  bool _cargando = true;
  bool _error = false;
  bool _cerrado = false;

  AudioRecorder? _grabadora;
  AudioPlayer? _reproductor;
  int? _sonando;
  bool _grabando = false;
  bool _enviando = false;
  DateTime? _inicioGrabacion;
  Timer? _tope;
  Timer? _reloj;
  double _segundos = 0;

  Timer? _sondeo;
  StreamSubscription<Map<String, dynamic>>? _sub;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _cargarCanales();
    // Respaldo del socket (en segundo plano se cae): cada 5 s.
    _sondeo = Timer.periodic(const Duration(seconds: 5), (_) => _cargarMensajes(silencioso: true));
    _sub = SocketServiceClient.instance.onRadio.listen(_alEvento);
  }

  @override
  void dispose() {
    _sondeo?.cancel();
    _tope?.cancel();
    _reloj?.cancel();
    _sub?.cancel();
    _grabadora?.dispose();
    _reproductor?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _cargarCanales() async {
    setState(() { _cargando = true; _error = false; });
    try {
      final c = await RadioApi.misCanales();
      if (!mounted) return;
      final ids = c.map((e) => '${e['id']}').toList();
      setState(() {
        _canales = c;
        _canal = ids.contains(widget.canalInicial)
            ? widget.canalInicial
            : (ids.contains(_canal) ? _canal : (ids.isEmpty ? null : ids.last));
        _cerrado = false;
      });
      await _cargarMensajes();
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _cargarMensajes({bool silencioso = false}) async {
    final canal = _canal;
    if (canal == null || _cerrado) return;
    try {
      final m = await RadioApi.mensajes(canal);
      if (!mounted || canal != _canal) return;
      final nuevos = m.length != _mensajes.length;
      setState(() => _mensajes = m);
      if (nuevos) _alFinal();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 410) setState(() => _cerrado = true);
    } catch (_) {
      // Sin red: el siguiente sondeo lo intenta de nuevo.
    }
  }

  void _alEvento(Map<String, dynamic> d) {
    if (!mounted) return;
    switch (d['evento']) {
      case 'radio:mensaje':
        if (d['canal'] != _canal) return;
        if (_mensajes.any((m) => m['id'] == d['id'])) return;
        setState(() => _mensajes = [..._mensajes, d]);
        _alFinal();
        // Como un radio: lo que dice la central suena solo.
        if ((d['emisor'] as Map?)?['tipo'] == 'operador' && !_grabando) _reproducir(d);
      case 'radio:abierto':
      case 'radio:cerrado':
        _cargarCanales();
    }
  }

  void _alFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    });
  }

  Future<void> _reproducir(Map<String, dynamic> m) async {
    final id = m['id'] as int?;
    final url = m['audioUrl'] as String?;
    if (url == null) return;
    final r = _reproductor ??= AudioPlayer()..onPlayerComplete.listen((_) { if (mounted) setState(() => _sonando = null); });
    try {
      await r.stop();
      if (_sonando == id) { setState(() => _sonando = null); return; }
      setState(() => _sonando = id);
      await r.play(UrlSource(url));
    } catch (_) {
      if (mounted) {
        setState(() => _sonando = null);
        _aviso('No se pudo reproducir la nota');
      }
    }
  }

  Future<void> _empezar() async {
    if (_grabando || _enviando || _cerrado || _canal == null) return;
    final g = _grabadora ??= AudioRecorder();
    if (!await g.hasPermission()) {
      _aviso('Activa el permiso del micrófono para usar el radio');
      return;
    }
    await _reproductor?.stop();
    final ruta = '${Directory.systemTemp.path}/radio_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await g.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 48000, sampleRate: 22050, numChannels: 1), path: ruta);
    _inicioGrabacion = DateTime.now();
    _tope = Timer(const Duration(seconds: _maxSegundos), _soltar);
    _reloj = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted && _inicioGrabacion != null) {
        setState(() => _segundos = DateTime.now().difference(_inicioGrabacion!).inMilliseconds / 1000);
      }
    });
    if (mounted) setState(() { _grabando = true; _segundos = 0; _sonando = null; });
  }

  Future<void> _soltar() async {
    if (!_grabando) return;
    _tope?.cancel();
    _reloj?.cancel();
    final inicio = _inicioGrabacion;
    _inicioGrabacion = null;
    final ruta = await _grabadora?.stop();
    if (!mounted) return;
    setState(() => _grabando = false);
    final dur = inicio == null ? 0.0 : DateTime.now().difference(inicio).inMilliseconds / 1000;
    if (ruta == null || dur < _minSegundos) {
      _aviso('Mantén pulsado para hablar');
      return;
    }
    final canal = _canal!;
    setState(() => _enviando = true);
    try {
      final archivo = File(ruta);
      final msg = await RadioApi.enviar(canal, await archivo.readAsBytes(), dur.clamp(_minSegundos, _maxSegundos.toDouble()));
      unawaited(archivo.delete().catchError((_) => archivo));
      if (mounted && canal == _canal && !_mensajes.any((m) => m['id'] == msg['id']) && msg['id'] != null) {
        setState(() => _mensajes = [..._mensajes, msg]);
        _alFinal();
      }
    } catch (e) {
      if (e is ApiException && e.statusCode == 410) {
        if (mounted) setState(() => _cerrado = true);
      } else {
        _aviso(e is ApiException ? e.message : 'No se pudo enviar la nota. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      appBar: AppBar(title: const Text('Radio con la central')),
      body: _cargando && _canales.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error
              ? ErrorCarga(titulo: 'No se pudo abrir el radio', onReintentar: _cargarCanales)
              : _canales.isEmpty
                  ? _vacio()
                  : Column(children: [
                      if (_canales.length > 1) _selector(),
                      if (_cerrado)
                        Container(
                          key: const Key('radio_cerrado'),
                          width: double.infinity,
                          color: ColoresApp.naranja.withValues(alpha: 0.12),
                          padding: const EdgeInsets.all(12),
                          child: const Text('El canal se cerró: el pedido ya no está activo.'),
                        ),
                      Expanded(child: _lista()),
                    ]),
      bottomNavigationBar: (_canales.isNotEmpty && !_cerrado && !_error) ? _botonHablar() : null,
    );
  }

  Widget _vacio() => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.settings_voice_outlined, size: 56, color: ColoresApp.textoSecundario),
            SizedBox(height: 12),
            Text('Sin canales abiertos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text('El radio se abre cuando tienes un pedido activo.', textAlign: TextAlign.center, style: TextStyle(color: ColoresApp.textoSecundario)),
          ]),
        ),
      );

  Widget _selector() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Row(
          children: _canales.map((c) {
            final id = '${c['id']}';
            final sector = c['tipo'] == 'sector';
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(sector ? Icons.map_outlined : Icons.delivery_dining, size: 18),
                label: Text(sector ? 'Sector ${c['nombre'] ?? ''}' : 'Pedido #${c['pedidoId'] ?? ''}'),
                selected: id == _canal,
                onSelected: (_) {
                  if (id == _canal) return;
                  setState(() { _canal = id; _mensajes = []; _cerrado = false; });
                  _cargarMensajes();
                },
              ),
            );
          }).toList(),
        ),
      );

  Widget _lista() {
    if (_mensajes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Aún no hay notas en este canal.\nMantén pulsado el botón para hablar con la central.', textAlign: TextAlign.center, style: TextStyle(color: ColoresApp.textoSecundario)),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(12),
      itemCount: _mensajes.length,
      itemBuilder: (_, i) {
        final m = _mensajes[i];
        final emisor = (m['emisor'] as Map?) ?? const {};
        final central = emisor['tipo'] == 'operador';
        final sonando = _sonando == m['id'];
        final hora = DateTime.tryParse('${m['createdAt'] ?? ''}')?.toLocal();
        final dur = (m['duracion'] as num?)?.toDouble() ?? 0;
        return Align(
          alignment: central ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            key: Key('radio_msg_${m['id']}'),
            margin: const EdgeInsets.only(bottom: 8),
            constraints: const BoxConstraints(maxWidth: 300),
            padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
            decoration: BoxDecoration(
              color: central ? Colors.white : ColoresApp.azulOscuro.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ColoresApp.borde),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: sonando ? 'Detener' : 'Escuchar',
                icon: Icon(sonando ? Icons.stop_circle : Icons.play_circle_fill, size: 34, color: ColoresApp.azulOscuro),
                onPressed: () => _reproducir(m),
              ),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(central ? 'Central · ${emisor['nombre'] ?? ''}' : '${emisor['nombre'] ?? 'Domi'}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${dur.toStringAsFixed(0)} s${hora == null ? '' : ' · ${hora12(hora)}'}',
                      style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _botonHablar() {
    final restante = (_maxSegundos - _segundos).clamp(0, _maxSegundos).ceil();
    return BarraInferiorFija(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          _enviando ? 'Enviando…' : (_grabando ? 'Grabando… suelta para enviar ($restante s)' : 'Mantén pulsado para hablar'),
          style: TextStyle(color: _grabando ? ColoresApp.rojo : ColoresApp.textoSecundario, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          key: const Key('radio_hablar'),
          onLongPressStart: (_) => _empezar(),
          onLongPressEnd: (_) => _soltar(),
          onTap: () => _aviso('Mantén pulsado para hablar'),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: _grabando ? 84 : 72,
            height: _grabando ? 84 : 72,
            decoration: BoxDecoration(shape: BoxShape.circle, color: _grabando ? ColoresApp.rojo : ColoresApp.azulOscuro),
            child: _enviando
                ? const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                : const Icon(Icons.mic, color: Colors.white, size: 36),
          ),
        ),
      ]),
    );
  }
}
