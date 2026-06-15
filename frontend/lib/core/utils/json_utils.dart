double readDouble(Map<String, dynamic> json, String key,
    [double fallback = 0]) {
  final value = json[key];
  if (value is num) return value.toDouble();
  return fallback;
}

int readInt(Map<String, dynamic> json, String key, [int fallback = 0]) {
  final value = json[key];
  if (value is num) return value.toInt();
  return fallback;
}

String readString(Map<String, dynamic> json, String key,
    [String fallback = '']) {
  final value = json[key];
  if (value is String) return value;
  return fallback;
}

DateTime? readDateTimeOrNull(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

DateTime readDateTime(Map<String, dynamic> json, String key) {
  return readDateTimeOrNull(json, key) ?? DateTime.now().toUtc();
}

Map<String, dynamic> readMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> readMapList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}
