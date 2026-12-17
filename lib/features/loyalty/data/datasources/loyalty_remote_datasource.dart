import 'package:easy_localization/easy_localization.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../models/loyalty_models.dart';

abstract class LoyaltyRemoteDataSource {
  Future<LoyaltyInfoModel> getLoyaltyInfo();
  Future<Map<String, dynamic>> redeemTicket({required String branchId});
}

class LoyaltyRemoteDataSourceImpl implements LoyaltyRemoteDataSource {
  final Dio dio;

  LoyaltyRemoteDataSourceImpl({required this.dio});

  @override
  Future<LoyaltyInfoModel> getLoyaltyInfo() async {
    try {
      final response = await dio.get(
        '${ApiConstants.baseUrl}${ApiConstants.loyaltyMeEndpoint}',
      );
      if (response.data == null) {
        throw Exception('Loyalty info response is null');
      }
      return LoyaltyInfoModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _handleDioException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> redeemTicket({required String branchId}) async {
    try {
      final response = await dio.post(
        '${ApiConstants.baseUrl}${ApiConstants.loyaltyRedeemTicketEndpoint}',
        data: {'branchId': branchId},
      );
      if (response.data == null) {
        throw Exception('Redeem ticket response is null');
      }
      return response.data as Map<String, dynamic>;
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
        final message = responseData is Map && responseData['message'] != null
            ? responseData['message']
            : 'err_request_failed'.tr();
        switch (statusCode) {
          case 400:
            return Exception(message);
          case 401:
            return Exception('err_unauthorized_login_again'.tr());
          case 403:
            return Exception(message.toString().contains('points')
                ? 'err_insufficient_points_ticket'.tr()
                : 'err_action_not_allowed'.tr());
          case 404:
            return Exception('err_branch_not_found'.tr());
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
