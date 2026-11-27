import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/api/chat_service.dart';
import '../../services/api_client.dart';
import '../../services/socket_service_client.dart';
import '../../widgets/error_carga.dart';
import '../conductor/support_screen.dart' show ConversacionChatScreen;
import '../shared/ui_compartida.dart';

/// Sección "Gerencia" del Soporte del cliente: conversaciones que moderación o
/// gerencia abre con él. El servidor no distingue quién la abrió (`moderador`
/// trae solo el nombre), así que se listan todas las suyas.
class SeccionGerencia extends StatefulWidget {
  const SeccionGerencia({super.key});

  @override
  State<SeccionGerencia> createState() => _SeccionGerenciaState();
}

class _SeccionGerenciaState extends State<SeccionGerencia> {
  List<Map<String, dynamic>> _conversaciones = [];
  bool _loading = true;
  String? _error;
  StreamSubscription<Map<String, dynamic>>? _socketSub;

  @override
  void initState() {
    super.initState();
    if (ApiClient.instance.token != null) {
      _socketSub = SocketServiceClient.instance.onConversationMessage.listen((_) => _fetch(quiet: true));
      _fetch();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool quiet = false}) async {
    if (!quiet) setState(() { _loading = true; _error = null; });
    try {
      final lista = await ChatService.getConversations();
      if (mounted) setState(() { _conversaciones = lista; _loading = false; _error = null; });
    } catch (e) {
      if (mounted && !quiet) setState(() { _loading = false; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Gerencia', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
        const Text('Temporal · esta opción está pendiente de validación',
            style: TextStyle(fontSize: 11, color: ColoresApp.textoSecundario)),
        const SizedBox(height: 10),
        ..._contenido(),
      ],
    );
  }

  List<Widget> _contenido() {
    if (_loading) {
      return const [Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))];
    }
    if (_error != null) {
      return [ErrorCarga(titulo: 'No se pudieron cargar los mensajes', detalle: _error, onReintentar: _fetch)];
    }
    if (_conversaciones.isEmpty) {
      return const [
        TarjetaBlanca(
          child: Column(
            children: [
              Icon(Icons.support_agent, size: 36, color: ColoresApp.chevron),
              SizedBox(height: 8),
              Text('Cuando gerencia necesite hablar contigo, verás el mensaje aquí.',
                  style: TextStyle(fontSize: 14, color: ColoresApp.textoSecundario), textAlign: TextAlign.center),
            ],
          ),
        ),
      ];
    }
    return [for (final c in _conversaciones) Padding(padding: const EdgeInsets.only(bottom: 10), child: _tile(c))];
  }

  Widget _tile(Map<String, dynamic> c) {
    final nombre = (c['moderador'] as String?) ?? 'Gerencia';
    final noLeidos = (c['noLeidos'] as num?)?.toInt() ?? 0;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: ColoresApp.borde)),
      child: ListTile(
        key: Key('gerencia_conv_${c['id']}'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: const Icon(Icons.chat_bubble_outline, color: ColoresApp.azul),
        title: Text(nombre, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
        subtitle: Text((c['ultimoMensaje'] as String?) ?? 'Toca para abrir la conversación',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario)),
        trailing: noLeidos > 0
            ? Text('$noLeidos', style: const TextStyle(color: ColoresApp.azul, fontWeight: FontWeight.w700))
            : const Icon(Icons.chevron_right, color: ColoresApp.chevron),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ConversacionChatScreen(conversacionId: c['id'], titulo: nombre)),
          );
          if (mounted) _fetch(quiet: true);
        },
      ),
    );
  }
}
