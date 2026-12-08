import 'api/api_error.dart';

/// Published quantities have at most six decimal places. Keep step and price
/// arithmetic exact even on Flutter Web (where integers are JS numbers).
class PurchaseQuantity {
  const PurchaseQuantity._(this.min, this.max, this.step);
  final BigInt min, max, step;
  static final scale = BigInt.from(1000000);
  static final safeAmount = BigInt.from(9007199254740991);
  static final single = PurchaseQuantity._(scale, scale, scale);

  factory PurchaseQuantity.fromJson(Map<String, dynamic> data) {
    final min = parse(data['min']),
        max = parse(data['max']),
        step = parse(data['step']);
    if (min == null ||
        max == null ||
        step == null ||
        min <= BigInt.zero ||
        max < min ||
        step <= BigInt.zero ||
        (max - min) % step != BigInt.zero) {
      throw const ApiError('购买数量规则无效，请刷新服务详情', kind: ApiErrorKind.protocol);
    }
    return PurchaseQuantity._(min, max, step);
  }

  static BigInt? parse(Object? value) {
    final match = RegExp(r'^(\d+)(?:\.(\d{1,6}))?$').firstMatch('$value');
    if (match == null) return null;
    return BigInt.parse(match[1]!) * scale +
        BigInt.parse((match[2] ?? '').padRight(6, '0'));
  }

  bool allows(BigInt value) =>
      value >= min && value <= max && (value - min) % step == BigInt.zero;

  // Keep the exact decimal if JSON's native number cannot round-trip it.
  static Object wireValue(BigInt value) {
    final text = format(value);
    final number = num.tryParse(text);
    return number != null && parse(number) == value ? number : text;
  }

  static String format(BigInt value) {
    final frac = (value % scale)
        .toString()
        .padLeft(6, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '${value ~/ scale}${frac.isEmpty ? '' : '.$frac'}';
  }

  int? total(int price, BigInt value, int extra) {
    if (price <= 0 || extra < 0 || !allows(value)) return null;
    final product = BigInt.from(price) * value;
    if (product % scale != BigInt.zero) return null;
    final amount = product ~/ scale + BigInt.from(extra);
    return amount <= safeAmount ? amount.toInt() : null;
  }
}
