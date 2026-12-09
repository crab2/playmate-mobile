import 'dart:math' as math;

import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';

class MemberIdentityInfo {
  const MemberIdentityInfo({
    this.levelCode = 0,
    this.levelRank,
    this.name = '',
    this.badgeText = '',
    this.badgeColor = '',
    this.tierIndex,
    this.paidLevelCount,
  });

  final int levelCode;
  final int? levelRank;
  final String name;
  final String badgeText;
  final String badgeColor;
  final int? tierIndex;
  final int? paidLevelCount;
}

class MemberGameBenefit {
  const MemberGameBenefit({
    required this.gameId,
    required this.instruction,
  });

  final String gameId;
  final String instruction;
}

class MemberQrImage {
  const MemberQrImage({
    required this.url,
    required this.caption,
  });

  final String url;
  final String caption;
}

class MemberNextLevelInfo {
  const MemberNextLevelInfo({
    required this.name,
    required this.thresholdExactFen,
    this.levelCode,
    this.levelRank,
    this.badgeText = '',
    this.badgeColor = '',
    this.tierIndex,
    this.paidLevelCount,
    this.discountBps = 10000,
    this.dispatchPriority = 0,
    this.gameBenefits = const [],
    this.customerContact = false,
    this.managerContact = false,
  });

  final int? levelCode;
  final int? levelRank;
  final String name;
  final String badgeText;
  final String badgeColor;
  final int? tierIndex;
  final int? paidLevelCount;
  final String thresholdExactFen;
  final int discountBps;
  final int dispatchPriority;
  final List<MemberGameBenefit> gameBenefits;
  final bool customerContact;
  final bool managerContact;

  String? get discountLabel => MemberBenefits.orderDiscountLabel(discountBps);

  int get perkCount =>
      (badgeText.trim().isNotEmpty ? 1 : 0) +
      (discountLabel != null ? 1 : 0) +
      (dispatchPriority > 0 ? 1 : 0) +
      (customerContact ? 1 : 0) +
      (managerContact ? 1 : 0) +
      gameBenefits.length;

  bool get hasStructuredPerks =>
      badgeText.trim().isNotEmpty ||
      discountLabel != null ||
      dispatchPriority > 0 ||
      customerContact ||
      managerContact;

  MemberIdentityInfo? badgeIdentity(MemberBenefits current) {
    final trimmed = badgeText.trim();
    if (trimmed.isEmpty) return null;
    final rank =
        levelRank ?? levelCode ?? ((current.levelRank ?? current.levelCode) + 1);
    return MemberIdentityInfo(
      levelCode: levelCode ?? math.max(1, rank),
      levelRank: levelRank ?? rank,
      name: name,
      badgeText: trimmed,
      badgeColor: badgeColor.isNotEmpty ? badgeColor : '#7f9fc7',
      tierIndex: tierIndex,
      paidLevelCount: paidLevelCount,
    );
  }
}

class MemberBenefits {
  const MemberBenefits(
    this.level,
    this.badge,
    this.perks,
    this.nextLevel, {
    this.growthFen = '',
    this.thresholdFen = '',
    this.levelCode = 0,
    this.levelRank,
    this.badgeColor = '',
    this.tierIndex,
    this.paidLevelCount,
    this.discountBps = 10000,
    this.dispatchPriority = 0,
    this.gameBenefits = const [],
    this.customerQrImage,
    this.managerQrImage,
    this.nextLevelDetail,
    this.revision = '',
  });

  final String level, badge, nextLevel, growthFen, thresholdFen, badgeColor, revision;
  final int levelCode, discountBps, dispatchPriority;
  final int? levelRank, tierIndex, paidLevelCount;
  final List<String> perks;
  final List<MemberGameBenefit> gameBenefits;
  final MemberQrImage? customerQrImage, managerQrImage;
  final MemberNextLevelInfo? nextLevelDetail;

  static final _fenPattern = RegExp(r'^(\d+)(?:\.(\d+))?$');

  /// 将 100 分 = 1 点成长值精确格式化，与 PC `exactFenDisplay` 一致。
  static String points(String fen) {
    final parts = _fenPattern.firstMatch(fen);
    if (parts == null) return '—';
    final units = parts[1]!.padLeft(3, '0');
    final split = units.length - 2;
    final fraction = (units.substring(split) + (parts[2] ?? '')).replaceFirst(
      RegExp(r'0+$'),
      '',
    );
    return units.substring(0, split) + (fraction.isEmpty ? '' : '.$fraction');
  }

