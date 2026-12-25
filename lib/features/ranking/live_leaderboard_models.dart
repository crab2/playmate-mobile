import '../../core/api/json_codec.dart';

/// 俱乐部实时榜单：单个已配置榜种定义（如 HONOR / GIFT_POPULARITY / SERVICE_HEAT / REPUTATION）。
class LiveLeaderboardTrack {
  const LiveLeaderboardTrack({
    required this.code,
    required this.name,
    required this.subjectType,
    required this.sort,
  });

  final String code;
  final String name;
  final String subjectType;
  final int sort;

  factory LiveLeaderboardTrack.fromJson(Map<String, dynamic> dto, int index) {
    final code = asString(dto['code']).toUpperCase();
    return LiveLeaderboardTrack(
      code: code,
      name: asString(dto['name'], defaultLeaderboardTrackName(code)),
      subjectType: asString(
        dto['subjectType'],
        code == 'HONOR' ? 'PLAYER' : 'PLAYMATE',
      ).toUpperCase(),
      sort: asInt(dto['sort'], index),
    );
  }
}

/// 俱乐部实时榜单：单个已开启周期定义（DAY / WEEK / MONTH）。
class LiveLeaderboardPeriod {
  const LiveLeaderboardPeriod({
    required this.code,
    required this.name,
    required this.sort,
  });

  final String code;
  final String name;
  final int sort;

  factory LiveLeaderboardPeriod.fromJson(Map<String, dynamic> dto, int index) {
    final code = asString(dto['code']).toUpperCase();
    return LiveLeaderboardPeriod(
      code: code,
      name: asString(dto['name'], defaultLeaderboardPeriodName(code)),
      sort: asInt(dto['sort'], _defaultPeriodSort(code, index)),
    );
  }
}

/// 俱乐部实时榜单：当前生效策略元数据。
class LiveLeaderboardStrategy {
  const LiveLeaderboardStrategy({
    required this.id,
    required this.displayTitle,
    required this.subtitle,
    required this.skinKey,
    required this.startTime,
    required this.endTimeExclusive,
    required this.periods,
    required this.topN,
    required this.displayMode,
    required this.reputationMinSamples,
    required this.tracks,
  });

  final String id;
  final String displayTitle;
  final String subtitle;
  final String skinKey;
  final String startTime;
  final String endTimeExclusive;
  final List<LiveLeaderboardPeriod> periods;
  final int topN;
  final String displayMode;
  final int reputationMinSamples;
  final List<LiveLeaderboardTrack> tracks;

  bool get isExactMode => displayMode.toUpperCase() != 'TIER';

