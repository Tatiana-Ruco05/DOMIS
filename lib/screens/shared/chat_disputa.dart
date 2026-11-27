import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api/chat_service.dart';
import '../../services/api/http_client.dart';
import '../../services/socket_service_client.dart';
import '../conductor/support_screen.dart' show ConversacionChatScreen;
import 'ui_compartida.dart';

/// Chat de soporte de una disputa (plan 2.3). El servidor crea la conversación
/// soporte↔usuario al abrir la disputa (`disputaId`); aquí solo se busca en
/// `GET /api/conversations` y se abre. Cerrada por soporte → se pide calificar
/// (1-5) una sola vez. Si no hay conversación todavía, no ocupa espacio.
class BotonChatDisputa extends StatefulWidget {
  final dynamic disputaId;
  final dynamic viajeId;

  const BotonChatDisputa({super.key, this.disputaId, this.viajeId});

  @override
  State<BotonChatDisputa> createState() => _BotonChatDisputaState();
}

class _BotonChatDisputaState extends State<BotonChatDisputa> {
  Map<String, dynamic>? _conv;
  StreamSubscription<Map<String, dynamic>>? _sub;

  @override
  void initState() {
    super.initState();
    _cargar();
    _sub = SocketServiceClient.instance.onConversationMessage.listen((_) => _cargar());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final lista = await ChatService.getConversations();
      final d = widget.disputaId?.toString();
      final v = widget.viajeId?.toString();
      final conv = lista.cast<Map<String, dynamic>?>().firstWhere(
            (c) => (d != null && c?['disputaId']?.toString() == d) ||
                (d == null && v != null && c?['disputaId'] != null && c?['viaje']?['id']?.toString() == v),
            orElse: () => null,
          );
      if (mounted) setState(() => _conv = conv);
    } catch (_) {/* sin red: el botón no aparece */}
  }

  Future<void> _abrir() async {
    final c = _conv!;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConversacionChatScreen(
          conversacionId: c['id'],
          cerrada: c['estado'] == 'cerrada',
          resumenCierre: c['resumenCierre']?.toString(),
          titulo: (c['moderador'] as String?)?.trim().isNotEmpty == true ? c['moderador'] as String : 'Soporte',
        ),
      ),
    );
    _cargar();
  }

  Future<void> _calificar() async {
    await calificarSoporte(context, _conv!['id']);
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final c = _conv;
    if (c == null) return const SizedBox.shrink();
    final cerrada = c['estado'] == 'cerrada';
    final calif = c['calificacion'] as Map<String, dynamic>?;
    final noLeidos = (c['noLeidos'] as num?)?.toInt() ?? 0;
    final Widget hijo;
    if (!cerrada) {
      hijo = BotonSecundario(
        key: const Key('chat_disputa_hablar'),
        texto: noLeidos > 0 ? 'Hablar con soporte ($noLeidos)' : 'Hablar con soporte',
        icono: Icons.support_agent,
        onPressed: _abrir,
      );
    } else if (calif == null) {
      hijo = BotonSecundario(
        key: const Key('chat_disputa_calificar'),
        texto: 'Calificar la atención de soporte',
        icono: Icons.star_outline,
        onPressed: _calificar,
      );
    } else {
      hijo = TextButton.icon(
        key: const Key('chat_disputa_cerrada'),
        onPressed: _abrir,
        icon: const Icon(Icons.check_circle_outline, size: 18, color: ColoresApp.textoSecundario),
        label: Text(
          'Caso cerrado por soporte · Calificaste ${calif['estrellas']} de 5',
          style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario),
        ),
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: hijo);
  }
}

