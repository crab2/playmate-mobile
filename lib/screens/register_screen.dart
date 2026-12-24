import 'dart:async';

import '../widgets/auth_puzzle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/auth/auth_fields.dart';
import '../features/auth/auth_models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'profile_edit_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final mobileController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();
  final codeController = TextEditingController();
  String sendToken = '';
  int retryAfter = 0;
  Timer? timer;
  bool sending = false;
  bool submitting = false;
  bool agreed = false;
  RegistrationAgreements? agreements;
  bool loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _loadAgreements();
    }
  }

  bool _started = false;

  Future<void> _loadAgreements() async {
    setState(() {
      loading = true;
      agreed = false;
      agreements = null;
    });
    try {
      final docs = await ClubScope.of(context).registrationAgreements();
      if (mounted) setState(() => agreements = docs);
    } catch (_) {
      // The inline retry button stays available when either document fails.
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _link(String title, RegistrationDocument doc) => TextButton(
    style: TextButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
    ),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: SelectableText('版本 ${doc.version}\n\n${doc.text}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    ),
    child: Text('《$title》', style: const TextStyle(fontSize: 12.5)),
  );

  bool obscurePassword = true;
  bool obscureConfirm = true;
  String error = '';

  @override
  void dispose() {
    timer?.cancel();
    mobileController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    codeController.dispose();
    super.dispose();
  }

  void _changeMobile(String value) {
    setState(() {
      if (error.isNotEmpty) error = '';
      if (sendToken.isNotEmpty || retryAfter > 0) {
        sendToken = '';
        retryAfter = 0;
        codeController.clear();
        timer?.cancel();
      }
    });
  }

  void _tickFrom(int seconds) {
    timer?.cancel();
    setState(() => retryAfter = seconds);
    timer = Timer.periodic(const Duration(seconds: 1), (item) {
      if (retryAfter <= 1) {
        item.cancel();
        if (mounted) setState(() => retryAfter = 0);
      } else if (mounted) {
        setState(() => retryAfter -= 1);
      }
    });
  }

  Future<void> _sendCode() async {
    final mobile = mobileController.text.trim();
    if (!AuthFields.isRegisterMobile(mobile)) {
      setState(() => error = '请输入正确的 11 位手机号');
      return;
    }
    setState(() {
      error = '';
      sending = true;
    });
    try {
      final delivery = await runWithAuthPuzzle(
        context,
        (state, proof) => state.sendRegisterCode(mobile, proof: proof),
      );
      if (!mounted) return;
      setState(() => sendToken = delivery.sendToken);
      _tickFrom(
        delivery.retryAfterSeconds < 1 ? 1 : delivery.retryAfterSeconds,
      );
      showOriginMessage(context, '短信验证码已发送，请注意查收');
    } on ApiError catch (err) {
      if (!mounted) return;
      if ((err.retryAfterSeconds ?? 0) > 0) _tickFrom(err.retryAfterSeconds!);
      setState(() => error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => error = '验证码发送失败，请稍后重试');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _submit() async {
    final mobile = mobileController.text.trim();
    final password = passwordController.text;
    final confirm = confirmController.text;
    final code = codeController.text.trim();
    if (!AuthFields.isRegisterMobile(mobile)) {
      setState(() => error = '请输入正确的 11 位手机号');
      return;
    }
    if (sendToken.isEmpty) {
      setState(() => error = '请先获取短信验证码');
      return;
    }
    if (!AuthFields.isSmsCode(code)) {
      setState(() => error = '请输入 6 位短信验证码');
      return;
    }
    if (!AuthFields.isRegisterPassword(password)) {
      setState(() => error = '密码需为 8–20 位且同时包含字母和数字');
      return;
    }
    if (password != confirm) {
      setState(() => error = '两次输入的密码不一致');
      return;
    }
    final docs = agreements;
    if (docs == null || !agreed) {
      setState(() => error = '请先阅读并同意用户服务协议和隐私政策');
      return;
    }
    setState(() {
      error = '';
      submitting = true;
    });
    try {
      await ClubScope.of(context).register(
        RegisterCommand(
          mobile: mobile,
          password: password,
          confirmPassword: confirm,
          sendToken: sendToken,
          verificationCode: code,
          requestNo: const Uuid().v4(),
          agreementAccepted: agreed,
          agreements: docs,
        ),
      );
      if (!mounted) return;
      final savedProfile = await pushScreen<bool>(
        context,
        const ProfileEditScreen(mode: ProfileEditMode.onboarding),
      );
      if (!mounted) return;
      showOriginMessage(
        context,
        savedProfile == true ? '个人资料已保存' : '之后可在“我的 → 编辑资料”继续编辑',
      );
      Navigator.of(context).pop(true);
    } on ApiError catch (err) {
      if (!mounted) return;
      if (err.code.toString() == '1002091102') {
        await _loadAgreements();
        if (!mounted) return;
      }
      setState(() => error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => error = '注册失败，请稍后重试');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clubName = ClubScope.of(context).isLive ? '俱乐部' : '起源电竞';
    final validMobile = AuthFields.isRegisterMobile(
      mobileController.text.trim(),
    );
    return DetailScaffold(
      title: '注册$clubName账号',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          const TwitchNoticeBanner(
            title: '安全注册说明',
            message: '手机号和密码仅用于登录及账号安全验证，注册后可预约服务、查看订单与会员权益。',
            tone: TwitchDiscoveryColors.supportMint,
            icon: Icons.verified_user_outlined,
          ),
          const TwitchSectionHeader(
            title: '填写注册信息',
            accent: OriginColors.accent,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: mobileController,
                  enabled: !sending && !submitting,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  decoration: const InputDecoration(
                    labelText: '手机号码',
                    hintText: '请输入本人 11 位手机号…',
                    prefixIcon: Icon(
                      Icons.phone_iphone_rounded,
                      size: 19,
                      color: OriginColors.secondary,
                    ),
                  ),
                  onChanged: _changeMobile,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: codeController,
                        enabled: !submitting,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: (_) {
                          if (error.isNotEmpty) setState(() => error = '');
                        },
                        decoration: const InputDecoration(
                          labelText: '短信验证码',
                          hintText: '6 位验证码',
                          prefixIcon: Icon(
                            Icons.sms_outlined,
                            size: 19,
                            color: OriginColors.secondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed:
                            sending ||
                                submitting ||
                                retryAfter > 0 ||
                                !validMobile
                            ? null
                            : _sendCode,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          foregroundColor: OriginColors.accent,
                          side: BorderSide(
                            color: validMobile && retryAfter == 0
                                ? OriginColors.accent.withValues(alpha: .55)
                                : TwitchDiscoveryColors.pillBorder,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          sending
                              ? '发送中…'
                              : retryAfter > 0
                              ? '${retryAfter}s 后重发'
                              : '获取验证码',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordController,
                  enabled: !submitting,
                  obscureText: obscurePassword,
                  maxLength: 20,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: (_) {
                    if (error.isNotEmpty) setState(() => error = '');
                  },
                  decoration: InputDecoration(
                    labelText: '设置登录密码',
                    hintText: '8–20 位，需包含字母和数字…',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      size: 19,
                      color: OriginColors.secondary,
                    ),
                    suffixIcon: IconButton(
                      tooltip: obscurePassword ? '显示密码' : '隐藏密码',
                      onPressed: () =>
                          setState(() => obscurePassword = !obscurePassword),
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  enabled: !submitting,
                  obscureText: obscureConfirm,
                  maxLength: 20,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: (_) {
                    if (error.isNotEmpty) setState(() => error = '');
                  },
                  decoration: InputDecoration(
                    labelText: '确认登录密码',
                    hintText: '请再次输入登录密码…',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.lock_reset_rounded,
                      size: 19,
                      color: OriginColors.secondary,
                    ),
                    suffixIcon: IconButton(
                      tooltip: obscureConfirm ? '显示密码' : '隐藏密码',
                      onPressed: () =>
                          setState(() => obscureConfirm = !obscureConfirm),
                      icon: Icon(
                        obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                if (loading)
                  const Text('正在加载协议…')
                else if (agreements == null)
                  TextButton(
                    onPressed: _loadAgreements,
                    child: const Text('协议加载失败，点击重试'),
                  )
                else
                  Row(
                    children: [
                      Checkbox(
                        value: agreed,
                        semanticLabel: '我已阅读并同意用户服务协议和隐私政策',
                        onChanged: submitting
                            ? null
                            : (value) => setState(() {
                                agreed = value ?? false;
                                error = '';
                              }),
                      ),
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              '我已阅读并同意',
                              style: TextStyle(fontSize: 12.5),
                            ),
                            _link('用户服务协议', agreements!.user),
                            const Text('和', style: TextStyle(fontSize: 12.5)),
                            _link('隐私政策', agreements!.privacy),
                          ],
                        ),
                      ),
                    ],
                  ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  TwitchNoticeBanner(
                    message: error,
                    tone: OriginColors.danger,
                    icon: Icons.error_outline_rounded,
                  ),
                ],
                const SizedBox(height: 16),
                PrimaryButton(
                  label: submitting ? '正在注册…' : '完成注册',
                  icon: Icons.person_add_alt_1_rounded,
                  onPressed: submitting || sending || agreements == null
                      ? null
                      : _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
