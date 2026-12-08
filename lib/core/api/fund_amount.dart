import 'api_error.dart';

int? readFundAmount(dynamic value) {
  if (value == null || value == '') return null;
  final match = RegExp(r'^([+-]?\d+)(?:\.(0+))?$').firstMatch('$value'.trim());
  final amount = match == null ? null : BigInt.tryParse(match[1]!);
  if (amount == null || amount.abs() > BigInt.from(9007199254740991)) {
    throw const ApiError(
      '服务端返回了无效的整数虚拟币金额，请刷新后重试',
      kind: ApiErrorKind.protocol,
    );
  }
  return amount.toInt();
}
