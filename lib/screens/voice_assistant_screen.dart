import 'dart:async';
import 'dart:ui' show ImageFilter;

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
      _working = true;
      _status = 'Entendiendo tu pregunta';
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
      text.contains('que sabes hacer');

  bool _isAvailableQuery(String text) =>
      text.contains('disponibles') ||
      text.contains('disponible para tomar') ||
      text.contains('pedidos nuevos');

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
      text.contains('direccion de entrega') ||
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
      text.contains('pedidos tengo') ||
      text.contains('pedidos hay');

  bool _isNextOrderQuery(String text) =>
      text.contains('siguiente pedido') ||
      text.contains('primer pedido') ||
      text.contains('abrir pedido') ||
      text.contains('ver pedido') ||
      text.contains('mostrar pedido') ||
      text.contains('pedido activo') ||
      text == 'que sigue';

  bool _isRepeatQuery(String text) =>
      text.contains('repetir') ||
      text.contains('repite') ||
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
      text.contains('problema tecnico') ||
      text.contains('problema técnico');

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

  @override
  void dispose() {
    _pulseController.dispose();
    unawaited(_voice.stopListening());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _listening || _working;
    final hasConversation = _transcript.isNotEmpty ||
        _response != 'Puedo ayudarte con tus pedidos y entregas de Lulistrack.';
    final statusColor = _listening
        ? const Color(0xFF77E3FF)
        : _working
            ? const Color(0xFFE6A7FF)
            : const Color(0xFF8EDFC0);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 18,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lulistrack', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            SizedBox(height: 2),
            Text('ASISTENTE PERSONAL', style: TextStyle(fontSize: 9, letterSpacing: 1.6, color: Colors.white54, fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white.withOpacity(0.09)),
            ),
            child: Row(
              children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Text(_listening ? 'EN LÍNEA' : _working ? 'PENSANDO' : 'LISTO',
                    style: const TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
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
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    _buildAssistantOrb(active),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Column(
                        key: ValueKey(_status),
                        children: [
                          Text(
                            _listening ? 'Te estoy escuchando' : _working ? 'Estoy en ello' : 'Aquí estoy para ayudarte',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            _listening
                                ? 'Habla con naturalidad, no necesitas memorizar comandos.'
                                : _working
                                    ? 'Estoy revisando la información de tu operación.'
                                    : _status,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.45),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),
                    if (hasConversation) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('CONVERSACIÓN', style: TextStyle(color: Colors.white.withOpacity(0.42), fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 12),
                      if (_transcript.isNotEmpty)
                        _chatBubble(
                          text: _transcript,
                          isUser: true,
                          caption: 'TÚ',
                        ),
                      if (_transcript.isNotEmpty) const SizedBox(height: 10),
                      _chatBubble(
                        text: _response,
                        isUser: false,
                        caption: 'LULISTRACK',
                      ),
                    ] else ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('PUEDES PREGUNTARME', style: TextStyle(color: Colors.white.withOpacity(0.42), fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _suggestion('¿Qué entrega sigue?'),
                          _suggestion('¿Cuánto debo cobrar?'),
                          _suggestion('¿Dónde está mi pedido?'),
                          _suggestion('¿Tengo pagos pendientes?'),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.035),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white.withOpacity(0.07)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.lightbulb_outline_rounded, color: sky, size: 17),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Puedes hablarme como lo harías con una persona. Por ejemplo: “Necesito saber qué pedido tengo que entregar primero”.',
                              style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1B35),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.18), blurRadius: 24, offset: const Offset(0, -5)),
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
                          _listening ? 'MICRÓFONO ACTIVO' : _working ? 'PROCESANDO' : 'PULSA PARA CONVERSAR',
                          style: TextStyle(color: statusColor, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _listening ? 'Cuando termines, haré una pausa.' : _working ? 'Un momento, por favor…' : 'Tu operación, más sencilla con tu voz.',
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  GestureDetector(
                    onTap: _working ? null : (_listening ? _stop : _startListening),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _listening
                              ? const [Color(0xFF8CE7FF), Color(0xFF398ACB)]
                              : const [Color(0xFFBA4078), Color(0xFF713B78)],
                        ),
                        boxShadow: [
                          BoxShadow(color: statusColor.withOpacity(0.30), blurRadius: 22, spreadRadius: 1),
                        ],
                      ),
                      child: Icon(
                        _working ? Icons.hourglass_top_rounded : _listening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 27,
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
