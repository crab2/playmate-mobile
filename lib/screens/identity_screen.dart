import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../features/account/account_models.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

Future<void> showIdentityPrompt(BuildContext context) async {
  final proceed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: OriginColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: OriginColors.border),
      ),
      icon: const Icon(
        Icons.shield_outlined,
        color: OriginColors.accent,
        size: 36,
      ),
      title: const Text('请先完成实名认证'),
      content: const Text('此操作需要核验本人身份和年龄。你也可以稍后在「我的 → 身份」中完成认证。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text(
            '暂不实名',
            style: TextStyle(color: OriginColors.secondary),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('去实名认证'),
        ),
      ],
    ),
  );
  if (proceed == true && context.mounted) {
    await pushScreen(context, const IdentityScreen());
  }
}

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
  bool loading = true;
  RealnameSummary? summary;
  String? error;
  late final ClubState club;
  late final NoticeSession? owner;
  bool initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    club = ClubScope.of(context);
    owner = club.noticeSession;
    if (club.isLive) {
      _load();
    } else {
      loading = false;
    }
  }

  Future<void> _load() async {
    try {
      final result = await club.refreshRealname();
      if (mounted) setState(() => summary = result);
    } catch (failure) {
      if (mounted) {
        setState(
          () => error = failure is ApiError ? failure.message : '暂时无法获取实名状态',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    idController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (state.isLive && (owner == null || state.noticeSession != owner)) {
      return const DetailScaffold(
        title: '实名认证',
        body: Center(child: Text('请重新登录后再进行认证')),
      );
    }
    final verified = state.realNameVerified;
    final failed = summary?.status == RealnameStatus.failed;
    final heroColor = verified
        ? TwitchDiscoveryColors.supportMint
        : OriginColors.accent;

    return DetailScaffold(
      title: '实名认证',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  verified ? OriginColors.mintWash : OriginColors.limeWash,
                  OriginColors.surface,
                ],
              ),
              border: Border.all(
                color: verified
                    ? OriginColors.infoBorder
                    : OriginColors.limeSoftBorder,
              ),
              boxShadow: const [
                BoxShadow(
                  color: OriginColors.cardShadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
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
                  verified
                      ? '实名认证已完成'
                      : failed
                      ? '认证未通过'
                      : '完成身份核验',
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  verified
                      ? '身份核验已通过，请返回原页面继续操作。'
                      : '请使用本人的姓名和身份证号码，仅限年满 18 周岁的用户认证。',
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
          const SizedBox(height: 16),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (state.isLive && summary == null) ...[
            Text(error ?? '暂时无法获取实名状态'),
            TextButton(
              onPressed: () {
                setState(() {
                  loading = true;
                  error = null;
                });
                _load();
              },
              child: const Text('重新加载'),
            ),
          ] else if (verified) ...[
            if (summary != null && summary!.realNameMasked.isNotEmpty)
              TwitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('真实姓名    ${summary!.realNameMasked}'),
                    const SizedBox(height: 12),
                    Text('身份证号    ${summary!.idCardNoMasked}'),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: '返回',
              onPressed: () => Navigator.maybePop(context),
            ),
          ] else ...[
            if (!state.isLive)
              const TwitchNoticeBanner(
                message: '演示环境仅在本地模拟核验，请勿填写真实身份信息。',
                tone: OriginColors.secondary,
                icon: Icons.info_outline_rounded,
              ),
            if (failed || error != null)
              TwitchNoticeBanner(
                message:
                    error ??
                    (summary!.verifyRemark.isEmpty
                        ? '请核对本人姓名和身份证号码后重新提交。'
                        : summary!.verifyRemark),
                tone: OriginColors.warning,
                icon: Icons.info_outline_rounded,
              ),
            const TwitchSectionHeader(
              title: '实名信息',
              accent: OriginColors.accent,
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameController,
                    textInputAction: TextInputAction.next,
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
                    enableSuggestions: false,
                    autocorrect: false,
                    enabled: !verifying,
                    decoration: const InputDecoration(
                      labelText: '身份证号码',
                      hintText: '请输入身份证号码，末位可为 X',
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
                      '我同意将姓名和身份证号码提交给平台及核验服务商，用于实名认证和年龄核验。',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    onChanged: verifying
                        ? null
                        : (value) =>
                              setState(() => authorized = value ?? false),
                  ),
                  const SizedBox(height: 10),
                  PrimaryButton(
                    label: verifying
                        ? '正在核验…'
                        : failed
                        ? '重新提交'
                        : '开始核验',
                    icon: Icons.verified_user_outlined,
                    onPressed: verifying || !authorized ? null : _verify,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _verify() async {
    if (verifying || !authorized || club.noticeSession != owner) return;
    final name = nameController.text.trim();
    final id = idController.text.trim().toUpperCase();
    if (name.isEmpty ||
        name.length > 64 ||
        !RegExp(r'^(?:\d{15}|\d{17}[0-9X])$').hasMatch(id)) {
      showOriginMessage(context, '请检查姓名和身份证号码格式');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      verifying = true;
      error = null;
    });
    try {
      if (!club.isLive) {
        club.bindIdentity();
      } else {
        final result = await club.submitRealname(
          name,
          id,
          retry: summary?.status == RealnameStatus.failed,
        );
        if (!mounted) return;
        summary = result;
        if (result.status == RealnameStatus.unverified) {
          error = '未获取到认证结果，请刷新后重试';
        }
      }
      if (club.realNameVerified) {
        nameController.clear();
        idController.clear();
      }
    } catch (failure) {
      if (!mounted || club.noticeSession != owner) return;
      error = failure is ApiError ? failure.message : '提交失败，请稍后重试';
      // A timed-out submission may already have created a profile.
      try {
        summary = await club.refreshRealname();
      } catch (_) {
        summary = null;
      }
    } finally {
      if (mounted) setState(() => verifying = false);
    }
  }
}
