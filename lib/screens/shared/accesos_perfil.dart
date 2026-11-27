import 'package:flutter/material.dart';
import '../../contracts/validacion_usuario.dart';
import '../../services/api_client.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../user/auth_estilos.dart';
import '../user/registro/registro_cliente.dart';
import 'ui_compartida.dart' show ColoresApp, DialogoApp;

/// "Acerca de nosotros", compartido por Ajustes del cliente y los dos perfiles.
void mostrarAcercaDe(BuildContext context) {
  showAboutDialog(
    context: context,
    applicationName: 'Central GV',
    applicationVersion: '1.0.0',
    applicationIcon: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: ColoresApp.azul, borderRadius: BorderRadius.circular(12)),
      child: const Icon(Icons.local_shipping_rounded, color: Colors.white),
    ),
    children: const [Text('Domicilios con repartidores verificados.')],
  );
}

/// PUT /api/users/profile con solo el contacto de emergencia (lo usan el
/// diálogo rápido y la tarjeta de Nuevo envío).
Future<void> guardarContactoEmergencia(String nombre, String telefono) =>
    ApiClient.instance.updateProfile(cuerpoActualizacionPerfil(
      nombre: '',
      apellido: '',
      telefono: '',
      contactoNombre: nombre,
      contactoTelefono: telefono,
    ));

/// Diálogo rápido del contacto de emergencia (mismo PUT /api/users/profile que
/// "Editar perfil"). [perfil] trae los valores actuales; [obligatorio] exige
/// nombre y teléfono (conductor). Devuelve true si se guardó.
Future<bool> mostrarDialogoEmergencia(BuildContext context, Map<String, dynamic>? perfil, {required bool obligatorio}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DialogoEmergencia(perfil: perfil, obligatorio: obligatorio),
  );
  if (ok == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contacto de emergencia actualizado')));
  }
  return ok == true;
}

class _DialogoEmergencia extends StatefulWidget {
  final Map<String, dynamic>? perfil;
  final bool obligatorio;
  const _DialogoEmergencia({required this.perfil, required this.obligatorio});

  @override
  State<_DialogoEmergencia> createState() => _DialogoEmergenciaState();
}

class _DialogoEmergenciaState extends State<_DialogoEmergencia> {
  late final _nombre = TextEditingController(text: widget.perfil?['contactoEmergenciaNombre'] as String? ?? '');
  late final _telefono = TextEditingController(text: widget.perfil?['contactoEmergenciaTelefono'] as String? ?? '');
  String? _error;
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _telefono.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final nombre = _nombre.text.trim();
    final telefono = _telefono.text.trim();
    if (widget.obligatorio && nombre.isEmpty) {
      setState(() => _error = 'El nombre del contacto es obligatorio');
      return;
    }
    final errTel = validarTelefono(telefono, opcional: !widget.obligatorio);
    if (errTel != null) {
      setState(() => _error = errTel);
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await guardarContactoEmergencia(nombre, telefono);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() {
        _guardando = false;
        _error = e.message;
      });
    } catch (e) {
      setState(() {
        _guardando = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_guardando,
      child: DialogoApp(
        desplazable: true,
        icono: Icons.emergency_outlined,
        titulo: 'Número de emergencia',
        cuerpo: widget.obligatorio
            ? 'Lo llamamos si activas el SOS durante un pedido. Es obligatorio.'
            : 'Opcional. Lo llamamos solo si activas el SOS.',
        contenido: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('campo_emergencia_nombre'),
              controller: _nombre,
              enabled: !_guardando,
              textCapitalization: TextCapitalization.words,
              decoration: decoracionCampoAuth(label: 'Nombre del contacto', icono: Icons.person_outline),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('campo_emergencia_telefono'),
              controller: _telefono,
              enabled: !_guardando,
              keyboardType: TextInputType.phone,
              decoration: decoracionCampoAuth(label: 'Teléfono del contacto', icono: Icons.phone_outlined),
            ),
            if (_error != null) ...[const SizedBox(height: 8), AvisoErrorAuth(mensaje: _error!)],
          ],
        ),
        textoPrincipal: 'Guardar',
        cargando: _guardando,
        onPrincipal: _guardar,
        textoSecundario: 'Cancelar',
        onSecundario: () => Navigator.pop(context, false),
      ),
    );
  }
}

const String codigoSinContactoEmergencia = 'SIN_CONTACTO_EMERGENCIA';

bool esSinContactoEmergencia(Object e) => e is ApiException && e.code == codigoSinContactoEmergencia;

/// Aviso cuando el servidor responde 422 SIN_CONTACTO_EMERGENCIA (conectarse
/// como conductor o pedir un envío como cliente). Su botón abre el diálogo
/// obligatorio del contacto; devuelve true si quedó guardado.
Future<bool> avisarSinContactoEmergencia(BuildContext context) async {
  final agregar = await showDialog<bool>(
    context: context,
    builder: (ctx) => DialogoApp(
      icono: Icons.emergency_outlined,
      titulo: 'Agrega tu contacto de emergencia',
      cuerpo: 'Lo necesitamos para poder avisarle si activas el SOS. Agrégalo y vuelve a intentarlo.',
      textoPrincipal: 'Agregar contacto',
      onPrincipal: () => Navigator.pop(ctx, true),
      textoSecundario: 'Ahora no',
    ),
  );
  if (agregar != true || !context.mounted) return false;
  Map<String, dynamic>? perfil;
  try {
    perfil = await ApiClient.instance.getProfile();
  } catch (_) {}
  if (!context.mounted) return false;
  return mostrarDialogoEmergencia(context, perfil, obligatorio: true);
}

const String codigoFotoRequerida = 'FOTO_REQUERIDA';

bool esFotoRequerida(Object e) => e is ApiException && e.code == codigoFotoRequerida;

/// Aviso cuando el servidor responde 403 FOTO_REQUERIDA al pedir un envío
/// (cliente sin foto). Su botón abre el paso de la foto del registro.
Future<void> avisarFotoRequerida(BuildContext context) async {
  final subir = await showDialog<bool>(
    context: context,
    builder: (ctx) => DialogoApp(
      icono: Icons.account_circle_outlined,
      titulo: 'Sube una foto tuya',
      cuerpo: 'Tu foto valida tu cuenta y le da confianza al repartidor. Súbela y vuelve a intentarlo.',
      textoPrincipal: 'Subir foto',
      onPrincipal: () => Navigator.pop(ctx, true),
      textoSecundario: 'Ahora no',
    ),
  );
  if (subir != true || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute(builder: (_) => const RegistroClienteScreen.completar()));
}
