import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart' as core
    show ApiConstants;
import '../../../../core/network/dio_client.dart';
import '../models/einvoice_model.dart';

/// نوع المشترى الذي صدرت له الفاتورة
enum EInvoiceSource {
  booking('booking'),
  offerBooking('offer-booking'),
  trip('trip'),
  subscription('subscription'),
  giftOrder('gift-order'),
  event('event');

  final String apiValue;
  const EInvoiceSource(this.apiValue);
}

/// عميل جلب الفاتورة الإلكترونية (زاتكا) الخاصة بمشتريات العميل
class EInvoiceApi {
  final Dio _dio;

  EInvoiceApi({Dio? dio}) : _dio = dio ?? DioClient.instance;

  /// يرجع الفاتورة المعتمدة من زاتكا لهذا المشترى، أو null إن لم تصدر بعد
  Future<EInvoiceModel?> getInvoice(
    EInvoiceSource source,
    String recordId,
  ) async {
    final response = await _dio.get(
      '${core.ApiConstants.baseUrl}/invoicing/my/${source.apiValue}/$recordId',
    );

    final dynamic responseData = response.data;
    final Map<String, dynamic> raw = responseData is Map<String, dynamic>
        ? (responseData['data'] is Map<String, dynamic>
              ? responseData['data'] as Map<String, dynamic>
              : responseData)
        : <String, dynamic>{};

    if (raw['found'] != true || raw['invoice'] is! Map) {
      return null;
    }
    return EInvoiceModel.fromJson(
      (raw['invoice'] as Map).cast<String, dynamic>(),
    );
  }
}
