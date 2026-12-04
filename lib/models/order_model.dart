class OrderModel {
  final String id;
  final String trackingNumber;
  final String clientName;
  final String address;
  final String colony;
  final String estimatedTime;
  final String status;
  final double? latitude;
  final double? longitude;
  final double? subtotalAmount;
  final double? commissionAmount;
  final double? amountToCollect;
  final String? paymentMethod;
  final String? paymentStatus;

  OrderModel({
    required this.id,
    required this.trackingNumber,
    required this.clientName,
    required this.address,
    required this.colony,
    required this.estimatedTime,
    required this.status,
    this.latitude,
    this.longitude,
    this.subtotalAmount,
    this.commissionAmount,
    this.amountToCollect,
    this.paymentMethod,
    this.paymentStatus,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    double? parseNumber(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    String? parseText(dynamic value) {
      final text = value?.toString().trim();
      return text == null || text.isEmpty ? null : text.toLowerCase();
    }

    return OrderModel(
      id: json['id']?.toString() ?? '',
      trackingNumber: json['tracking_number']?.toString() ?? '',
      clientName: json['client_name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      colony: json['colony']?.toString() ?? '',
      estimatedTime: json['estimated_time']?.toString() ?? '',
      status: json['status']?.toString() ?? 'en_transito',
      latitude: parseNumber(json['latitude']),
      longitude: parseNumber(json['longitude']),
      subtotalAmount: parseNumber(json['subtotal_amount']),
      commissionAmount: parseNumber(json['commission_amount']),
      amountToCollect: parseNumber(json['amount_to_collect']),
      paymentMethod: parseText(json['payment_method']),
      paymentStatus: parseText(json['payment_status']),
    );
  }

  bool get isDigitalPayment => paymentMethod == 'digital';
  bool get isCashPayment =>
      paymentMethod == 'cash' ||
      paymentMethod == 'efectivo' ||
      paymentMethod == null;
  bool get isPaymentApproved =>
      paymentStatus == 'approved' || paymentStatus == 'paid';
  bool get isDigitalPaymentPending =>
      isDigitalPayment && !isPaymentApproved;
  bool get requiresCashCollection =>
      !isDigitalPayment && amountToCollect != null;

  String get paymentMethodLabel =>
      isDigitalPayment ? 'Pago digital' : 'Efectivo';

  String get paymentStatusLabel {
    if (isDigitalPayment) {
      return isPaymentApproved ? 'Pagado en línea' : 'Pago pendiente';
    }
    return 'Cobrar al entregar';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tracking_number': trackingNumber,
      'client_name': clientName,
      'address': address,
      'colony': colony,
      'estimated_time': estimatedTime,
      'status': status,
      'latitude': latitude,
      'longitude': longitude,
      'subtotal_amount': subtotalAmount,
      'commission_amount': commissionAmount,
      'amount_to_collect': amountToCollect,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
    };
  }
}
