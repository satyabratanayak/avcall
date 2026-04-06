// ─── Log severity & entry ─────────────────────────────────────────────────────

enum LogSeverity { info, warn, error }

class CallLogEntry {
  final String type;
  final String? detail;
  final DateTime time;
  final LogSeverity severity;

  const CallLogEntry({
    required this.type,
    this.detail,
    required this.time,
    this.severity = LogSeverity.info,
  });
}
