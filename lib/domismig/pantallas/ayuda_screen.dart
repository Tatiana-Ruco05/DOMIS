import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'chat_screen.dart';

/// Ayuda y soporte: "¿Necesitas ayuda? Contáctanos" con el botón para
/// escribirle a la central y la opción de llamarla.
class AyudaScreen extends StatelessWidget {
  const AyudaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: barraDomi(context, 'Ayuda y soporte'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 48, 24, 24), children: [
          const Icon(Icons.headset_mic_outlined, size: 84, color: ColoresDomi.tinta),
          const SizedBox(height: 18),
          const Text('¿Necesitas ayuda?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
          const SizedBox(height: 4),
          const Text('Contáctanos', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: ColoresDomi.tinta2)),
          const SizedBox(height: 32),
          SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatScreen())),
              style: FilledButton.styleFrom(
                backgroundColor: ColoresDomi.marca,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              child: const Text('Enviar mensaje'),
            ),
          ),
          const SizedBox(height: 12),
          BotonContorno(
            texto: 'Llamar a la central',
            icono: Icons.phone_outlined,
            alto: 54,
            onPressed: () => llamar(context, DemoDatos.telefonoCentral),
          ),
        ]),
      ),
    );
  }
}
