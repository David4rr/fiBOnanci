/// Persisted entry displayed inside the in-app reminders inbox.
class InAppNotificationItem {
  final String id;
  final String title;
  final String body;
  final String category;
  final DateTime timestamp;
  final bool isRead;
  final String? payload;

  const InAppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    this.category = 'bill',
    required this.timestamp,
    this.isRead = false,
    this.payload,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'category': category,
    'timestamp': timestamp.toIso8601String(),
    'isRead': isRead,
    'payload': payload,
  };

  factory InAppNotificationItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final body = json['body'];
    final category = json['category'];
    final rawTs = json['timestamp'];
    final isRead = json['isRead'];
    final payload = json['payload'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Invalid notification id.');
    }
    if (title is! String || body is! String) {
      throw const FormatException('Invalid notification title or body.');
    }
    if (category != null && category is! String) {
      throw const FormatException('Invalid notification category.');
    }
    if (rawTs is! String) {
      throw const FormatException('Missing or invalid notification timestamp.');
    }
    final parsedTs = DateTime.tryParse(rawTs);
    if (parsedTs == null) {
      throw const FormatException('Unparseable notification timestamp.');
    }
    if (isRead != null && isRead is! bool) {
      throw const FormatException('Invalid notification isRead flag.');
    }
    if (payload != null && payload is! String) {
      throw const FormatException('Invalid notification payload.');
    }
    return InAppNotificationItem(
      id: id,
      title: title,
      body: body,
      category: category as String? ?? 'bill',
      timestamp: parsedTs,
      isRead: isRead == true,
      payload: payload as String?,
    );
  }

  InAppNotificationItem copyWith({bool? isRead}) => InAppNotificationItem(
    id: id,
    title: title,
    body: body,
    category: category,
    timestamp: timestamp,
    isRead: isRead ?? this.isRead,
    payload: payload,
  );
}
