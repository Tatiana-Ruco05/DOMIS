import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';

/// Chat con la central.
///
/// ETAPA DE DISEÑO: las respuestas son automáticas y de prueba. En la etapa
/// real los mensajes van al servidor y responde una persona de la central.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.borrador = ''});

  final String borrador;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _e = EstadoDomi.i;
  late final _texto = TextEditingController(text: widget.borrador);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _e.addListener(_alFinal);
  }

  @override
  void dispose() {
    _e.removeListener(_alFinal);
    _texto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _alFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _enviar() {
    _e.enviarMensaje(_texto.text);
    _texto.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Chat con la central'),
      body: Column(children: [
        if (kModoDemo && widget.borrador.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text('Chat de prueba. El reporte se queda en esta app.'),
          ),
        Expanded(
          child: ListenableBuilder(
            listenable: _e,
            builder: (context, _) => ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              itemCount: _e.chat.length,
              itemBuilder: (_, i) => _Burbuja(_e.chat[i]),
            ),
          ),
        ),
        Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(12, 8, 8, 8 + MediaQuery.paddingOf(context).bottom),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _texto,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _enviar(),
                decoration: InputDecoration(
                  hintText: 'Escribe un mensaje',
                  filled: true,
                  fillColor: ColoresDomi.fondo2,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: 'Enviar',
              onPressed: _enviar,
              style: IconButton.styleFrom(backgroundColor: ColoresDomi.marca, foregroundColor: Colors.white),
              icon: const Icon(Icons.send),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Burbuja extends StatelessWidget {
  final MensajeChat m;
  const _Burbuja(this.m);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: m.mio ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: m.mio ? ColoresDomi.marca : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(m.mio ? 18 : 4),
              bottomRight: Radius.circular(m.mio ? 4 : 18),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(m.texto, style: TextStyle(fontSize: 15, color: m.mio ? Colors.white : ColoresDomi.tinta)),
            ),
            const SizedBox(height: 2),
            Text(hora(m.en),
                style: TextStyle(fontSize: 11, color: m.mio ? Colors.white.withValues(alpha: 0.8) : ColoresDomi.gris)),
          ]),
        ),
      ),
    );
  }
}
