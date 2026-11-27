import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/notificacion_local.dart';
import '../../services/socket_service_client.dart';
import '../../widgets/error_carga.dart';
import '../../core/formato_hora.dart';
import '../shared/chat_disputa.dart' show calificarSoporte;
import '../shared/puntos_escribiendo.dart';
import '../../services/api/http_client.dart' show ApiException;

class ChatThreadScreen extends StatefulWidget {
  final String titulo;
  final String subtitulo;
  final String threadId;
  final String idField;
  final Future<List<Map<String, dynamic>>> Function() fetchMensajes;
  final Future<Map<String, dynamic>> Function(String texto) enviarMensaje;
  final Stream<Map<String, dynamic>> mensajesSocket;
  /// Chat cerrado (p. ej. disputa cerrada por soporte): el campo se reemplaza por un aviso.
  final bool cerradaInicial;
  final String? resumenCierreInicial;
  /// Eventos `conversation:closed`; por defecto el del socket (solo se usa con `conversacionId`).
  final Stream<Map<String, dynamic>>? cierreSocket;

  const ChatThreadScreen({
    this.cerradaInicial = false,
    this.resumenCierreInicial,
    this.cierreSocket,
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.threadId,
    required this.idField,
    required this.fetchMensajes,
    required this.enviarMensaje,
    required this.mensajesSocket,
  });

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  String? _errorCarga;
  StreamSubscription<Map<String, dynamic>>? _socketSub;
  StreamSubscription<bool>? _connectionSub;
  StreamSubscription<Map<String, dynamic>>? _cierreSub;
  bool _calificada = false;
  late bool _cerrada = widget.cerradaInicial;
  late String? _resumenCierre = widget.resumenCierreInicial;
  // Solo las conversaciones con moderación tienen "escribiendo" (el chat de emergencia no).
  EscribiendoChat? _esc;
  static final ValueNotifier<String?> _sinEscribir = ValueNotifier(null);

  static const Color _primaryDark = Color(0xFF1A3C6E);
  static const Color _textDark = Color(0xFF1A1A2E);
  static const Color _textGrey = Color(0xFF757575);
  static const Color _bgLight = Color(0xFFF5F7FA);
  static const Color _white = Colors.white;
  static const Color _bubbleSent = Color(0xFF1A3C6E);
  static const Color _bubbleReceived = Color(0xFFFFFFFF);

  String? get _me => ApiClient.instance.userId?.toString();

  @override
  void initState() {
    super.initState();
    NotificacionLocal.marcarChat(widget.idField, widget.threadId);
    if (widget.idField == 'conversacionId') {
      final id = int.tryParse(widget.threadId);
      if (id != null) _esc = EscribiendoChat(tipo: 'conversacion', id: id);
    }
    _socketSub = widget.mensajesSocket.listen(_onSocketMessage);
    if (widget.idField == 'conversacionId') {
      _cierreSub = (widget.cierreSocket ?? SocketServiceClient.instance.onConversationClosed).listen((d) {
        if (d['conversacionId']?.toString() != widget.threadId || !mounted) return;
        setState(() {
          _cerrada = true;
          _resumenCierre = d['resumenCierre']?.toString();
        });
      });
    }
    _connectionSub = SocketServiceClient.instance.onConnection.listen((connected) {
      if (connected && mounted) _fetchMensajes();
    });
    _fetchMensajes();
  }

  @override
  void dispose() {
    NotificacionLocal.soltarChat(widget.idField, widget.threadId);
    _messageController.dispose();
    _scrollCtrl.dispose();
    _socketSub?.cancel();
    _connectionSub?.cancel();
    _cierreSub?.cancel();
    _esc?.dispose();
    super.dispose();
  }

  Future<void> _fetchMensajes() async {
    try {
      final msgs = await widget.fetchMensajes();
      if (mounted) {
        setState(() {
          _messages = msgs;
          _loading = false;
          _errorCarga = null;
        });
      }
      _scrollDown();
    } catch (e) {
      if (mounted) setState(() { _loading = false; _errorCarga = mensajeDeError(e); });
    }
  }

  void _reintentar() {
    setState(() { _loading = true; _errorCarga = null; });
    _fetchMensajes();
  }

