import 'package:easy_localization/easy_localization.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../models/referral_models.dart';

abstract class ReferralsRemoteDataSource {
  Future<ReferralCodeModel> getMyCode();
  Future<ReferralAttributionModel> attribute({required String code});
}

class ReferralsRemoteDataSourceImpl implements ReferralsRemoteDataSource {
  final Dio dio;

  ReferralsRemoteDataSourceImpl({required this.dio});

  @override
  Future<ReferralCodeModel> getMyCode() async {
    try {
      final response = await dio.get(
        '${ApiConstants.baseUrl}${ApiConstants.referralMeEndpoint}',
      );
      if (response.data == null) {
        throw Exception('Referral code response is null');
      }
      return ReferralCodeModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _handleDioException(e);
    }
  }

  @override
  Future<ReferralAttributionModel> attribute({required String code}) async {
    try {
      final response = await dio.post(
        '${ApiConstants.baseUrl}${ApiConstants.referralAttributeEndpoint}',
        data: {'code': code},
      );
      if (response.data == null) {
        throw Exception('Attribute response is null');
      }
      return ReferralAttributionModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    }
  }

  Exception _handleDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return Exception('err_connection_timeout'.tr());
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        final responseData = e.response?.data;
        final rawMessage =
            responseData is Map && responseData['message'] != null
                ? responseData['message'].toString()
                : 'err_request_failed'.tr();
        switch (statusCode) {
          case 400:
            if (rawMessage.contains('Self-referral')) {
              return Exception('err_referral_own_code'.tr());
            }
            if (rawMessage.contains('already used')) {
              return Exception(
                'err_referral_already_used'.tr(),
              );
            }
            return Exception(rawMessage);
          case 401:
            return Exception('err_unauthorized_login_again'.tr());
          case 404:
            return Exception('err_referral_invalid'.tr());
          case 500:
            return Exception('err_server_try_later'.tr());
          default:
            return Exception('err_status_code'.tr(namedArgs: {'code': '$statusCode'}));
        }
      case DioExceptionType.connectionError:
        return Exception('err_no_internet'.tr());
      default:
        return Exception('err_network_detail'.tr(namedArgs: {'error': '${e.message}'}));
    }
  }
}
