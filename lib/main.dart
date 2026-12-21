import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import 'core/app_container.dart';
import 'core/app_state.dart';
import 'core/theme.dart';
import 'screens/main_shell.dart';
import 'widgets/order_service_completion_reminder.dart';
import 'widgets/origin_brand_mark.dart';
import 'widgets/origin_ui.dart';
import 'widgets/voice_room_floating_bubble.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw the first Flutter frame before awaiting secure storage or tenant HTTP.
  runApp(const OriginClubBootstrap());
}

class OriginClubBootstrap extends StatefulWidget {
  @Preview(name: '玩家端首页（手机测试环境）', size: Size(390, 844))
  const OriginClubBootstrap({super.key, this.boot});

  final Future<AppContainer> Function()? boot;

  @override
  State<OriginClubBootstrap> createState() => _OriginClubBootstrapState();
}

class OriginClubApp extends StatefulWidget {
  const OriginClubApp({super.key, this.state});

  final ClubState? state;

  @override
  State<OriginClubApp> createState() => _OriginClubAppState();
}

class _OriginClubBootstrapState extends State<OriginClubBootstrap> {
  ClubState? _state;
  Object? _error;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    _state?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      debugPrint('[bootstrap] start');
      final boot = widget.boot ?? AppContainer.bootstrap;
      final container = await boot();
      debugPrint('[bootstrap] container ready');
      if (!mounted) return;
      setState(() {
        _error = null;
        _state = ClubState(container: container);
      });
    } catch (error, stack) {
      debugPrint('[bootstrap] failed: $error\n$stack');
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      _starting = false;
    }
  }

  void _retry() {
    setState(() => _error = null);
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state != null) {
      return OriginClubApp(state: state);
    }
    return MaterialApp(
      title: '起源电竞',
      debugShowCheckedModeBanner: false,
      theme: OriginTheme.light(),
      home: _error == null
          ? const _AppLoadingView()
          : _AppBootstrapErrorView(onRetry: _retry),
    );
  }
}

class _AppLoadingView extends StatefulWidget {
  const _AppLoadingView();

  @override
  State<_AppLoadingView> createState() => _AppLoadingViewState();
}

class _AppLoadingViewState extends State<_AppLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return AppBackdrop(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              key: const Key('app-loading'),
              mainAxisSize: MainAxisSize.min,
              children: [
                const OriginBrandMark(size: 78),
                const SizedBox(height: 22),
                Text('起源电竞', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 7),
                Text(
                  'ORIGIN ESPORTS · 玩家端',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: OriginColors.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 28),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: OriginColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OriginColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: OriginColors.cardShadow,
                        blurRadius: 14,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: accent,
                            backgroundColor: accent.withValues(alpha: .14),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            '正在连接俱乐部…',
                            style: TextStyle(
                              color: OriginColors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        FadeTransition(
                          opacity: CurvedAnimation(
                            parent: _pulse,
                            curve: Curves.easeInOut,
                          ),
                          child: const Text(
                            '同步中',
                            style: TextStyle(
                              color: OriginColors.info,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text('正在准备服务目录和账户信息', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppBootstrapErrorView extends StatelessWidget {
  const _AppBootstrapErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppBackdrop(
      child: Padding(
        padding: pagePadding,
        child: Center(
          child: Surface(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('启动失败', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('无法完成初始化，请检查网络后重试', textAlign: TextAlign.center),
                const SizedBox(height: 18),
                PrimaryButton(
                  key: const Key('app-loading-retry'),
                  label: '重试',
                  icon: Icons.refresh_rounded,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OriginClubAppState extends State<OriginClubApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final ClubState _state;
  late final bool _ownsState;
  late final AppLifecycleListener _lifecycle;
  late final OrderServiceCompletionReminder _serviceReminder;

  @override
  void initState() {
    super.initState();
    _ownsState = widget.state == null;
    _state = widget.state ?? ClubState();
    _serviceReminder = OrderServiceCompletionReminder(_state);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _state.refreshAllUnreadCounts(invalidated: true);
        _state.loadOrders(silent: true);
        _state.appleRecharge?.recoverQuietly();
      },
    );
    _state.start();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _serviceReminder.dispose();
    if (_ownsState) _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClubScope(
      notifier: _state,
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        navigatorObservers: [_serviceReminder],
        title: '起源电竞',
        debugShowCheckedModeBanner: false,
        theme: OriginTheme.light(),
        builder: (context, child) => VoiceRoomFloatingOverlay(
          navigatorKey: _navigatorKey,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const MainShell(),
      ),
    );
  }
}
