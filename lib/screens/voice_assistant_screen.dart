import 'dart:async';

import 'package:flutter/material.dart';

import '../models/order_model.dart';
import '../services/api_service.dart';
import '../services/voice_assistant_service.dart';
import 'bug_report_screen.dart';
import 'order_detail_screen.dart';

class VoiceAssistantScreen extends StatefulWidget {
  const VoiceAssistantScreen({super.key});

  @override
  State<VoiceAssistantScreen> createState() => _VoiceAssistantScreenState();
}

class _VoiceAssistantScreenState extends State<VoiceAssistantScreen>
    with SingleTickerProviderStateMixin {
  static const Color navy = Color(0xFF213A81);
  static const Color pink = Color(0xFFBA4078);
  static const Color sky = Color(0xFFB7E7FC);
  static const Color background = Color(0xFF081329);

  late final AnimationController _pulseController;
  bool _listening = false;
  bool _working = false;
  bool _autoResume = true;
  String _transcript = '';
  String _response = 'Puedo ayudarte con tus pedidos y entregas de Lulistrack.';
  String _status = 'Asistente listo';

  VoiceAssistantService get _voice => VoiceAssistantService.instance;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startListening());
  }

  Future<void> _startListening() async {
    if (!mounted || _working || _listening) return;
    _autoResume = true;
    setState(() {
      _status = 'Te escucho';
      _transcript = '';
    });
    final started = await _voice.startListening(
      onCommand: _handleCommand,
      onSessionChanged: (active) {
        if (!mounted) return;
        setState(() {
          _listening = active;
          if (!active && !_working) _status = 'Micrófono en pausa';
        });
      },
      onTranscriptChanged: (value) {
        if (!mounted) return;
        setState(() => _transcript = value);
      },
    );
    if (!mounted) return;
    if (!started) {
      setState(() {
        _listening = false;
        _status = 'No se pudo activar el micrófono';
        _response = 'Revisa el permiso del micrófono y que Experiencia inmersiva esté activada en tu perfil.';
      });
    }
  }

  Future<void> _answer(String message, {bool listenAgain = true}) async {
    if (!mounted) return;
    setState(() {
      _response = message;
      _working = true;
      _listening = false;
      _status = 'Respondiendo';
    });
    await _voice.speak(message);
    if (!mounted) return;
    setState(() {
      _working = false;
      _status = listenAgain ? 'Puedes preguntarme algo más' : 'Acción completada';
    });
    if (listenAgain && mounted && _autoResume) {
      _voice.resumeListeningAfterCommand();
    }
  }

  Future<void> _handleCommand(String command) async {
    if (!mounted) return;
    final normalized = command
        .toLowerCase()
        .replaceAll(RegExp(r'[¿?¡!,.;:]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    setState(() {
      _transcript = command;
      _working = true;
      _status = 'Consultando Lulistrack';
    });

    try {
      if (_isCountQuery(normalized) || _isOrdersQuery(normalized)) {
        final results = await Future.wait([
          ApiService.getActiveOrders(),
          ApiService.getAvailableOrders(),
        ]);
        final message = 'Tienes ${results[0].length} pedidos activos y ${results[1].length} pedidos disponibles.';
        await _answer(message);
        return;
      }

      if (_isNextOrderQuery(normalized)) {
        final orders = await ApiService.getActiveOrders();
        if (orders.isEmpty) {
          await _answer('No tienes pedidos activos asignados en este momento.');
          return;
        }
        final order = orders.first;
        await _answer('Tu siguiente pedido es ${order.trackingNumber}, para ${order.clientName}. Voy a mostrarte sus detalles.', listenAgain: false);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrderDetailScreen(orderData: _orderToMap(order))),
        );
        if (mounted) _voice.resumeListeningAfterCommand();
        return;
      }

      if (_isRepeatQuery(normalized)) {
        final orders = await ApiService.getActiveOrders();
        if (orders.isEmpty) {
          await _answer('No hay pedidos activos cuya información pueda repetir.');
        } else {
          final order = orders.first;
          await _answer('El pedido ${order.trackingNumber} es para ${order.clientName}. Dirección: ${order.address}. Colonia: ${order.colony}.');
        }
        return;
      }

      if (_isIncidentQuery(normalized)) {
        await _answer('Voy a abrir el formulario para reportar una incidencia técnica.', listenAgain: false);
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const BugReportScreen()));
        if (mounted) _voice.resumeListeningAfterCommand();
        return;
      }

      if (normalized.contains('ayuda') || normalized.contains('que puedes hacer') || normalized.contains('qué puedes hacer')) {
        await _answer('Puedo consultar cuántos pedidos tienes, mostrar tus pedidos activos, decirte la información del siguiente pedido o abrir un reporte de incidencia.');
        return;
      }

      await _answer('Esa solicitud todavía no está disponible en Lulistrack. Puedo consultar tus pedidos, mostrar el siguiente pedido o abrir un reporte de incidencia.');
    } catch (_) {
      await _answer('No pude obtener los datos de Lulistrack. Comprueba tu conexión e inténtalo nuevamente.');
    }
  }

  bool _isCountQuery(String text) =>
      text.contains('cuantos') || text.contains('cuántos') ||
      text.contains('cuantas') || text.contains('cuántas') ||
      text.contains('cantidad de pedidos') || text.contains('numero de pedidos') ||
      text.contains('número de pedidos');

  bool _isOrdersQuery(String text) =>
      text == 'mis pedidos' || text.contains('mis pedidos') ||
      text.contains('pedidos tengo') || text.contains('pedidos hay');

  bool _isNextOrderQuery(String text) =>
      text.contains('siguiente pedido') || text.contains('primer pedido') ||
      text.contains('abrir pedido') || text.contains('ver pedido') ||
      text.contains('mostrar pedido') || text.contains('pedido activo');

  bool _isRepeatQuery(String text) =>
      text.contains('repetir') || text.contains('repite') || text.contains('informacion') || text.contains('información') || text.contains('detalles del pedido') ||
      text.contains('informacion del pedido') || text.contains('información del pedido');

  bool _isIncidentQuery(String text) =>
      text.contains('incidencia') || text.contains('reportar un error') ||
      text.contains('problema tecnico') || text.contains('problema técnico');

  Map<String, dynamic> _orderToMap(OrderModel order) => {
        'id': order.id,
        'tracking_number': order.trackingNumber,
        'client_name': order.clientName,
        'address': order.address,
        'colony': order.colony,
        'estimated_time': order.estimatedTime,
        'status': order.status,
        'latitude': order.latitude,
        'longitude': order.longitude,
        'subtotal_amount': order.subtotalAmount,
        'commission_amount': order.commissionAmount,
        'amount_to_collect': order.amountToCollect,
        'payment_method': order.paymentMethod,
        'payment_status': order.paymentStatus,
      };

  Future<void> _stop() async {
    _autoResume = false;
    await _voice.stopListening();
    if (!mounted) return;
    setState(() {
      _listening = false;
      _working = false;
      _status = 'Asistente detenido';
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    unawaited(_voice.stopListening());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _listening || _working;
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Asistente Lulistrack', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Cerrar asistente',
            onPressed: () async {
              await _stop();
              if (mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        final scale = active ? 1 + (_pulseController.value * 0.10) : 1.0;
                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 190,
                            height: 190,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  sky.withOpacity(active ? 0.28 : 0.15),
                                  navy.withOpacity(0.20),
                                  background,
                                ],
                              ),
                              border: Border.all(color: sky.withOpacity(active ? 0.65 : 0.25), width: 1.5),
                              boxShadow: [
                                BoxShadow(color: (active ? sky : pink).withOpacity(0.18), blurRadius: 42, spreadRadius: 8),
                              ],
                            ),
                            child: Center(
                              child: Container(
                                width: 112,
                                height: 112,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFF4C76D8), Color(0xFF213A81), Color(0xFF172653)],
                                  ),
                                  boxShadow: [BoxShadow(color: sky.withOpacity(0.22), blurRadius: 25)],
                                ),
                                child: Icon(
                                  _working ? Icons.auto_awesome_rounded : Icons.graphic_eq_rounded,
                                  color: Colors.white,
                                  size: 48,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    Text(_status, style: const TextStyle(color: sky, fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    const Text(
                      'Tu asistente para pedidos y entregas',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 28),
                    _messagePanel(
                      label: 'TE ESCUCHÉ',
                      text: _transcript.isEmpty ? 'Tu mensaje aparecerá aquí.' : '“$_transcript”',
                      icon: Icons.mic_none_rounded,
                    ),
                    const SizedBox(height: 12),
                    _messagePanel(
                      label: 'LULISTRACK',
                      text: _response,
                      icon: Icons.chat_bubble_outline_rounded,
                    ),
                    const SizedBox(height: 22),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('PRUEBA DECIR', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _suggestion('¿Cuántos pedidos tengo?'),
                        _suggestion('Muéstrame el siguiente pedido'),
                        _suggestion('Repite la información'),
                        _suggestion('Reportar incidencia'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 22),
              decoration: BoxDecoration(
                color: const Color(0xFF101F3C),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _working ? null : _startListening,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withOpacity(0.25)), padding: const EdgeInsets.symmetric(vertical: 14)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _listening || _working ? _stop : _startListening,
                      icon: Icon(_listening || _working ? Icons.stop_rounded : Icons.mic_rounded),
                      label: Text(_listening || _working ? 'Detener' : 'Hablar'),
                      style: FilledButton.styleFrom(backgroundColor: pink, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messagePanel({required String label, required String text, required IconData icon}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.09)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: sky, size: 19),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.bold)),
                const SizedBox(height: 7),
                Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _suggestion(String value) => ActionChip(
        label: Text(value, style: const TextStyle(color: Colors.white, fontSize: 11)),
        backgroundColor: navy.withOpacity(0.48),
        side: BorderSide(color: sky.withOpacity(0.20)),
        onPressed: _working ? null : () => _handleCommand(value),
      );
}
