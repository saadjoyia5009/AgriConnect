enum TicketStatus {
  pending('pending', 'Pending'),
  inProgress('in_progress', 'In Progress'),
  resolved('resolved', 'Resolved');

  const TicketStatus(this.value, this.label);
  final String value;
  final String label;
}

class AdminSupportTicket {
  const AdminSupportTicket({
    required this.id,
    required this.name,
    required this.role,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String role;
  final String message;
  final TicketStatus status;
  final String? createdAt;

  factory AdminSupportTicket.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        json['id'] is! int ||
        json['message'] is! String) {
      throw const FormatException('Invalid support ticket.');
    }
    final status = TicketStatus.values.firstWhere(
      (entry) => entry.value == json['status'],
      orElse: () => throw const FormatException('Invalid ticket status.'),
    );
    final role = (json['user_role'] as String?)?.trim() ?? '';
    final name = (json['user_name'] as String?)?.trim() ?? '';
    return AdminSupportTicket(
      id: json['id'],
      name: name.isEmpty ? 'Unknown User' : name,
      role: switch (role.toLowerCase()) {
        'farmer' => 'Farmer',
        'buyer' => 'Buyer',
        'admin' => 'Admin',
        '' => 'Role unavailable',
        _ => role,
      },
      message: json['message'],
      status: status,
      createdAt: json['created_at'] as String?,
    );
  }
}
