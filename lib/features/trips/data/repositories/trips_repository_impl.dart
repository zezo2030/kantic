import 'package:easy_localization/easy_localization.dart';
import 'package:dio/dio.dart';

import '../../domain/entities/create_trip_request_input.dart';
import '../../domain/entities/school_trip_request_entity.dart';
import '../../domain/entities/submit_trip_request_input.dart';
import '../../domain/entities/trip_participants_upload_entity.dart';
import '../../domain/entities/trip_requests_filter.dart';
import '../../domain/repositories/trips_repository.dart';
import '../datasources/trips_remote_datasource.dart';
import '../models/create_trip_request_model.dart';
import '../models/submit_trip_request_model.dart';

class TripsRepositoryImpl implements TripsRepository {
  final TripsRemoteDataSource remoteDataSource;

  const TripsRepositoryImpl({required this.remoteDataSource});

  @override
  Future<String> createTripRequest(CreateTripRequestInput input) async {
    try {
      final requestModel = CreateTripRequestModel.fromInput(input);
      return await remoteDataSource.createTripRequest(requestModel);
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_create'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<Map<String, dynamic>> getTripConfig({
    String? branchId,
    String? preferredDate,
  }) async {
    try {
      return await remoteDataSource.getTripConfig(
        branchId: branchId,
        preferredDate: preferredDate,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_load_config'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<SchoolTripRequestEntity> getTripRequest(String requestId) async {
    try {
      return await remoteDataSource.getTripRequest(requestId);
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_load_details'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<List<SchoolTripRequestEntity>> getTripRequests(
    TripRequestsFilter filter,
  ) async {
    try {
      return await remoteDataSource.getMyTripRequests(
        page: filter.page,
        limit: filter.limit,
        status: filter.status?.apiValue,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_load_list'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<void> submitTripRequest({
    required String requestId,
    required SubmitTripRequestInput input,
  }) async {
    try {
      final payload = SubmitTripRequestModel.fromInput(input);
      await remoteDataSource.submitTripRequest(
        requestId: requestId,
        payload: payload,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_submit'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<int> uploadParticipants({
    required String requestId,
    required TripParticipantsUploadEntity upload,
  }) async {
    try {
      final file = MultipartFile.fromBytes(
        upload.bytes,
        filename: upload.filename,
      );
      return await remoteDataSource.uploadParticipants(
        requestId: requestId,
        file: file,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_upload_students'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getTripTickets(
    String tripRequestId,
  ) async {
    try {
      return await remoteDataSource.getTripTickets(tripRequestId);
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_load_tickets'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<void> cancelTripRequest({
    required String requestId,
    String? reason,
  }) async {
    try {
      await remoteDataSource.cancelTripRequest(
        requestId: requestId,
        reason: reason,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_cancel'.tr(namedArgs: {'error': '$e'}));
    }
  }

  @override
  Future<SchoolTripRequestEntity> updateTripRequest({
    required String requestId,
    required Map<String, dynamic> data,
  }) async {
    try {
      return await remoteDataSource.updateTripRequest(
        requestId: requestId,
        data: data,
      );
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw Exception('trip_err_update'.tr(namedArgs: {'error': '$e'}));
    }
  }

  Exception _handleDioException(DioException error) {
    final status = error.response?.statusCode;
    final message = error.response?.data is Map<String, dynamic>
        ? (error.response!.data['message'] as String?)
        : null;

    switch (status) {
      case 400:
        return Exception(
          message ?? 'err_invalid_data_check'.tr(),
        );
      case 401:
      case 403:
        return Exception('err_login_required_feature'.tr());
      case 404:
        return Exception('trip_err_not_found'.tr());
      case 409:
        return Exception(message ?? 'err_request_state_conflict'.tr());
      case 500:
        return Exception('err_server_try_later'.tr());
      default:
        return Exception(message ?? 'err_unexpected_detail'.tr(namedArgs: {'error': '${error.message}'}));
    }
  }
}
