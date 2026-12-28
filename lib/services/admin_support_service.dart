import '../models/admin_support_ticket.dart';
import 'api_service.dart';

class AdminSupportService {
  static const _endpoint = '/admin/support/';

  // The existing filters and pending count operate on the entire inbox.
  // Keep authenticated requests on our configured API, even for later pages.
  static Future<List<AdminSupportTicket>> fetchTickets() async {
    final tickets = <int, AdminSupportTicket>{};
    var page = 1;
    while (true) {
      final response = await ApiService.get(
        page == 1 ? _endpoint : '$_endpoint?page=$page',
        auth: true,
      );
      if (response is! Map || response['results'] is! List) {
        throw const FormatException('Invalid support list.');
      }
      final previousSize = tickets.length;
      for (final row in response['results'] as List) {
        final ticket = AdminSupportTicket.fromJson(row);
        tickets[ticket.id] = ticket;
      }
      if (response['next'] == null) return tickets.values.toList();
      final next = response['next'];
      if (tickets.length == previousSize ||
          next is! String ||
          Uri.tryParse(next)?.queryParameters['page'] != '${page + 1}') {
        throw const FormatException('Invalid support pagination.');
      }
      page++;
    }
  }

  static Future<AdminSupportTicket> updateStatus(
    int id,
    TicketStatus status,
  ) async {
    final response = await ApiService.patch('$_endpoint$id/', {
      'status': status.value,
    }, auth: true);
    final ticket = AdminSupportTicket.fromJson(response);
    if (ticket.id != id || ticket.status != status) {
      throw const FormatException('Unconfirmed ticket update.');
    }
    return ticket;
  }
}
