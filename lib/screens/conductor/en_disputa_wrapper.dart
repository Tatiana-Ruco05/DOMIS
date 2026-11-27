import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../../services/api/dispute_service.dart' show disputaIdDe, DisputaSinIdException;
import '../../services/socket_service_client.dart';
import 'en_disputa_screen.dart';
import 'mi_version_screen.dart';
import 'disputa_en_revision_screen.dart';
import 'resolucion_screen.dart';
import 'support_screen.dart';

class EnDisputaWrapper extends StatefulWidget {
  final dynamic tripId;
  final dynamic disputeId;
  final String? origen;
  final String? destino;
  final bool inicialResuelta;

  const EnDisputaWrapper({
    super.key,
    required this.tripId,
    required this.disputeId,
    this.origen,
    this.destino,
    this.inicialResuelta = false,
  });

  @override
  State<EnDisputaWrapper> createState() => _EnDisputaWrapperState();
}

class _EnDisputaWrapperState extends State<EnDisputaWrapper> {
  StreamSubscription<Map<String, dynamic>>? _updatedSub;
  StreamSubscription<Map<String, dynamic>>? _resolvedSub;
  bool _enviando = false;
  dynamic _disputeId;

  @override
  void initState() {
    super.initState();
    _updatedSub = SocketServiceClient.instance.onDisputeUpdated.listen(_onUpdated);
    _resolvedSub = SocketServiceClient.instance.onDisputeResolved.listen(_onResolved);
    if (widget.inicialResuelta) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchAndShowResolucion());
    }
  }

  void _onUpdated(Map<String, dynamic> data) {
    final id = data['id']?.toString();
    if (id != (_disputeId ?? widget.disputeId)?.toString()) return;
    final estado = data['estado'] as String?;
    if (estado == 'en_revision') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DisputaEnRevisionScreen(
              origen: widget.origen ?? '',
              destino: widget.destino ?? '',
              disputaId: _disputeId ?? widget.disputeId,
              viajeId: widget.tripId,
            ),
          ),
        );
      });
    }
  }

  void _onResolved(Map<String, dynamic> data) {
    final id = data['id']?.toString();
    if (id != (_disputeId ?? widget.disputeId)?.toString()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetchAndShowResolucion();
    });
  }

  /// Si el id no llegó, se busca por el viaje.
  Future<dynamic> _resolverId() async {
    if (_disputeId != null) return _disputeId;
    try {
      _disputeId = disputaIdDe(await ApiClient.instance.getDisputaDeViaje(widget.tripId));
    } catch (_) {}
    return _disputeId;
  }

  Future<void> _fetchAndShowResolucion() async {
    Map<String, dynamic> disputa = const {};
    try {
      disputa = await ApiClient.instance.getDispute(await _resolverId());
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ResolucionScreen(
          disputa: disputa,
          onVolverInicio: () => Navigator.popUntil(context, (r) => r.isFirst),
        ),
      ),
    );
  }

  void _enviarMiVersion() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MiVersionScreen(
          onSubmit: (descripcion) async {
            if (_enviando) return;
            _enviando = true;
            try {
              await ApiClient.instance.submitVersion(await _resolverId(), descripcion);
              if (mounted) {
                Navigator.pop(context);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DisputaEnRevisionScreen(
                      origen: widget.origen ?? '',
                      destino: widget.destino ?? '',
                      disputaId: _disputeId ?? widget.disputeId,
                      viajeId: widget.tripId,
                    ),
                  ),
                );
              }
            } on DisputaSinIdException {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('No pudimos ubicar tu disputa. Tu texto sigue aquí; escríbenos a soporte.'),
                  action: SnackBarAction(
                    label: 'Soporte',
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen())),
                  ),
                ),
              );
            } on ApiException catch (e) {
              if (!mounted) return;
              // 422: la disputa ya fue resuelta; se muestra la resolución.
              if (e.statusCode == 422 && e.message.contains('resuelta')) {
                Navigator.pop(context);
                _fetchAndShowResolucion();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: const Text('No se pudo enviar tu versión. Intenta de nuevo; tu texto sigue aquí.')),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: const Text('No se pudo enviar tu versión. Intenta de nuevo; tu texto sigue aquí.')),
                );
              }
            } finally {
              _enviando = false;
            }
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _updatedSub?.cancel();
    _resolvedSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EnDisputaScreen(
      onEnviarMiVersion: _enviarMiVersion,
      disputaId: _disputeId ?? widget.disputeId,
      viajeId: widget.tripId,
    );
  }
}