/// Pide 1-5 estrellas y las envía. Devuelve true si ya quedó calificada
/// (incluido 409 YA_CALIFICADA). Con 403 (no es el atendido) no hay nada que ofrecer.
Future<bool> calificarSoporte(BuildContext context, dynamic conversacionId) async {
  final res = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => const _DialogoCalificarSoporte(),
  );
  if (res == null || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await HttpClient.post('/api/conversations/$conversacionId/calificacion', body: res, auth: true);
    messenger.showSnackBar(const SnackBar(content: Text('Gracias por calificar a soporte')));
    return true;
  } on ApiException catch (e) {
    if (e.statusCode == 409 && e.code == 'YA_CALIFICADA') return true;
    final msg = e.code == 'CONVERSACION_ABIERTA'
        ? 'El caso sigue abierto: podrás calificar cuando soporte lo cierre.'
        : e.statusCode == 403
            ? 'Solo quien fue atendido puede calificar.'
            : e.statusCode == 422
                ? 'Elige de 1 a 5 estrellas.'
                : e.message;
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('No se pudo enviar la calificación')));
  }
  return false;
}

/// Burbuja flotante del inicio: aparece mientras exista una conversación de
/// disputa abierta (`GET /api/conversations` con `disputaId` y estado != cerrada)
/// y abre ese chat. Insignia con `noLeidos` si el servidor lo manda.
class BurbujaChatDisputa extends StatefulWidget {
  const BurbujaChatDisputa({super.key});

  @override
  State<BurbujaChatDisputa> createState() => _BurbujaChatDisputaState();
}

class _BurbujaChatDisputaState extends State<BurbujaChatDisputa> {
  Map<String, dynamic>? _conv;
  final _subs = <StreamSubscription<dynamic>>[];

  @override
  void initState() {
    super.initState();
    _cargar();
    final s = SocketServiceClient.instance;
    _subs.add(s.onConversationMessage.listen((_) => _cargar()));
    _subs.add(s.onConversationClosed.listen((_) => _cargar()));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final lista = await ChatService.getConversations();
      final conv = lista.cast<Map<String, dynamic>?>().firstWhere(
            (c) => c?['disputaId'] != null && c?['estado'] != 'cerrada',
            orElse: () => null,
          );
      if (mounted) setState(() => _conv = conv);
    } catch (_) {/* sin red: sin burbuja */}
  }

  @override
  Widget build(BuildContext context) {
    final c = _conv;
    if (c == null) return const SizedBox.shrink();
    final noLeidos = (c['noLeidos'] as num?)?.toInt() ?? 0;
    return Badge(
      isLabelVisible: noLeidos > 0,
      label: Text('$noLeidos'),
      child: FloatingActionButton.small(
        key: const Key('burbuja_chat_disputa'),
        heroTag: 'burbuja_chat_disputa',
        tooltip: 'Chat de la disputa',
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ConversacionChatScreen(
                conversacionId: c['id'],
                titulo: (c['moderador'] as String?)?.trim().isNotEmpty == true ? c['moderador'] as String : 'Soporte',
              ),
            ),
          );
          _cargar();
        },
        child: const Icon(Icons.support_agent),
      ),
    );
  }
}

class _DialogoCalificarSoporte extends StatefulWidget {
  const _DialogoCalificarSoporte();

  @override
  State<_DialogoCalificarSoporte> createState() => _DialogoCalificarSoporteState();
}

class _DialogoCalificarSoporteState extends State<_DialogoCalificarSoporte> {
  int _estrellas = 0;
  final _comentario = TextEditingController();

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿Cómo te atendió soporte?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => IconButton(
                key: Key('estrella_soporte_${i + 1}'),
                onPressed: () => setState(() => _estrellas = i + 1),
                icon: Icon(i < _estrellas ? Icons.star : Icons.star_border, color: const Color(0xFFF59E0B), size: 32),
              ),
            ),
          ),
          TextField(
            controller: _comentario,
            maxLength: 300,
            maxLines: 2,
            decoration: const InputDecoration(hintText: 'Comentario (opcional)'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ahora no')),
        FilledButton(
          onPressed: _estrellas == 0
              ? null
              : () => Navigator.pop(context, {
                    'estrellas': _estrellas,
                    if (_comentario.text.trim().isNotEmpty) 'comentario': _comentario.text.trim(),
                  }),
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}
