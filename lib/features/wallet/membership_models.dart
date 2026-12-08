import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';

class MemberBenefits {
  const MemberBenefits(
    this.level,
    this.badge,
    this.perks,
    this.nextLevel, {
    this.growthFen = '',
    this.thresholdFen = '',
  });

  final String level, badge, nextLevel, growthFen, thresholdFen;
  final List<String> perks;

  // The service reports exact fen, including fractions. 100 fen = one point.
  static String points(String fen) {
    final parts = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(fen);
    if (parts == null) return '—';
    final units = parts[1]!.padLeft(3, '0');
    final split = units.length - 2;
    final fraction = (units.substring(split) + (parts[2] ?? '')).replaceFirst(
      RegExp(r'0+$'),
      '',
    );
    return units.substring(0, split) + (fraction.isEmpty ? '' : '.$fraction');
  }

  double? get progress {
    final growth = double.tryParse(growthFen);
    final threshold = double.tryParse(thresholdFen);
    if (growth == null ||
        !growth.isFinite ||
        threshold == null ||
        !threshold.isFinite ||
        threshold <= 0) {
      return null;
    }
    return (growth / threshold).clamp(0.0, 1.0);
  }

  static const demo = MemberBenefits(
    '普通玩家（演示）',
    '',
    [],
    '1星会员',
    growthFen: '0',
    thresholdFen: '100000',
  );
}

class MemberCard {
  const MemberCard({
    required this.name,
    required this.status,
    required this.expired,
    required this.remaining,
    required this.frozen,
    required this.expiresAt,
  });

  factory MemberCard.fromJson(Map<String, dynamic> json) {
    final principal = _amount(json['principalAmount']);
    final bonus = _amount(json['bonusAmount']);
    return MemberCard(
      name: asString(json['name'], '会员卡'),
      status: int.tryParse(asString(json['status'])),
      expired: asBool(json['expired']),
      remaining: principal != null && bonus != null ? principal + bonus : null,
      frozen: _amount(json['frozenAmount']),
      expiresAt: asString(json['expiresAt']),
    );
  }

  final String name, expiresAt;
  final int? status;
  final bool expired;
  final BigInt? remaining, frozen;

  static BigInt? _amount(dynamic raw) {
    final value = asString(raw);
    if (value.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(value)) {
      throw const ApiError('会员卡金额格式异常', kind: ApiErrorKind.protocol);
    }
    return BigInt.parse(value);
  }

  BigInt? get available {
    if (status == 2 || expired) return BigInt.zero;
    if (status != 1 || remaining == null || frozen == null) return null;
    final value = remaining! - frozen!;
    return value.isNegative ? BigInt.zero : value;
  }

  String get statusLabel {
    if (status == 2) return '已撤销';
    if (expired) return '已过期';
    if (status != 1 || remaining == null) return '状态待确认';
    if (remaining == BigInt.zero) return '已用完';
    if (available == BigInt.zero) return '冻结中';
    return '使用中';
  }
}

class MemberCardOverview {
  const MemberCardOverview(this.total, this.deck);
  final int total;
  final List<MemberCard> deck;
}
