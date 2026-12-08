import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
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
    final gateContent = ListView(
      padding: pagePadding,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.companionViolet,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xDC1C1630), Color(0xDC111822)],
            ),
            border: Border.all(
              color: TwitchDiscoveryColors.violet.withValues(alpha: .55),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x289146FF),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.violet.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: TwitchDiscoveryColors.violet.withValues(alpha: .5),
                  ),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: TwitchDiscoveryColors.violetText,
                  size: 30,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '请先登录',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '登录后即可查看订单、消息和账户信息',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              const Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TwitchFrostedStatPill(
                    icon: Icons.receipt_long_rounded,
                    iconColor: OriginColors.signal,
                    label: '实时订单进度',
                  ),
                  TwitchFrostedStatPill(
                    icon: Icons.headset_mic_rounded,
                    iconColor: TwitchDiscoveryColors.supportMint,
                    label: '1 对 1 语音沟通',
                  ),
                  TwitchFrostedStatPill(
                    icon: Icons.diamond_rounded,
                    iconColor: TwitchDiscoveryColors.violetText,
                    label: '余额与会员权益',
                  ),
                ],
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: '登录 / 注册',
                icon: Icons.login_rounded,
                onPressed: () => pushScreen(context, const LoginScreen()),
              ),
            ],
          ),
        ),
      ],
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
