int asInt(dynamic value, [int fallback = 0]) {
  if (value == null || value == '') return fallback;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString().trim()) ?? fallback;
}

double asDouble(dynamic value, [double fallback = 0]) {
  if (value == null || value == '') return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim()) ?? fallback;
}

String asString(dynamic value, [String fallback = '']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

String asId(dynamic value, [String fallback = '']) {
  return asString(value, fallback);
}

bool asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value == 1 || value == '1' || value == 'true') return true;
  if (value == 0 || value == '0' || value == 'false') return false;
  return fallback;
}

List<String> asStringList(dynamic value) {
  if (value is! List) return const [];
  return value
      .map((item) {
        if (item is Map) {
          final json = asJsonMap(item);
          return asString(
            json['label'],
            asString(json['value'], asString(json['name'])),
          );
        }
        return asString(item);
      })
      .where((item) => item.isNotEmpty)
      .toList();
}

Map<String, dynamic> asJsonMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, item) => MapEntry(key.toString(), item));
  return const {};
}
