import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_brand_mark.dart';
import '../widgets/origin_ui.dart';
import 'login_screen.dart';

Future<bool> ensureSignedIn(BuildContext context) async {
  final state = ClubScope.of(context);
  if (!state.isLive || state.authenticated) return true;
  final ok = await pushScreen<bool>(context, const LoginScreen());
  if (!context.mounted) return false;
  return ok == true && ClubScope.of(context).authenticated;
}

class SignedInGate extends StatelessWidget {
  const SignedInGate({
    super.key,
    required this.child,
    required this.title,
    required this.subtitle,
    this.safeTop = true,
    this.scene = BackdropScene.general,
    this.isActive = true,
    this.transparentBackdrop = false,
  });

  final Widget child;
  final String title;
  final String subtitle;
  final bool safeTop;
  final BackdropScene scene;
  final bool isActive;
  final bool transparentBackdrop;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (!state.isLive || state.authenticated) return child;
    final gateContent = Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          const Align(
            alignment: Alignment.centerLeft,
            child: OriginBrandMark(size: 52),
          ),
          const SizedBox(height: 18),
          const Text(
            '请先登录',
            style: TextStyle(
              color: OriginColors.text,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle.isNotEmpty ? subtitle : '登录后即可查看订单、消息和账户信息',
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          PrimaryButton(
            label: '登录 / 注册',
            icon: Icons.login_rounded,
            onPressed: () => pushScreen(context, const LoginScreen()),
          ),
        ],
      ),
    );
    if (transparentBackdrop) {
      return safeTop ? SafeArea(bottom: false, child: gateContent) : gateContent;
    }
    return AppBackdrop(
      safeTop: safeTop,
      scene: scene,
      isActive: isActive,
      child: gateContent,
    );
  }
}
