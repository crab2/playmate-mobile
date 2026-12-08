import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class IdentityScreen extends StatefulWidget {
  const IdentityScreen({super.key});

  @override
  State<IdentityScreen> createState() => _IdentityScreenState();
}

class _IdentityScreenState extends State<IdentityScreen> {
  final nameController = TextEditingController();
  final idController = TextEditingController();
  bool authorized = false;
  bool verifying = false;

  @override
  void dispose() {
    nameController.dispose();
    idController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final verified = state.realNameVerified;
    final heroColor = verified
        ? TwitchDiscoveryColors.supportMint
        : TwitchDiscoveryColors.violet;

    return DetailScaffold(
      title: '实名认证',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  heroColor.withValues(alpha: .16),
                  TwitchDiscoveryColors.cardGlass,
                ],
              ),
              border: Border.all(color: heroColor.withValues(alpha: .55)),
              boxShadow: [
                BoxShadow(
                  color: heroColor.withValues(alpha: .14),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: heroColor.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: heroColor.withValues(alpha: .55)),
                  ),
                  child: Icon(
                    verified
                        ? Icons.verified_user_rounded
                        : Icons.shield_outlined,
                    color: heroColor,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  verified ? '实名认证已完成' : '完成身份核验',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  verified
                      ? '你可以提交需求、充值并完成订单支付。'
                      : '根据服务与支付规则，下单前需完成实名和年龄核验。',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const TwitchSectionHeader(
            title: '核验流程',
            accent: TwitchDiscoveryColors.supportMint,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: const Column(
              children: [
                _IdentityStep(
                  number: '1',
                  title: '实名信息',
                  subtitle: '核对姓名与身份证号码',
                  showDivider: true,
                ),
                _IdentityStep(
                  number: '2',
                  title: '活体核身',
                  subtitle: '通过官方核身服务确认本人操作',
                  showDivider: true,
                ),
                _IdentityStep(
                  number: '3',
                  title: '年龄分级',
                  subtitle: '按法规执行未成年人付费限制',
                ),
              ],
            ),
          ),
          if (!verified && !state.isLive) ...[
            const TwitchSectionHeader(
              title: '实名信息',
              accent: OriginColors.signal,
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameController,
                    enabled: !verifying,
                    decoration: const InputDecoration(
                      labelText: '真实姓名',
                      hintText: '请输入本人姓名',
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: idController,
                    enabled: !verifying,
                    decoration: const InputDecoration(
                      labelText: '身份证号码',
                      hintText: '仅用于本次身份核验',
                      prefixIcon: Icon(
                        Icons.credit_card_rounded,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    value: authorized,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      '我已阅读并同意个人信息处理授权书',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    onChanged: verifying
                        ? null
                        : (value) => setState(() => authorized = value ?? false),
                  ),
                  const SizedBox(height: 10),
                  PrimaryButton(
                    label: verifying ? '正在核验…' : '开始核验',
                    icon: Icons.face_retouching_natural_rounded,
                    onPressed: verifying || !authorized ? null : _verify,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          TwitchNoticeBanner(
            message: state.isLive
                ? '真实核身下一期接入。未完成实名的账号无法在服务端下单或支付。'
                : '演示环境不会上传真实身份信息，核验流程由本地 Mock 完成。',
            tone: OriginColors.secondary,
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }

  Future<void> _verify() async {
    final state = ClubScope.of(context);
    if (state.isLive) {
      showOriginMessage(context, '真实核身下一期接入，当前不会写入实名状态');
      return;
    }
    if (nameController.text.trim().length < 2 ||
        idController.text.trim().length < 15) {
      showOriginMessage(context, '请填写完整的姓名和身份证号码');
      return;
    }
    setState(() => verifying = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    ClubScope.of(context).bindIdentity();
    setState(() => verifying = false);
    showOriginMessage(context, '实名认证已完成');
  }
}

class _IdentityStep extends StatelessWidget {
  const _IdentityStep({
    required this.number,
    required this.title,
    required this.subtitle,
    this.showDivider = false,
  });

  final String number;
  final String title;
  final String subtitle;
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
              color: TwitchDiscoveryColors.supportMint.withValues(alpha: .14),
              border: Border.all(
                color: TwitchDiscoveryColors.supportMint.withValues(alpha: .48),
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: TwitchDiscoveryColors.supportMint,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
