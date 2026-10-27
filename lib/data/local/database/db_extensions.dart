/// Extension helpers: convert UTC ISO-8601 strings ↔ DateTime.
extension DateTimeDbExt on DateTime {
  /// Store any DateTime as UTC ISO-8601 string in SQLite.
  String toUtcIso() => toUtc().toIso8601String();
}

extension StringDbExt on String {
  /// Parse a UTC ISO-8601 string from SQLite back to local DateTime.
  DateTime toLocalDateTime() => DateTime.parse(this).toLocal();
}
