import 'package:flutter/material.dart';
import 'photo_evidence_screen.dart';
import '../widgets/fitts_touch_target.dart';

class OrderDetailScreen extends StatelessWidget {
  final Map<String, dynamic> orderData; // Recibe el objeto completo del pedido

  const OrderDetailScreen({
    super.key,
    required this.orderData,
  });

  static const Color primaryNavy = Color(0xFF1E3A8A);
  static const Color accentPink = Color(0xFFC23B75);
  static const Color statusYellow = Color(0xFFFEF08A);
  static const Color statusYellowText = Color(0xFF854D0E);
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textGray = Color(0xFF64748B);
  static const Color textLightGray = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    final String orderId = orderData['id']?.toString() ?? '';
    final String clientName = orderData['client_name']?.toString() ?? 'Cliente';
    final String trackingNumber =
        orderData['tracking_number']?.toString() ?? orderId;
    final String address = orderData['address']?.toString() ?? 'Sin dirección';
    final String colony = orderData['colony']?.toString() ?? '';
    final String status = orderData['status']?.toString() ?? 'en_transito';
    final num? amountToCollect = orderData['amount_to_collect'] is num
        ? orderData['amount_to_collect'] as num
        : num.tryParse(orderData['amount_to_collect']?.toString() ?? '');
    final paymentMethod = orderData['payment_method']?.toString().toLowerCase();
    final paymentStatus = orderData['payment_status']?.toString().toLowerCase();
    final isDigitalPayment = paymentMethod == 'digital';
    final isPaymentApproved =
        paymentStatus == 'approved' || paymentStatus == 'paid';
    final isDigitalPaymentPending =
        isDigitalPayment && !isPaymentApproved;
    final requiresCashCollection =
        !isDigitalPayment && amountToCollect != null;

    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: bgLight,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: primaryNavy, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Orden $trackingNumber',
          style: const TextStyle(
            color: primaryNavy,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Detalle de Parada',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: textGray,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: statusYellow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(
                              color: statusYellowText,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (isDigitalPayment || requiresCashCollection) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDigitalPayment
                              ? const Color(0xFFECFDF5)
                              : const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isDigitalPayment
                                ? const Color(0xFFBBF7D0)
                                : const Color(0xFFFDE68A),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isDigitalPayment
                                      ? Icons.verified_rounded
                                      : Icons.payments_outlined,
                                  color: isDigitalPayment
                                      ? const Color(0xFF15803D)
                                      : const Color(0xFFB45309),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isDigitalPayment
                                      ? (isPaymentApproved
                                          ? 'PAGO DIGITAL APROBADO'
                                          : 'PAGO DIGITAL PENDIENTE')
                                      : 'COBRO EN EFECTIVO',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isDigitalPayment
                                        ? const Color(0xFF166534)
                                        : const Color(0xFF92400E),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (isDigitalPayment)
                              Text(
                                isPaymentApproved
                                    ? 'El cliente ya pagó en línea. No solicites efectivo.'
                                    : 'No inicies la entrega hasta que el pago sea aprobado.',
                                style: TextStyle(
                                  color: isPaymentApproved
                                      ? const Color(0xFF166534)
                                      : const Color(0xFF92400E),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            else ...[
                              const Text(
                                'Total a cobrar al cliente al entregar',
                                style: TextStyle(fontSize: 12, color: textGray),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${amountToCollect!.toStringAsFixed(2)} MXN',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: primaryNavy,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: cardBorder, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                  const Text(
                                    'CLIENTE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: textLightGray,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    clientName,
                                    maxLines: 2,
                                    softWrap: true,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: primaryNavy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    trackingNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: textGray,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(Icons.phone_disabled_outlined, color: textGray, size: 20),
                                    SizedBox(height: 4),
                                    Text(
                                      'Sin teléfono',
                                      style: TextStyle(
                                        color: textGray,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                          ),
                          const Text(
                            'DIRECCIÓN DE ENTREGA',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: textLightGray,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                color: primaryNavy,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      address,
                                      softWrap: true,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: primaryNavy,
                                      ),
                                    ),
                                    if (colony.trim().isNotEmpty)
                                      Text(
                                        'Colonia $colony',
                                        softWrap: true,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: textGray,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                height: FittsTouchTarget.primary,
                child: ElevatedButton.icon(
                  onPressed: orderId.isEmpty || isDigitalPaymentPending
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  PhotoEvidenceScreen(
                                    orderId: orderId,
                                    trackingNumber: trackingNumber,
                                    clientName: clientName,
                                    address: address,
                                    colony: colony,
                                  ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.assignment_outlined, color: Colors.white, size: 20),
                  label: Text(
                    isDigitalPaymentPending
                        ? 'Esperando confirmación del pago'
                        : 'Iniciar Comprobante de entrega',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentPink,
                    elevation: 3,
                    shadowColor: accentPink.withOpacity(0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
