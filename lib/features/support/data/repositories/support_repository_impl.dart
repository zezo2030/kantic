import '../../domain/repositories/support_repository.dart';
import '../datasources/support_remote_datasource.dart';
import '../models/support_ticket_model.dart';

class SupportRepositoryImpl implements SupportRepository {
  SupportRepositoryImpl({required this.remoteDataSource});

  final SupportRemoteDataSource remoteDataSource;

  @override
  Future<SupportListPage> list({int page = 1, int limit = 10}) {
    return remoteDataSource.list(page: page, limit: limit);
  }

  @override
  Future<SupportTicketModel> get(String id) => remoteDataSource.get(id);

  @override
  Future<SupportTicketModel> create({
    required String subject,
    required String description,
    required TicketCategory category,
    TicketPriority priority = TicketPriority.medium,
  }) {
    return remoteDataSource.create(
      subject: subject,
      description: description,
      category: category,
      priority: priority,
    );
  }

  @override
  Future<void> reply(String id, String message, {List<String>? attachments}) {
    return remoteDataSource.reply(id, message, attachments: attachments);
  }
}
