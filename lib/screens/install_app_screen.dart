import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../widgets/origin_brand_mark.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class InstallAppScreen extends StatelessWidget {
  const InstallAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: '俱乐部 APP',
      scene: BackdropScene.home,
      body: ListView(
        padding: pagePadding,
        children: [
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
                color: OriginColors.signal.withValues(alpha: .55),
              ),
              boxShadow: [
                BoxShadow(
                  color: OriginColors.signal.withValues(alpha: .12),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                const OriginBrandMark(size: 62),
                const SizedBox(height: 14),
                const Text(
                  '起源电竞俱乐部',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '完整语音开黑、服务验收与对局复盘体验',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const TwitchSectionHeader(
            title: '安装步骤',
            accent: TwitchDiscoveryColors.supportMint,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: const Column(
              children: [
                _InstallStep(
                  number: '1',
                  text: '联系俱乐部客服获取对应平台安装包',
                  showDivider: true,
                ),
                _InstallStep(number: '2', text: '登录同一手机号后同步订单与余额'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const TwitchNoticeBanner(
            message: '请仅通过俱乐部官方客服获取安装包，不要安装来源不明的应用。',
            tone: OriginColors.secondary,
            icon: Icons.verified_user_outlined,
          ),
        ],
      ),
    );
  }
}

class _InstallStep extends StatelessWidget {
  const _InstallStep({
    required this.number,
    required this.text,
    this.showDivider = false,
  });

  final String number;
  final String text;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFF202B38))),
            )
          : null,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: OriginColors.signal.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: OriginColors.signal.withValues(alpha: .42),
              ),
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: OriginColors.signal,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: OriginColors.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
