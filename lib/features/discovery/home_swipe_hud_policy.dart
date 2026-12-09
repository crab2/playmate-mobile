import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 首页「上滑心愿匹配」引导 HUD 的持久化状态记录。
class HomeSwipeHudRecord {
  const HomeSwipeHudRecord({
    this.showCount = 0,
    this.lastShownAt,
    this.mastered = false,
    this.wishMatchVisitCount = 0,
  });

  final int showCount;
  final DateTime? lastShownAt;
  final bool mastered;
  final int wishMatchVisitCount;

  HomeSwipeHudRecord copyWith({
    int? showCount,
    DateTime? lastShownAt,
    bool? mastered,
    int? wishMatchVisitCount,
  }) {
    return HomeSwipeHudRecord(
      showCount: showCount ?? this.showCount,
      lastShownAt: lastShownAt ?? this.lastShownAt,
      mastered: mastered ?? this.mastered,
      wishMatchVisitCount: wishMatchVisitCount ?? this.wishMatchVisitCount,
    );
  }

  Map<String, Object?> toJson() => {
    'showCount': showCount,
    'lastShownAtMs': lastShownAt?.millisecondsSinceEpoch,
    'mastered': mastered,
    'wishMatchVisitCount': wishMatchVisitCount,
  };

  factory HomeSwipeHudRecord.fromJson(Map<String, dynamic> json) {
    final rawShowCount = json['showCount'];
    final rawLastShownMs = json['lastShownAtMs'];
    final rawMastered = json['mastered'];
    final rawVisits = json['wishMatchVisitCount'];

    final showCount = rawShowCount is num && rawShowCount >= 0
        ? rawShowCount.toInt()
        : 0;
    final lastShownAt = rawLastShownMs is num && rawLastShownMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(rawLastShownMs.toInt())
        : null;
    final mastered = rawMastered is bool ? rawMastered : false;
    final wishMatchVisitCount = rawVisits is num && rawVisits >= 0
        ? rawVisits.toInt()
        : 0;

    return HomeSwipeHudRecord(
      showCount: showCount,
      lastShownAt: lastShownAt,
      mastered: mastered,
      wishMatchVisitCount: wishMatchVisitCount,
    );
  }
}

/// 引导记录读写接口，便于生产环境持久化与测试隔离。
abstract interface class HomeSwipeHudStorage {
  Future<HomeSwipeHudRecord> read();
  Future<void> write(HomeSwipeHudRecord record);
}

/// 内存存储实现（用于单测或无需持久化的本地演示状态）。
class InMemoryHomeSwipeHudStorage implements HomeSwipeHudStorage {
  InMemoryHomeSwipeHudStorage([HomeSwipeHudRecord? initial])
    : _record = initial ?? const HomeSwipeHudRecord();

  HomeSwipeHudRecord _record;

  @override
  Future<HomeSwipeHudRecord> read() async => _record;

  @override
  Future<void> write(HomeSwipeHudRecord record) async {
    _record = record;
  }
}

/// 基于 SharedPreferences 的轻量持久化实现。
class SharedPrefsHomeSwipeHudStorage implements HomeSwipeHudStorage {
  const SharedPrefsHomeSwipeHudStorage({
    this.prefsKey = defaultPrefsKey,
    this.ioTimeout = const Duration(seconds: 2),
  });

  static const String defaultPrefsKey = 'origin.home.swipe_wish_hud.v1';

  final String prefsKey;
  final Duration ioTimeout;

  @override
  Future<HomeSwipeHudRecord> read() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(ioTimeout);
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty) return const HomeSwipeHudRecord();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return HomeSwipeHudRecord.fromJson(decoded);
      }
    } catch (error) {
      debugPrint('HomeSwipeHudStorage.read: $error');
    }
    return const HomeSwipeHudRecord();
  }

  @override
  Future<void> write(HomeSwipeHudRecord record) async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(ioTimeout);
      await prefs
          .setString(prefsKey, jsonEncode(record.toJson()))
          .timeout(ioTimeout);
    } catch (error) {
      debugPrint('HomeSwipeHudStorage.write: $error');
    }
  }
}

