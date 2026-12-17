/// فاتورة إلكترونية (زاتكا) - الحقول الآمنة للعرض في التطبيق
class EInvoiceModel {
  final String id;
  final String invoiceNumber;
  final String uuid;
  final String type; // simplified | standard
  final String status; // reported | cleared
  final double totalExclVat;
  final double totalVat;
  final double totalInclVat;
  final String currency;
  final String? qrCode; // base64 TLV (رمز QR المعتمد من زاتكا)
  final DateTime? issuedAt;

  const EInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.uuid,
    required this.type,
    required this.status,
    required this.totalExclVat,
    required this.totalVat,
    required this.totalInclVat,
    required this.currency,
    this.qrCode,
    this.issuedAt,
  });

  factory EInvoiceModel.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;

    return EInvoiceModel(
      id: '${json['id'] ?? ''}',
      invoiceNumber: '${json['invoiceNumber'] ?? ''}',
      uuid: '${json['uuid'] ?? ''}',
      type: '${json['type'] ?? 'simplified'}',
      status: '${json['status'] ?? ''}',
      totalExclVat: toDouble(json['totalExclVat']),
      totalVat: toDouble(json['totalVat']),
      totalInclVat: toDouble(json['totalInclVat']),
      currency: '${json['currency'] ?? 'SAR'}',
      qrCode: json['qrCode'] as String?,
      issuedAt: json['issuedAt'] != null
          ? DateTime.tryParse('${json['issuedAt']}')
          : null,
    );
  }
}
