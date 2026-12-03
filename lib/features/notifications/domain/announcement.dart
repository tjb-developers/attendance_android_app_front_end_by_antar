class Announcement {
  const Announcement({
    required this.id,
    required this.message,
    required this.sentAt,
    this.type = 'announcement',
    this.title = '',
    this.sender = 'Office administrator',
    this.pdfUrl,
    this.filename,
    this.read = false,
  });
  final String id, message, title, sender, type;
  final DateTime sentAt;
  final String? pdfUrl, filename;
  final bool read;

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final metadata = json['metadata'] is Map
        ? json['metadata'] as Map
        : const {};
    final attachment = json['attachment'] ?? metadata['attachment'];
    final file = attachment is Map ? attachment : const {};
    final url =
        (json['announcement_PDF'] ??
                json['pdf_url'] ??
                file['url'] ??
                json['attachment_url'] ??
                metadata['attachment_url'])
            ?.toString()
            .trim();
    final explicitName =
        (file['name'] ?? json['attachment_name'] ?? metadata['attachment_name'])
            ?.toString();
    final type = (file['content_type'] ?? file['mime_type'])
        ?.toString()
        .toLowerCase();
    final normalizedUrl = url?.toLowerCase();
    final isValidUrl =
        url != null &&
        url.isNotEmpty &&
        normalizedUrl != 'undefined' &&
        normalizedUrl != 'null' &&
        normalizedUrl != 'none' &&
        (url.startsWith('http://') ||
            url.startsWith('https://') ||
            url.startsWith('/'));
    final hasPdf =
        isValidUrl &&
        (type == null || type.split(';').first.trim() == 'application/pdf');
    final pathName = hasPdf
        ? Uri.tryParse(url)?.path.split('/').lastOrNull
        : null;
    return Announcement(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'announcement').toString(),
      message: (json['message'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      sender:
          (json['sender_name'] ??
                  metadata['authority'] ??
                  'Office administrator')
              .toString(),
      sentAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      pdfUrl: hasPdf ? url : null,
      filename: hasPdf
          ? (explicitName ??
                (pathName?.toLowerCase().endsWith('.pdf') == true
                    ? pathName
                    : 'Announcement.pdf'))
          : null,
      read: json['is_read'] == true,
    );
  }
}