/// 首页「上滑心愿匹配」引导 HUD 展示频控规则：
/// 1. 单次会话最多展示 1 次：同一会话内展示过或已切入次屏后，返回首屏/切换底部 Tab 均不再重复触发；
/// 2. 学会即毕业：通过上滑手势或点击胶囊进入「心愿匹配」即永久停止自动弹出；仅点顶部标签主动进入累计满 2 次亦永久毕业；
/// 3. 24 小时冷却期：未触发上滑时，两次引导至少间隔 24 小时（同一天内多次冷启动不重复打扰）；
/// 4. 历史上限 3 次：累计曝光达到 3 次后自动永久收起，避免长期打扰老用户。
class HomeSwipeHudPolicy {
  HomeSwipeHudPolicy({
    HomeSwipeHudStorage? storage,
    DateTime Function()? now,
    this.maxLifetimeShows = 3,
    this.cooldown = const Duration(hours: 24),
    this.maxWishMatchVisitsBeforeMastery = 2,
  }) : _storage = storage ?? InMemoryHomeSwipeHudStorage(),
       _now = now ?? DateTime.now;

  final HomeSwipeHudStorage _storage;
  final DateTime Function() _now;
  final int maxLifetimeShows;
  final Duration cooldown;
  final int maxWishMatchVisitsBeforeMastery;

  HomeSwipeHudRecord _record = const HomeSwipeHudRecord();
  bool _shownThisSession = false;
  bool _suppressedThisSession = false;
  Future<void> _writeChain = Future<void>.value();

  HomeSwipeHudRecord get record => _record;
  bool get shownThisSession => _shownThisSession;
  bool get suppressedThisSession => _suppressedThisSession;

  Future<void> load() async {
    _record = await _storage.read();
  }

  /// 判断当前时机是否满足「上滑心愿匹配」自动展示条件。
  bool shouldAutoShow({
    required bool isHomeActive,
    required int pageIndex,
    required bool disableAnimations,
  }) {
    if (!isHomeActive || pageIndex != 0 || disableAnimations) return false;
    if (_shownThisSession || _suppressedThisSession) return false;
    if (_record.mastered) return false;
    if (_record.showCount >= maxLifetimeShows) return false;

    final lastShown = _record.lastShownAt;
    if (lastShown != null && _now().difference(lastShown) < cooldown) {
      return false;
    }
    return true;
  }

  /// 记录本次会话已触发展示，更新历史计数与冷却时间戳。
  void markShown() {
    _shownThisSession = true;
    _updateRecord(
      _record.copyWith(
        showCount: _record.showCount + 1,
        lastShownAt: _now(),
      ),
    );
  }

  /// 记录用户进入了「心愿匹配」次屏：
  /// - 若通过上滑手势或点击引导胶囊进入，立即永久毕业；
  /// - 若通过顶部标签进入，本会话停止再提示，且累计进入达上限后同样永久毕业。
  void markWishMatchEntered({required bool viaSwipeOrHud}) {
    _suppressedThisSession = true;
    final nextVisits = _record.wishMatchVisitCount + 1;
    final shouldMaster =
        _record.mastered ||
        viaSwipeOrHud ||
        nextVisits >= maxWishMatchVisitsBeforeMastery;
    _updateRecord(
      _record.copyWith(
        mastered: shouldMaster,
        wishMatchVisitCount: nextVisits,
      ),
    );
  }

  /// 用户主动划动或切走页面打断引导时，仅抑制当前会话后续再次触发。
  void suppressForSession() {
    _suppressedThisSession = true;
  }

  Future<void> flush() => _writeChain;

  void _updateRecord(HomeSwipeHudRecord next) {
    _record = next;
    _writeChain = _writeChain
        .then((_) => _storage.write(next))
        .catchError((Object _) {});
  }
}
