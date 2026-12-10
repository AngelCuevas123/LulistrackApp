import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/order_model.dart';
import '../services/api_service.dart';
import '../services/voice_assistant_service.dart';
import '../services/wake_word_service.dart';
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
  final List<_VoiceMessage> _conversation = [];

  VoiceAssistantService get _voice => VoiceAssistantService.instance;

  @override
  void initState() {
    super.initState();
    unawaited(WakeWordService.instance.stop());
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startListening());
  }

  Future<void> _startListening() async {
    if (!mounted || _working || _listening) return;
    await WakeWordService.instance.stop();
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
      _conversation.add(_VoiceMessage(text: message, isUser: false));
      if (_conversation.length > 30) _conversation.removeAt(0);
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
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll(RegExp(r'[¿?¡!,.;:]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    setState(() {
      _transcript = command;
      _conversation.add(_VoiceMessage(text: command, isUser: true));
      if (_conversation.length > 30) _conversation.removeAt(0);
      _working = true;
      _status = 'Entendiendo tu petición';
    });

    try {
      final calculation = _tryCalculate(normalized);
      if (calculation != null) {
        await _answer('$calculation. También puedo ayudarte con tus pedidos y entregas.');
        return;
      }

      if (_isGreeting(normalized)) {
        final firstName = ApiService.currentDriver?.name.trim().split(' ').first;
        final greetingName = firstName == null || firstName.isEmpty ? '' : ' $firstName';
        await _answer('¡Hola$greetingName! Estoy listo para ayudarte con tus pedidos, rutas y entregas.');
        return;
      }

      if (_isHelpQuery(normalized)) {
        await _answer(
          'Puedo consultar tus pedidos asignados y disponibles, buscar un pedido por folio, '
          'decirte su estado, dirección y forma de pago, calcular el efectivo por cobrar '
          'y tus comisiones registradas, además de ayudarte con incidencias.',
        );
        return;
      }

      if (_isIncidentQuery(normalized)) {
        await _answer('Voy a abrir el formulario para reportar una incidencia técnica.', listenAgain: false);
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const BugReportScreen()));
        if (mounted) _voice.resumeListeningAfterCommand();
        return;
      }

      if (_isAvailableQuery(normalized)) {
        final available = await ApiService.getAvailableOrders();
        if (available.isEmpty) {
          await _answer('En este momento no hay pedidos disponibles para tomar.');
        } else {
          await _answer('Hay ${available.length} pedidos disponibles para tomar. Puedes pedirme que te muestre el siguiente para revisar sus detalles.');
        }
        return;
      }

      final activeOrders = await ApiService.getActiveOrders();

      if (_isCashCountQuery(normalized)) {
        final cashCount = activeOrders.where((order) => order.requiresCashCollection).length;
        await _answer(
          cashCount == 0
              ? 'No tienes pedidos activos que requieran cobrar efectivo.'
              : 'Tienes $cashCount pedidos activos que requieren cobro en efectivo.',
        );
        return;
      }

      if (_isPendingPaymentQuery(normalized)) {
        final pendingPayments = activeOrders.where((order) => order.isDigitalPaymentPending).length;
        await _answer(
          pendingPayments == 0
              ? 'No encuentro pagos digitales pendientes en tus pedidos asignados.'
              : 'Tienes $pendingPayments pedidos con pago digital pendiente de aprobación.',
        );
        return;
      }

      if (_isCashTotalQuery(normalized)) {
        final cashOrders = activeOrders.where((order) => order.requiresCashCollection).toList();
        final total = cashOrders.fold<double>(0, (sum, order) => sum + (order.amountToCollect ?? 0));
        if (cashOrders.isEmpty) {
          await _answer('No tienes pedidos activos que requieran cobrar efectivo.');
        } else {
          await _answer('Tienes ${cashOrders.length} pedidos que requieren cobro en efectivo. El total registrado para cobrar es ${_formatMoney(total)} pesos.');
        }
        return;
      }

      if (_isCommissionQuery(normalized)) {
        final commissionOrders = activeOrders.where((order) => order.commissionAmount != null).toList();
        final total = commissionOrders.fold<double>(0, (sum, order) => sum + (order.commissionAmount ?? 0));
        if (commissionOrders.isEmpty) {
          await _answer('No encuentro comisiones registradas en tus pedidos activos.');
        } else {
          await _answer('La comisión acumulada registrada en tus ${commissionOrders.length} pedidos activos es de ${_formatMoney(total)} pesos.');
        }
        return;
      }

      final shouldLoadAvailable = _isOrdersQuery(normalized) || _isCountQuery(normalized);
      final availableOrders = shouldLoadAvailable
          ? await ApiService.getAvailableOrders()
          : <OrderModel>[];
      final visibleOrders = <OrderModel>[...activeOrders, ...availableOrders];

      final mentionedOrder = _findOrderMention(visibleOrders, normalized);
      if (mentionedOrder != null) {
        final details = _describeOrder(mentionedOrder);
        final shouldOpen = normalized.contains('abre') ||
            normalized.contains('abrir') ||
            normalized.contains('muestra') ||
            normalized.contains('mostrar');
        await _answer(
          shouldOpen ? '$details Voy a abrir el detalle del pedido.' : details,
          listenAgain: !shouldOpen,
        );
        if (shouldOpen && mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrderDetailScreen(orderData: _orderToMap(mentionedOrder))),
          );
          if (mounted) _voice.resumeListeningAfterCommand();
        }
        return;
      }

      final requestedStatus = _requestedStatus(normalized);
      if (requestedStatus != null) {
        if (requestedStatus == 'entregado' || requestedStatus == 'cancelado') {
          await _answer(
            'Puedo consultar los pedidos que aparecen actualmente en tu lista, pero esta versión '
            'no tiene disponible el historial completo de pedidos entregados o cancelados. '
            'Prefiero no darte una cifra incorrecta.',
          );
          return;
        }
        final filtered = activeOrders.where((order) => _normalizeStatus(order.status) == requestedStatus).toList();
        if (filtered.isEmpty) {
          await _answer('No encuentro pedidos ${_statusLabel(requestedStatus)} en tu lista de entregas asignadas.');
        } else {
          final references = filtered.take(3).map((order) => order.trackingNumber).join(', ');
          final extra = filtered.length > 3 ? ' y ${filtered.length - 3} más' : '';
          await _answer('Tienes ${filtered.length} pedidos ${_statusLabel(requestedStatus)}. Sus folios son: $references$extra.');
        }
        return;
      }

      if (_isCountQuery(normalized) || _isOrdersQuery(normalized)) {
        await _answer('Tienes ${activeOrders.length} pedidos asignados y hay ${availableOrders.length} pedidos disponibles para tomar.');
        return;
      }

      if (_isNextOrderQuery(normalized) || _isDeliveryDestinationQuery(normalized)) {
        if (activeOrders.isEmpty) {
          await _answer('No tienes pedidos asignados en este momento.');
          return;
        }
        final order = activeOrders.first;
        final details = _describeOrder(order);
        final shouldOpen = normalized.contains('abre') ||
            normalized.contains('abrir') ||
            normalized.contains('muestra') ||
            normalized.contains('mostrar') ||
            normalized.contains('ver pedido');
        await _answer(
          shouldOpen ? 'Tu siguiente entrega es el pedido ${order.trackingNumber}. $details Voy a abrirlo.' : details,
          listenAgain: !shouldOpen,
        );
        if (shouldOpen && mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrderDetailScreen(orderData: _orderToMap(order))),
          );
          if (mounted) _voice.resumeListeningAfterCommand();
        }
        return;
      }

      if (_isRepeatQuery(normalized)) {
        if (activeOrders.isEmpty) {
          await _answer('No tienes pedidos asignados cuya información pueda repetir.');
        } else {
          await _answer(_describeOrder(activeOrders.first));
        }
        return;
      }

      await _answer(
        'Puedo ayudarte con operaciones sencillas y, sobre todo, con la información real de tus pedidos, '
        'entregas, cobros, comisiones e incidencias. Dime el folio de un pedido o qué dato necesitas consultar.',
      );
    } catch (_) {
      await _answer('No pude consultar esa información en este momento. Comprueba tu conexión y vuelve a intentarlo; no voy a inventar datos de tus entregas.');
    }
  }

  bool _isGreeting(String text) =>
      text == 'hola' || text.startsWith('hola ') ||
      text == 'buenos dias' || text == 'buenas tardes' ||
      text == 'buenas noches' || text == 'que tal';

  bool _isHelpQuery(String text) =>
      text.contains('ayuda') ||
      text.contains('que puedes hacer') ||
      text.contains('para que sirves') ||
      text.contains('que sabes hacer') ||
      text.contains('como me ayudas') ||
      text.contains('que puedo preguntarte');

  bool _isAvailableQuery(String text) =>
      text.contains('disponibles') ||
      text.contains('disponible para tomar') ||
      text.contains('pedidos nuevos') ||
      text.contains('pedidos sin asignar') ||
      text.contains('pedidos por asignar') ||
      text.contains('hay pedidos para mi');

  bool _isCashCountQuery(String text) =>
      text.contains('efectivo') &&
      (text.contains('cuantos') || text.contains('cuantas') || text.contains('pedidos en efectivo'));

  bool _isPendingPaymentQuery(String text) =>
      text.contains('pago pendiente') ||
      text.contains('pagos pendientes') ||
      text.contains('no pagados');

  bool _isCashTotalQuery(String text) =>
      (RegExp(r'\bcuanto\b').hasMatch(text) || text.contains('total') || text.contains('suma')) &&
      (text.contains('cobrar') || text.contains('efectivo') || text.contains('recaudar'));

  bool _isCommissionQuery(String text) =>
      (text.contains('comision') || text.contains('ganancia')) &&
      (RegExp(r'\bcuanto\b').hasMatch(text) || text.contains('total') || text.contains('suma') || text.contains('acumul'));

  bool _isDeliveryDestinationQuery(String text) =>
      text.contains('donde entrego') ||
      text.contains('a donde voy') ||
      text.contains('a donde tengo que ir') ||
      text.contains('cual es mi destino') ||
      text.contains('direccion de entrega') ||
      text.contains('direccion del cliente') ||
      text.contains('a quien entrego') ||
      text.contains('datos de la entrega');

  bool _isCountQuery(String text) =>
      text.contains('cuantos') ||
      text.contains('cuantas') ||
      text.contains('cantidad de pedidos') ||
      text.contains('numero de pedidos');

  bool _isOrdersQuery(String text) =>
      text == 'mis pedidos' ||
      text.contains('mis pedidos') ||
      text.contains('mis entregas') ||
      text.contains('lista de pedidos') ||
      text.contains('pedidos tengo') ||
      text.contains('pedidos hay');

  bool _isNextOrderQuery(String text) =>
      text.contains('siguiente pedido') ||
      text.contains('siguiente entrega') ||
      text.contains('que entrega sigue') ||
      text.contains('proxima entrega') ||
      text.contains('primer pedido') ||
      text.contains('primera entrega') ||
      text.contains('abrir pedido') ||
      text.contains('ver pedido') ||
      text.contains('mostrar pedido') ||
      text.contains('pedido activo') ||
      text == 'que sigue';

  bool _isRepeatQuery(String text) =>
      text.contains('repetir') ||
      text.contains('repite') ||
      text.contains('otra vez') ||
      text.contains('de nuevo') ||
      text.contains('repetir informacion') ||
      text.contains('detalles del siguiente');

  String? _requestedStatus(String text) {
    if (text.contains('entregados') || text.contains('entregado')) return 'entregado';
    if (text.contains('cancelados') || text.contains('cancelado')) return 'cancelado';
    if (text.contains('pendientes') || text.contains('pendiente')) return 'pendiente';
    if (text.contains('en camino') || text.contains('en transito') || text.contains('en reparto')) {
      return 'en_transito';
    }
    return null;
  }

  String _normalizeStatus(String status) => status
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll(' ', '_');

  String _statusLabel(String status) {
    switch (status) {
      case 'pendiente':
        return 'pendientes';
      case 'en_transito':
        return 'en tránsito';
      case 'entregado':
        return 'entregados';
      case 'cancelado':
        return 'cancelados';
      default:
        return status;
    }
  }

  String _formatMoney(double amount) => '\$' + amount.toStringAsFixed(2);

  OrderModel? _findOrderMention(List<OrderModel> orders, String text) {
    final compactText = text.replaceAll(RegExp(r'[^a-z0-9]'), '');
    final spokenDigits = text.replaceAll(RegExp(r'[^0-9]'), '');
    for (final order in orders) {
      final tracking = order.trackingNumber.toLowerCase();
      final compactTracking = tracking.replaceAll(RegExp(r'[^a-z0-9]'), '');
      final trackingDigits = tracking.replaceAll(RegExp(r'[^0-9]'), '');
      if (compactTracking.length >= 3 && compactText.contains(compactTracking)) return order;
      if (trackingDigits.length >= 4 && spokenDigits.contains(trackingDigits)) return order;
    }
    return null;
  }

  String _describeOrder(OrderModel order) {
    final status = _statusLabel(_normalizeStatus(order.status));
    final parts = <String>[
      'El pedido ${order.trackingNumber} es para ${order.clientName.isEmpty ? 'un cliente' : order.clientName}.',
      if (order.address.isNotEmpty) 'Dirección: ${order.address}.',
      if (order.colony.isNotEmpty) 'Colonia: ${order.colony}.',
      'Estado: $status.',
      if (order.estimatedTime.isNotEmpty) 'Horario estimado: ${order.estimatedTime}.',
      if (order.isDigitalPayment) 'Forma de pago: digital. ${order.paymentStatusLabel}.',
      if (order.requiresCashCollection) 'Debes cobrar ${_formatMoney(order.amountToCollect!)} pesos al entregar.',
    ];
    return parts.join(' ');
  }

  bool _isIncidentQuery(String text) =>
      text.contains('incidencia') ||
      text.contains('reportar un error') ||
      text.contains('reportar un problema') ||
      text.contains('necesito soporte') ||
      text.contains('problema tecnico');

  num? _numberFromToken(String token) {
    const numbers = <String, num>{
      'cero': 0, 'uno': 1, 'una': 1, 'un': 1, 'dos': 2,
      'tres': 3, 'cuatro': 4, 'cinco': 5, 'seis': 6,
      'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10,
      'once': 11, 'doce': 12, 'trece': 13, 'catorce': 14,
      'quince': 15, 'dieciseis': 16, 'diecisiete': 17,
      'dieciocho': 18, 'diecinueve': 19, 'veinte': 20,
    };
    return num.tryParse(token) ?? numbers[token];
  }

  String? _tryCalculate(String text) {
    final tokens = text.split(' ');
    if (!tokens.any((t) => const {
      'cuanto', 'es', 'calcula', 'multiplicado', 'mas', 'menos', 'entre', 'por',
    }.contains(t))) return null;

    final values = <num>[];
    for (final token in tokens) {
      final value = _numberFromToken(token);
      if (value != null) values.add(value);
    }
    if (values.length != 2) return null;

    num? result;
    if (tokens.contains('por') || tokens.contains('multiplicado')) {
      result = values[0] * values[1];
    } else if (tokens.contains('mas')) {
      result = values[0] + values[1];
    } else if (tokens.contains('menos')) {
      result = values[0] - values[1];
    } else if (tokens.contains('entre')) {
      if (values[1] == 0) return 'No se puede dividir entre cero';
      result = values[0] / values[1];
    }
    if (result == null) return null;
    final answer = result == result.roundToDouble()
        ? result.toInt().toString()
        : result.toStringAsFixed(2);
    return 'El resultado es $answer';
  }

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

  Future<void> _resumeWakeWordIfEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('immersive_voice_assistant_enabled') ?? false) {
        await WakeWordService.instance.start();
      }
    } catch (error) {
      debugPrint('No se pudo reactivar Oye, Luli: $error');
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    unawaited(_voice.stopListening());
    unawaited(_resumeWakeWordIfEnabled());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _listening || _working;
    final statusColor = _listening
        ? const Color(0xFF8CE7FF)
        : _working
            ? const Color(0xFFE6A7FF)
            : const Color(0xFF8EDFC0);
    final liveTranscript = _listening &&
        _transcript.isNotEmpty &&
        (_conversation.isEmpty ||
            !_conversation.last.isUser ||
            _conversation.last.text != _transcript);

    return Scaffold(
      backgroundColor: background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF071126),
              Color(0xFF101F43),
              Color(0xFF17152F),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -100,
              right: -90,
              child: _ambientGlow(const Color(0xFF4D8DFF), 270),
            ),
            Positioned(
              bottom: 90,
              left: -120,
              child: _ambientGlow(const Color(0xFFBA4078), 280),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                    child: Row(
                      children: [
                        _glassIconButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          onTap: () async {
                            await _stop();
                            if (mounted) Navigator.pop(context);
                          },
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LULI',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.4,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'ASISTENTE DE LULISTRACK',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 8,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.075),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: Colors.white.withOpacity(0.13)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(color: statusColor.withOpacity(0.65), blurRadius: 8),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    _listening ? 'ESCUCHANDO' : _working ? 'PROCESANDO' : 'LISTA',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 8,
                                      letterSpacing: 1,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          _buildAssistantOrb(active),
                          const SizedBox(height: 2),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            child: Column(
                              key: ValueKey(_status),
                              children: [
                                Text(
                                  _listening
                                      ? 'Te escucho'
                                      : _working
                                          ? 'Un momento'
                                          : 'Hola, soy Luli',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.8,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  _listening
                                      ? 'Habla con naturalidad. Estoy transcribiendo tu mensaje.'
                                      : _working
                                          ? 'Estoy consultando la información de tus entregas.'
                                          : 'Tu operación, más sencilla con tu voz.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          if (_conversation.isNotEmpty || liveTranscript) ...[
                            Row(
                              children: [
                                const Text(
                                  'CONVERSACIÓN',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 9,
                                    letterSpacing: 1.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${_conversation.length} MENSAJES',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 8,
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(25),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.065),
                                    borderRadius: BorderRadius.circular(25),
                                    border: Border.all(color: Colors.white.withOpacity(0.12)),
                                  ),
                                  child: Column(
                                    children: [
                                      for (final message in _conversation)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: _chatBubble(
                                            text: message.text,
                                            isUser: message.isUser,
                                            caption: message.isUser ? 'TÚ' : 'LULI',
                                          ),
                                        ),
                                      if (liveTranscript)
                                        _chatBubble(
                                          text: _transcript,
                                          isUser: true,
                                          caption: 'TE ESTOY ESCUCHANDO…',
                                        ),
                                      if (_working)
                                        const Padding(
                                          padding: EdgeInsets.only(top: 4, bottom: 4),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 13,
                                                height: 13,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 1.7,
                                                  color: Color(0xFFE6A7FF),
                                                ),
                                              ),
                                              SizedBox(width: 9),
                                              Text(
                                                'Luli está preparando una respuesta',
                                                style: TextStyle(color: Colors.white54, fontSize: 10),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ] else ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'PRUEBA DECIR',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.48),
                                  fontSize: 9,
                                  letterSpacing: 1.8,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 9,
                              children: [
                                _suggestion('¿Qué entrega sigue?'),
                                _suggestion('Muéstrame mis pedidos'),
                                _suggestion('¿Cuánto debo cobrar?'),
                                _suggestion('¿Tengo pagos pendientes?'),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.045),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.lock_outline_rounded, color: sky, size: 16),
                                    SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        'Luli utiliza comandos locales y consulta únicamente la información real de tus pedidos. Las acciones importantes requieren confirmación.',
                                        style: TextStyle(color: Colors.white60, fontSize: 10, height: 1.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(17, 13, 13, 13),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.085),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: Colors.white.withOpacity(0.16)),
                            boxShadow: [
                              BoxShadow(
                                color: statusColor.withOpacity(0.12),
                                blurRadius: 25,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _listening
                                          ? 'MICRÓFONO ACTIVO'
                                          : _working
                                              ? 'LULI ESTÁ RESPONDIENDO'
                                              : 'HABLA CON LULI',
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 9,
                                        letterSpacing: 1.2,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      _listening
                                          ? 'Tu voz aparecerá aquí transcrita.'
                                          : _working
                                              ? 'También verás aquí su respuesta.'
                                              : 'Pulsa el micrófono para comenzar.',
                                      style: const TextStyle(color: Colors.white60, fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: _working ? null : (_listening ? _stop : _startListening),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  width: 58,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: _listening
                                          ? const [Color(0xFF9BEAFF), Color(0xFF398ACB)]
                                          : const [Color(0xFFE16AAB), Color(0xFF713B9A)],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: statusColor.withOpacity(0.34),
                                        blurRadius: 22,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _working
                                        ? Icons.hourglass_top_rounded
                                        : _listening
                                            ? Icons.stop_rounded
                                            : Icons.mic_rounded,
                                    color: Colors.white,
                                    size: 25,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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

  Widget _ambientGlow(Color color, double size) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withOpacity(0.20), color.withOpacity(0.0)],
          ),
        ),
      ),
    );
  }

  Widget _glassIconButton({required IconData icon, required VoidCallback onTap}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Material(
          color: Colors.white.withOpacity(0.075),
          child: InkWell(
            onTap: onTap,
            child: Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withOpacity(0.13)),
              ),
              child: Icon(icon, color: Colors.white, size: 17),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chatBubble({
    required String text,
    required bool isUser,
    required String caption,
  }) {
    final alignment = isUser ? Alignment.centerRight : Alignment.centerLeft;
    final bubbleColor = isUser
        ? const Color(0xFF213A81).withOpacity(0.55)
        : Colors.white.withOpacity(0.075);
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.84),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(19),
              topRight: const Radius.circular(19),
              bottomLeft: Radius.circular(isUser ? 19 : 5),
              bottomRight: Radius.circular(isUser ? 5 : 19),
            ),
            border: Border.all(color: Colors.white.withOpacity(0.09)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(caption, style: TextStyle(color: isUser ? sky : const Color(0xFFF0A6CA), fontSize: 8, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              Text(text, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.5)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAssistantOrb(bool active) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final pulse = _pulseController.value;
        final scale = active ? 1 + (pulse * 0.035) : 1 + (pulse * 0.012);
        final glow = _listening
            ? const Color(0xFF8CE7FF)
            : _working
                ? const Color(0xFFE6A7FF)
                : sky;
        return Transform.scale(
          scale: scale,
          child: SizedBox(
            width: 238,
            height: 238,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 224,
                  height: 224,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        glow.withOpacity(0.19 + pulse * 0.08),
                        navy.withOpacity(0.12),
                        Colors.transparent,
                      ],
                      stops: const [0.12, 0.62, 1],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glow.withOpacity(active ? 0.24 : 0.12),
                        blurRadius: 52 + pulse * 12,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
                Transform.rotate(
                  angle: (pulse - 0.5) * 0.22,
                  child: Container(
                    width: 184,
                    height: 184,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.16 + pulse * 0.08),
                        width: 1.2,
                      ),
                      gradient: SweepGradient(
                        colors: [
                          Colors.transparent,
                          sky.withOpacity(0.62),
                          pink.withOpacity(0.56),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 154,
                        height: 154,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.045),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.22),
                            width: 1.1,
                          ),
                        ),
                        child: ClipOval(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xCC8FCFFF),
                                        Color(0xCC3156A5),
                                        Color(0xCC172653),
                                        Color(0xCC713B78),
                                      ],
                                    ),
                                  ),
                                  child: SizedBox.expand(),
                                ),
                                Positioned(
                                  top: 13,
                                  left: 28,
                                  child: Container(
                                    width: 52,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(30),
                                      color: Colors.white.withOpacity(0.24),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 104,
                                  height: 104,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        Colors.white.withOpacity(0.28),
                                        sky.withOpacity(0.12),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                  child: Icon(
                                    _working
                                        ? Icons.auto_awesome_rounded
                                        : _listening
                                            ? Icons.graphic_eq_rounded
                                            : Icons.graphic_eq_rounded,
                                    color: Colors.white,
                                    size: 48,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 39,
                  right: 42,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.9),
                      boxShadow: [
                        BoxShadow(
                          color: sky.withOpacity(0.8),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _conversationPanel({
    required String label,
    required String text,
    required IconData icon,
    required Color accent,
    bool live = false,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.105),
                Colors.white.withOpacity(0.035),
              ],
            ),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
              color: Colors.white.withOpacity(live ? 0.19 : 0.105),
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withOpacity(live ? 0.075 : 0.025),
                blurRadius: 24,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: accent, size: 17),
                  const SizedBox(width: 9),
                  Text(
                    label,
                    style: TextStyle(
                      color: accent,
                      fontSize: 9,
                      letterSpacing: 1.15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (live)
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF68D9A5),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 13),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: Text(
                  text,
                  key: ValueKey(text),
                  style: TextStyle(
                    color: text.startsWith('Aquí aparecerá') ||
                            text.startsWith('Te escucho')
                        ? Colors.white54
                        : Colors.white,
                    fontSize: label.startsWith('TE ESTOY') ? 18 : 15,
                    height: 1.5,
                    fontWeight: label.startsWith('TE ESTOY')
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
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


class _VoiceMessage {
  final String text;
  final bool isUser;

  const _VoiceMessage({required this.text, required this.isUser});
}