  void _onSocketMessage(Map<String, dynamic> data) {
    if (!mounted) return;
    if (data[widget.idField]?.toString() != widget.threadId) return;
    final msgId = data['id']?.toString();
    if (msgId != null && _messages.any((m) => m['id']?.toString() == msgId)) return;
    final remitente = data['remitente'] as Map<String, dynamic>?;
    if (remitente != null && remitente['id']?.toString() == _me) return;
    final texto = data['mensaje'] as String?;
    if (texto == null || texto.trim().isEmpty) return;
    _esc?.ocultar();
    setState(() {
      _messages.add({
        'id': msgId,
        'mensaje': texto,
        'remitente': remitente,
        'createdAt': data['createdAt'],
      });
    });
    _scrollDown();
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _messageController.clear();
    _esc?.alEnviar();

    final tempId = DateTime.now().millisecondsSinceEpoch.toString();
    setState(() {
      _messages.add({
        'id': tempId,
        'mensaje': text,
        'remitente': {'id': _me},
        'createdAt': DateTime.now().toIso8601String(),
        '_status': 'sending',
      });
    });
    _scrollDown();

    try {
      final saved = await widget.enviarMensaje(text);
      if (mounted) {
        setState(() {
          for (final m in _messages) {
            if (m['id'] == tempId) {
              m['id'] = saved['id']?.toString() ?? tempId;
              m['_status'] = 'sent';
            }
          }
        });
      }
    } catch (e) {
      if (mounted && e is ApiException && e.code == 'CONVERSACION_CERRADA') {
        setState(() {
          _messages.removeWhere((m) => m['id'] == tempId);
          _cerrada = true;
        });
        return;
      }
      if (mounted) {
        setState(() {
          for (final m in _messages) {
            if (m['id'] == tempId) m['_status'] = 'failed';
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar el mensaje: ${mensajeDeError(e)}')),
        );
      }
    }
  }

  bool _isMio(Map<String, dynamic> msg) {
    final remitente = msg['remitente'] as Map<String, dynamic>?;
    return remitente?['id']?.toString() == _me;
  }

  String _hora(dynamic ts) {
    final dt = DateTime.tryParse(ts?.toString() ?? '');
    if (dt == null) return '';
    return hora12(dt);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgLight,
      appBar: AppBar(
        backgroundColor: _white,
        foregroundColor: _textDark,
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text(widget.subtitulo, style: TextStyle(fontSize: 11, color: Colors.green.shade600)),
        ]),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty && _errorCarga != null
                    ? ErrorCarga(
                        titulo: 'No pudimos cargar los mensajes',
                        detalle: _errorCarga,
                        onReintentar: _reintentar,
                      )
                    : _messages.isEmpty
                    ? _buildEmpty()
                    : ValueListenableBuilder<String?>(
                        valueListenable: _esc?.quien ?? _sinEscribir,
                        builder: (_, quien, __) => ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          itemCount: _messages.length + (quien != null ? 1 : 0),
                          itemBuilder: (_, i) => i == _messages.length
                              ? PuntosEscribiendo(nombre: quien)
                              : _buildMessage(_messages[i]),
                        ),
                      ),
          ),
          _cerrada ? _buildCerrada() : _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.forum_outlined, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          const Text('No hay mensajes a\u00fan', style: TextStyle(fontSize: 15, color: Colors.black45)),
          const SizedBox(height: 4),
          Text('Soporte est\u00e1 disponible para ayudarte', style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
        ],
      ),
    );
  }

  Widget _buildMessage(Map<String, dynamic> msg) {
    final bool isSent = _isMio(msg);
    final status = msg['_status'] as String?;
    final texto = msg['mensaje'] as String? ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isSent ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isSent) ...[
            const CircleAvatar(
              radius: 14,
              backgroundColor: Color(0xFF1A3C6E),
              child: Icon(Icons.support_agent, size: 14, color: Colors.white),
            ),
            const SizedBox(width: 8),
          ],
          Column(
            crossAxisAlignment: isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 230),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isSent ? _bubbleSent : _bubbleReceived,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isSent ? 16 : 4),
                    bottomRight: Radius.circular(isSent ? 4 : 16),
                  ),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Text(
                  texto,
                  style: TextStyle(color: isSent ? _white : _textDark, fontSize: 14, height: 1.4),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_hora(msg['createdAt']), style: TextStyle(fontSize: 10, color: _textGrey)),
                  const SizedBox(width: 4),
                  if (isSent)
                    Icon(
                      status == 'failed'
                          ? Icons.error_outline
                          : status == 'sending'
                              ? Icons.access_time
                              : Icons.done,
                      size: 14,
                      color: status == 'failed'
                          ? Colors.red
                          : status == 'sending'
                              ? _textGrey
                              : _primaryDark,
                    ),
                ],
              ),
            ],
          ),
          if (isSent) const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildCerrada() {
    final resumen = _resumenCierre?.trim();
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('chat_cerrado_aviso'),
        width: double.infinity,
        color: _white,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('El chat de esta disputa está cerrado',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textDark)),
            if (resumen != null && resumen.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(resumen, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: _textGrey)),
            ],
            if (widget.idField == 'conversacionId' && !_calificada)
              TextButton.icon(
                key: const Key('chat_cerrado_calificar'),
                onPressed: () async {
                  final ok = await calificarSoporte(context, widget.threadId);
                  if (ok && mounted) setState(() => _calificada = true);
                },
                icon: const Icon(Icons.star_outline, size: 18),
                label: const Text('Calificar la atención de soporte'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    // Va en el body: el Scaffold ya lo encoge con el teclado (sumar
    // viewInsets aquí lo contaba dos veces). SafeArea: sin teclado respeta
    // la barra de navegación del teléfono.
    return SafeArea(
      top: false,
      child: Container(
        color: _white,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                decoration: BoxDecoration(color: _bgLight, borderRadius: BorderRadius.circular(24)),
                child: TextField(
                  controller: _messageController,
                  decoration: InputDecoration(
                    hintText: 'Escribe un mensaje...',
                    hintStyle: TextStyle(color: _textGrey, fontSize: 14),
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(fontSize: 14),
                  onChanged: (_) => _esc?.alEscribir(),
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  // Al abrir el teclado se baja al último mensaje.
                  onTap: () => Future.delayed(const Duration(milliseconds: 350), _scrollDown),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _sendMessage,
              child: Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(color: Color(0xFF4CAF50), shape: BoxShape.circle),
                child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}