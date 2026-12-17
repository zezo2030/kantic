import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/support_ticket_model.dart';

class SupportListPage {
  const SupportListPage({
    required this.items,
    required this.total,
    required this.page,
    required this.totalPages,
  });

  final List<SupportTicketModel> items;
  final int total;
  final int page;
  final int totalPages;
}

abstract class SupportRemoteDataSource {
  Future<SupportListPage> list({int page = 1, int limit = 10});
  Future<SupportTicketModel> get(String id);
  Future<SupportTicketModel> create({
    required String subject,
    required String description,
    required TicketCategory category,
    TicketPriority priority = TicketPriority.medium,
  });
  Future<void> reply(String id, String message, {List<String>? attachments});
}

class SupportRemoteDataSourceImpl implements SupportRemoteDataSource {
  SupportRemoteDataSourceImpl({required this.dio});

  final Dio dio;

  @override
  Future<SupportListPage> list({int page = 1, int limit = 10}) async {
    try {
      final response = await dio.get(
        ApiConstants.supportEndpoint,
        queryParameters: {'page': page, 'limit': limit},
      );
      final data = response.data;
      final items = (data['items'] as List? ?? const [])
          .map((e) => SupportTicketModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return SupportListPage(
        items: items,
        total: (data['total'] as num?)?.toInt() ?? items.length,
        page: (data['page'] as num?)?.toInt() ?? page,
        totalPages: (data['totalPages'] as num?)?.toInt() ?? 1,
      );
    } on DioException catch (e) {
      throw _toException(e, 'Failed to load support tickets');
    }
  }

  @override
  Future<SupportTicketModel> get(String id) async {
    try {
      final response = await dio.get(ApiConstants.supportById(id));
      return SupportTicketModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw _toException(e, 'Failed to load ticket');
    }
  }

  @override
  Future<SupportTicketModel> create({
    required String subject,
    required String description,
    required TicketCategory category,
    TicketPriority priority = TicketPriority.medium,
  }) async {
    try {
      final response = await dio.post(
        ApiConstants.supportEndpoint,
        data: {
          'subject': subject,
          'description': description,
          'category': category.apiValue,
          'priority': priority.apiValue,
        },
      );
      return SupportTicketModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw _toException(e, 'Failed to create ticket');
    }
  }

  @override
  Future<void> reply(
    String id,
    String message, {
    List<String>? attachments,
  }) async {
    try {
      await dio.post(
        ApiConstants.supportReply(id),
        data: {
          'message': message,
          if (attachments != null && attachments.isNotEmpty)
            'attachments': attachments,
        },
      );
    } on DioException catch (e) {
      throw _toException(e, 'Failed to send reply');
    }
  }

  ServerException _toException(DioException e, String fallback) {
    final data = e.response?.data;
    final msg = data is Map ? data['message']?.toString() : null;
    return ServerException(message: msg ?? fallback);
  }
}
