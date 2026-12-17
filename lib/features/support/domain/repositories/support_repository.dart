import '../../data/datasources/support_remote_datasource.dart';
import '../../data/models/support_ticket_model.dart';

abstract class SupportRepository {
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
