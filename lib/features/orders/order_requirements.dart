import 'dart:convert';

import '../../core/models.dart';

List<String> parseRequirementSelections(String value) {
  if (value.trim().isEmpty) return [];
  try {
    final decoded = jsonDecode(value);
    if (decoded is List) return decoded.map((item) => '$item').toList();
  } on FormatException {
    // Old saved forms used display separators instead of a JSON array.
  }
  return value
      .split(RegExp(r'[,，、|;；\n]+'))
      .where((v) => v.isNotEmpty)
      .toList();
}

String? validateRequirement(ServiceRequirementField field, String raw) {
  final value = raw.trim();
  final type = field.type.toUpperCase();
  final options = List.generate(field.options.length, field.valueAt);
  if ((type == 'SELECT' || type == 'MULTI_SELECT') && options.isEmpty) {
    return '${field.label}暂无可选项，请联系俱乐部';
  }
  if (value.isEmpty) return field.required ? '请填写${field.label}' : null;
  if (type == 'SELECT' && !options.contains(value)) {
    return '请选择有效的${field.label}';
  }
  if (type == 'MULTI_SELECT') {
    final values = parseRequirementSelections(value);
    if (values.isEmpty && field.required) return '请至少选择一项${field.label}';
    if (values.any((item) => !options.contains(item))) {
      return '${field.label}包含已失效选项，请重新选择';
    }
  }
  if (type == 'NUMBER' && !(num.tryParse(value)?.isFinite ?? false)) {
    return '${field.label}必须填写有效数字';
  }
  if (type == 'BOOLEAN' && value != 'true' && value != 'false') {
    return '请选择${field.label}';
  }
  if (type == 'DATETIME') {
    final parsed = DateTime.tryParse(value);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2})?$').hasMatch(value) ||
        parsed == null ||
        !parsed.toIso8601String().startsWith(value)) {
      return '请选择有效的${field.label}';
    }
  }
  if (field.maxLength != null && value.length > field.maxLength!) {
    return '${field.label}不能超过 ${field.maxLength} 个字符';
  }
  if (field.validationPattern?.isNotEmpty ?? false) {
    try {
      if (!RegExp(field.validationPattern!).hasMatch(value)) {
        return '${field.label}格式不正确';
      }
    } on FormatException {
      return '${field.label}校验规则不可用，请联系俱乐部';
    }
  }
  return null;
}