  factory LiveLeaderboardStrategy.fromJson(Map<String, dynamic> dto) {
    final rawPeriods = (dto['periods'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final periods = [
      for (var i = 0; i < rawPeriods.length; i++)
        LiveLeaderboardPeriod.fromJson(asJsonMap(rawPeriods[i]), i),
    ]..sort((a, b) => a.sort.compareTo(b.sort));

    final rawTracks = (dto['tracks'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final tracks = [
      for (var i = 0; i < rawTracks.length; i++)
        LiveLeaderboardTrack.fromJson(asJsonMap(rawTracks[i]), i),
    ]..sort((a, b) => a.sort.compareTo(b.sort));

    final parsedTopN = asInt(dto['topN'], 20);
    return LiveLeaderboardStrategy(
      id: asId(dto['id']),
      displayTitle: asString(dto['displayTitle'], '俱乐部榜单'),
      subtitle: asString(dto['subtitle']),
      skinKey: asString(dto['skinKey']),
      startTime: asString(dto['startTime']),
      endTimeExclusive: asString(dto['endTimeExclusive']),
      periods: List.unmodifiable(periods),
      topN: parsedTopN.clamp(3, 100),
      displayMode: asString(dto['displayMode'], 'EXACT').toUpperCase(),
      reputationMinSamples: asInt(dto['reputationMinSamples']),
      tracks: List.unmodifiable(tracks),
    );
  }
}

/// 俱乐部实时榜单：单条上榜成员记录。
class LiveLeaderboardRow {
  const LiveLeaderboardRow({
    required this.publicRank,
    required this.subjectType,
    required this.displayName,
    required this.avatarUrl,
    required this.playmateProfileId,
    required this.metricText,
    required this.exactMetricValue,
    required this.metricUnitName,
    required this.tierCode,
    required this.tierName,
    this.sampleCount,
    this.completedOrderCount,
    this.positiveRateBp,
    this.averageScore = '',
    this.reachedTime = '',
  });

  final int publicRank;
  final String subjectType;
  final String displayName;
  final String avatarUrl;
  final String playmateProfileId;
  final String metricText;
  final String exactMetricValue;
  final String metricUnitName;
  final String tierCode;
  final String tierName;
  final int? sampleCount;
  final int? completedOrderCount;
  final int? positiveRateBp;
  final String averageScore;
  final String reachedTime;

  String get monogram {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return '';
    return String.fromCharCode(trimmed.runes.first);
  }

  bool get isPlaymate =>
      subjectType.toUpperCase() == 'PLAYMATE' || playmateProfileId.isNotEmpty;

  /// 仅陪玩师主体行且具备有效档案编号时允许跳转公开陪玩主页；王牌榜玩家行不提供资料跳转。
  bool get canOpenPlaymateProfile =>
      subjectType.toUpperCase() != 'PLAYER' && playmateProfileId.isNotEmpty;

  /// 优先展示服务端按当前租户生成的 metricText；
  /// 缺失时仅在礼物两榜且存在精确非负整数值时使用结构化单位或租户货币配置补齐，
  /// 不在客户端硬编码租户货币名，TIER 模式绝不推导精确成绩。
  String resolvedMetricText({
    required String trackCode,
    required String playerCurrencyName,
    required String providerCurrencyName,
  }) {
    final primary = metricText.trim();
    if (primary.isNotEmpty) return primary;

    final normalizedTrack = trackCode.toUpperCase();
    final isCurrencyTrack =
        normalizedTrack == 'HONOR' || normalizedTrack == 'GIFT_POPULARITY';
    final formattedExact = formatExactMetricString(exactMetricValue);
    if (isCurrencyTrack && formattedExact != null) {
      final fallbackUnit = normalizedTrack == 'HONOR'
          ? playerCurrencyName.trim()
          : providerCurrencyName.trim();
      final unit = metricUnitName.trim().isNotEmpty
          ? metricUnitName.trim()
          : fallbackUnit;
      return unit.isNotEmpty ? '$formattedExact $unit' : formattedExact;
    }

    final tier = tierName.trim();
    if (tier.isNotEmpty) return tier;
    return '';
  }

  factory LiveLeaderboardRow.fromJson(Map<String, dynamic> dto) {
    final rawExact = dto['exactMetricValue'];
    final exactStr = rawExact == null ? '' : rawExact.toString().trim();
    return LiveLeaderboardRow(
      publicRank: asInt(dto['publicRank']),
      subjectType: asString(dto['subjectType']).toUpperCase(),
      displayName: asString(dto['displayName']),
      avatarUrl: asString(dto['avatarUrl']),
      playmateProfileId: asId(dto['playmateProfileId']),
      metricText: asString(dto['metricText']),
      exactMetricValue: exactStr,
      metricUnitName: asString(dto['metricUnitName']),
      tierCode: asString(dto['tierCode']),
      tierName: asString(dto['tierName']),
      sampleCount: _nullableInt(dto['sampleCount']),
      completedOrderCount: _nullableInt(dto['completedOrderCount']),
      positiveRateBp: _nullableInt(dto['positiveRateBp']),
      averageScore: asString(dto['averageScore']),
      reachedTime: asString(dto['reachedTime']),
    );
  }
}

/// 俱乐部实时榜单：某周期下单个榜种的预览或完整分页数据。
class LiveLeaderboardBoard {
  const LiveLeaderboardBoard({
    this.strategy,
    required this.periodType,
    required this.periodName,
    this.periodStartTime = '',
    this.periodEndTimeExclusive = '',
    required this.trackCode,
    required this.trackName,
    this.ruleSummary = '',
    this.asOf = '',
    required this.rows,
    this.total = 0,
    this.mySummary,
  });

  final LiveLeaderboardStrategy? strategy;
  final String periodType;
  final String periodName;
  final String periodStartTime;
  final String periodEndTimeExclusive;
  final String trackCode;
  final String trackName;
  final String ruleSummary;
  final String asOf;
  final List<LiveLeaderboardRow> rows;
  final int total;
  final LiveLeaderboardRow? mySummary;

  factory LiveLeaderboardBoard.fromPreviewJson(Map<String, dynamic> dto) {
    final periodType = asString(dto['periodType']).toUpperCase();
    final trackCode = asString(dto['trackCode']).toUpperCase();
    final parsedRows = _parseRows(dto['rows']);
    return LiveLeaderboardBoard(
      periodType: periodType,
      periodName: asString(
        dto['periodName'],
        defaultLeaderboardPeriodName(periodType),
      ),
      trackCode: trackCode,
      trackName: asString(
        dto['trackName'],
        defaultLeaderboardTrackName(trackCode),
      ),
      ruleSummary: asString(dto['ruleSummary']),
      asOf: asString(dto['asOf']),
      rows: parsedRows.rows,
      total: parsedRows.total,
    );
  }

  factory LiveLeaderboardBoard.fromPageJson(Map<String, dynamic> dto) {
    final periodType = asString(dto['periodType']).toUpperCase();
    final trackCode = asString(dto['trackCode']).toUpperCase();
    final parsedRows = _parseRows(dto['rows']);
    final strategyMap = dto['strategy'] is Map
        ? asJsonMap(dto['strategy'])
        : const <String, dynamic>{};
    final mySummaryMap = dto['mySummary'] is Map
        ? asJsonMap(dto['mySummary'])
        : const <String, dynamic>{};

    return LiveLeaderboardBoard(
      strategy: strategyMap.isNotEmpty
          ? LiveLeaderboardStrategy.fromJson(strategyMap)
          : null,
      periodType: periodType,
      periodName: asString(
        dto['periodName'],
        defaultLeaderboardPeriodName(periodType),
      ),
      periodStartTime: asString(dto['periodStartTime']),
      periodEndTimeExclusive: asString(dto['periodEndTimeExclusive']),
      trackCode: trackCode,
      trackName: asString(
        dto['trackName'],
        defaultLeaderboardTrackName(trackCode),
      ),
      ruleSummary: asString(dto['ruleSummary']),
      asOf: asString(dto['asOf']),
      rows: parsedRows.rows,
      total: parsedRows.total,
      mySummary: mySummaryMap.isNotEmpty
          ? LiveLeaderboardRow.fromJson(mySummaryMap)
          : null,
    );
  }
}

/// 俱乐部实时榜单：`/client/leaderboard/home-preview` 与 `/client/leaderboard/summary` 响应。
class LiveLeaderboardSummary {
  const LiveLeaderboardSummary({
    required this.configured,
    this.strategy,
    this.asOf = '',
    required this.leaderboards,
  });

  final bool configured;
  final LiveLeaderboardStrategy? strategy;
  final String asOf;
  final List<LiveLeaderboardBoard> leaderboards;

  /// 解析当前默认展示周期：
  /// 与 PC 端保持一致，若同时开启日/周/月 3 个周期则默认展示周榜（WEEK），
  /// 否则取策略已开启周期列表的首项；缺少策略元数据时从预览榜单推断。
  String get defaultPeriodCode {
    final periods = strategy?.periods ?? const <LiveLeaderboardPeriod>[];
    if (periods.length == 3 && periods.any((p) => p.code == 'WEEK')) {
      return 'WEEK';
    }
    if (periods.isNotEmpty) return periods.first.code;
    if (leaderboards.any((b) => b.periodType == 'WEEK')) return 'WEEK';
    if (leaderboards.isNotEmpty) return leaderboards.first.periodType;
    return '';
  }

  /// 获取指定周期下按策略顺序排列的全部已配置榜；即使某榜 0 行也保留整张榜。
  List<LiveLeaderboardBoard> boardsForPeriod(String periodType) {
    final normalizedPeriod = periodType.toUpperCase();
    final previewByTrack = <String, LiveLeaderboardBoard>{};
    for (final board in leaderboards) {
      if (normalizedPeriod.isEmpty || board.periodType == normalizedPeriod) {
        previewByTrack.putIfAbsent(board.trackCode, () => board);
      }
    }

    final tracks = strategy?.tracks ?? const <LiveLeaderboardTrack>[];
    if (tracks.isNotEmpty) {
      final periodMeta = strategy?.periods
          .where((p) => p.code == normalizedPeriod)
          .firstOrNull;
      final resolvedPeriodName =
          periodMeta?.name ?? defaultLeaderboardPeriodName(normalizedPeriod);
      return [
        for (final track in tracks)
          previewByTrack[track.code] ??
              LiveLeaderboardBoard(
                periodType: normalizedPeriod,
                periodName: resolvedPeriodName,
                trackCode: track.code,
                trackName: track.name,
                rows: const [],
                total: 0,
              ),
      ];
    }

    return previewByTrack.values.toList(growable: false);
  }

  /// 首页默认周期榜单预览卡片序列（单周期去重，防止周榜/月榜同时平铺重复）。
  List<LiveLeaderboardBoard> get homePreviewBoards {
    if (!configured) return const [];
    return boardsForPeriod(defaultPeriodCode);
  }

  factory LiveLeaderboardSummary.fromJson(Map<String, dynamic> dto) {
    final configured = asBool(dto['configured']);
    final strategyMap = dto['strategy'] is Map
        ? asJsonMap(dto['strategy'])
        : const <String, dynamic>{};
    final rawBoards = (dto['leaderboards'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => LiveLeaderboardBoard.fromPreviewJson(asJsonMap(item)))
        .toList(growable: false);

    return LiveLeaderboardSummary(
      configured: configured,
      strategy: strategyMap.isNotEmpty
          ? LiveLeaderboardStrategy.fromJson(strategyMap)
          : null,
      asOf: asString(dto['asOf']),
      leaderboards: List.unmodifiable(rawBoards),
    );
  }
}

/// 详情页第 4 名及以后的名次槽位计算（严格遵循后端契约）：
/// - 第 4 ~ min(10, topN) 名保留匿名空席位；
/// - 第 10 名以后仅展示服务端返回的真实成员，不继续伪造空席。
List<int> resolveLiveLeaderboardDetailSlots(
  Iterable<int> realRanks, {
  int? configuredTopN,
}) {
  final topN = (configuredTopN ?? 20).clamp(3, 100);
  final placeholderEnd = topN < 10 ? topN : 10;
  final slots = <int>{
    for (var rank = 4; rank <= placeholderEnd; rank++) rank,
    for (final rank in realRanks)
      if (rank > 10 && rank <= topN) rank,
  };
  final sorted = slots.toList()..sort();
  return sorted;
}

/// 对十进制非负整数字符串按千分位安全格式化（避免 JS/Dart Web 53-bit 精度截断）。
String? formatExactMetricString(String raw) {
  final normalized = raw.trim();
  if (normalized.isEmpty || !RegExp(r'^\d+$').hasMatch(normalized)) {
    return null;
  }
  final buffer = StringBuffer();
  for (var i = 0; i < normalized.length; i++) {
    final fromRight = normalized.length - i;
    if (i > 0 && fromRight % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(normalized[i]);
  }
  return buffer.toString();
}

String defaultLeaderboardTrackName(String trackCode) =>
    switch (trackCode.toUpperCase()) {
      'HONOR' => '王牌榜',
      'GIFT_POPULARITY' => '星光榜',
      'SERVICE_HEAT' => '战报榜',
      'REPUTATION' => '勋章榜',
      _ => trackCode,
    };

String defaultLeaderboardPeriodName(String periodType) =>
    switch (periodType.toUpperCase()) {
      'DAY' => '日榜',
      'WEEK' => '周榜',
      'MONTH' => '月榜',
      _ => periodType,
    };

int _defaultPeriodSort(String code, int fallback) => switch (code) {
  'DAY' => 1,
  'WEEK' => 2,
  'MONTH' => 3,
  _ => fallback + 10,
};

int? _nullableInt(dynamic value) {
  if (value == null || value == '') return null;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString().trim());
}

({List<LiveLeaderboardRow> rows, int total}) _parseRows(dynamic raw) {
  if (raw is List) {
    final rows = raw
        .whereType<Map>()
        .map((item) => LiveLeaderboardRow.fromJson(asJsonMap(item)))
        .toList(growable: false);
    return (rows: List.unmodifiable(rows), total: rows.length);
  }
  if (raw is Map) {
    final map = asJsonMap(raw);
    final list = (map['list'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => LiveLeaderboardRow.fromJson(asJsonMap(item)))
        .toList(growable: false);
    final total = asInt(map['total'], list.length);
    return (rows: List.unmodifiable(list), total: total);
  }
  return (rows: const [], total: 0);
}