  /// 精确计算距下一级成长值差额，与 PC `growthGap` 一致。
  static String growthGap(String thresholdExactFen, String growthExactFen) {
    final tMatch = _fenPattern.firstMatch(thresholdExactFen.trim());
    final gMatch = _fenPattern.firstMatch(growthExactFen.trim());
    if (tMatch == null || gMatch == null) return '—';
    final tFrac = tMatch[2] ?? '';
    final gFrac = gMatch[2] ?? '';
    final scale = math.max(tFrac.length, gFrac.length);
    final tInt = BigInt.parse(tMatch[1]! + tFrac.padRight(scale, '0'));
    final gInt = BigInt.parse(gMatch[1]! + gFrac.padRight(scale, '0'));
    final diff = tInt > gInt ? tInt - gInt : BigInt.zero;
    final padded = diff.toString().padLeft(scale + 1, '0');
    final rawFen = scale > 0
        ? '${padded.substring(0, padded.length - scale)}.${padded.substring(padded.length - scale)}'
        : padded;
    return points(rawFen);
  }

  /// 格式化折扣，与 JS `discountBps / 1000` 一致（如 `9`、`9.5`）。
  static String formatDiscount(int bps) {
    final scaled = bps / 1000.0;
    if (bps % 1000 == 0) return '${bps ~/ 1000}';
    return scaled
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  static String? orderDiscountLabel(int bps) =>
      bps >= 0 && bps < 10000 ? '订单 ${formatDiscount(bps)} 折' : null;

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

  double get _rawPercent {
    if (nextLevel.isEmpty && nextLevelDetail == null) return 100.0;
    final growth = double.tryParse(growthFen) ?? 0.0;
    final threshold = math.max(1.0, double.tryParse(thresholdFen) ?? 1.0);
    if (!growth.isFinite || !threshold.isFinite) return 0.0;
    return ((growth / threshold) * 100.0).clamp(0.0, 100.0);
  }

  int get percentInt => _rawPercent.round();

  bool get hasMinimalProgress {
    final hasNext = nextLevel.isNotEmpty || nextLevelDetail != null;
    final growth = double.tryParse(growthFen) ?? 0.0;
    return hasNext && growth > 0 && _rawPercent < 1.0;
  }

  String get percentLabel => hasMinimalProgress ? '<1%' : '$percentInt%';

  bool get isMaxLevel =>
      nextLevel.isEmpty && nextLevelDetail == null && levelCode > 0;

  bool get hasIdentityBadge => levelCode > 0 && badge.trim().isNotEmpty;

  String? get discountLabel => orderDiscountLabel(discountBps);

  int get currentPerkCount =>
      (hasIdentityBadge ? 1 : 0) +
      (discountLabel != null ? 1 : 0) +
      (dispatchPriority > 0 ? 1 : 0) +
      (customerQrImage != null ? 1 : 0) +
      (managerQrImage != null ? 1 : 0) +
      gameBenefits.length;

  bool get hasStructuredPerks =>
      hasIdentityBadge ||
      discountLabel != null ||
      dispatchPriority > 0 ||
      customerQrImage != null ||
      managerQrImage != null;

  MemberIdentityInfo get summaryIdentity => MemberIdentityInfo(
    levelCode: levelCode,
    levelRank: levelRank,
    name: level,
    badgeText: badge,
    badgeColor: badgeColor,
    tierIndex: tierIndex,
    paidLevelCount: paidLevelCount,
  );

  static const demo = MemberBenefits(
    '普通玩家（演示）',
    '',
    [],
    '1星会员',
    growthFen: '0',
    thresholdFen: '100000',
    levelCode: 0,
    badgeColor: '#8c8c8c',
    nextLevelDetail: MemberNextLevelInfo(
      levelCode: 1,
      levelRank: 1,
      name: '1星会员',
      badgeText: '1星',
      badgeColor: '#d4b16e',
      tierIndex: 1,
      paidLevelCount: 3,
      thresholdExactFen: '100000',
      discountBps: 9500,
      dispatchPriority: 1,
      customerContact: true,
    ),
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
