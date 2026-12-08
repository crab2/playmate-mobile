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

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final mobileController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();
  final codeController = TextEditingController();
  bool submitting = false;
  bool obscurePassword = true;
  bool obscureConfirm = true;
  String error = '';

  @override
  void dispose() {
    mobileController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final mobile = mobileController.text.trim();
    final password = passwordController.text;
    final confirm = confirmController.text;
    final code = codeController.text.trim();
    if (!AuthFields.isLoginMobile(mobile)) {
      setState(() => error = '请先输入正确的注册手机号');
      return;
    }
    if (code.isEmpty) {
      setState(() => error = '请输入短信验证码');
      return;
    }
    if (!AuthFields.isRegisterPassword(password)) {
      setState(() => error = '新密码需为 8–20 位，且同时包含字母和数字');
      return;
    }
    if (password != confirm) {
      setState(() => error = '两次输入的密码不一致');
      return;
    }
    setState(() {
      error = '';
      submitting = true;
    });
    try {
      await ClubScope.of(context).resetPassword(
        ResetPasswordCommand(
          mobile: mobile,
          password: password,
          confirmPassword: confirm,
          verificationCode: code,
          requestNo: const Uuid().v4(),
        ),
      );
      if (!mounted) return;
      showOriginMessage(context, '密码已重置，请使用新密码登录');
      Navigator.of(context).pop();
    } on ApiError catch (err) {
      if (!mounted) return;
      setState(() => error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => error = '密码重置失败，请稍后重试');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: '重置密码',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          const TwitchNoticeBanner(
            title: '找回与重置密码',
            message: '输入注册手机号与收到的短信验证码，设置 8–20 位包含字母和数字的新密码。',
            tone: TwitchDiscoveryColors.companionViolet,
            icon: Icons.lock_reset_rounded,
          ),
          const TwitchSectionHeader(
            title: '身份校验与新密码',
            accent: OriginColors.signal,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: mobileController,
                  enabled: !submitting,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  onChanged: (_) {
                    if (error.isNotEmpty) setState(() => error = '');
                  },
                  decoration: const InputDecoration(
                    labelText: '手机号',
                    hintText: '请输入注册手机号…',
                    prefixIcon: Icon(
                      Icons.phone_iphone_rounded,
                      size: 19,
                      color: OriginColors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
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
                    hintText: '请输入 6 位验证码…',
                    prefixIcon: Icon(
                      Icons.sms_outlined,
                      size: 19,
                      color: OriginColors.secondary,
                    ),
                  ),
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
                    labelText: '新密码',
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
                  onSubmitted: (_) {
                    if (!submitting) _submit();
                  },
                  onChanged: (_) {
                    if (error.isNotEmpty) setState(() => error = '');
                  },
                  decoration: InputDecoration(
                    labelText: '确认新密码',
                    hintText: '请再次输入新密码…',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.check_circle_outline_rounded,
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
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  TwitchNoticeBanner(
                    message: error,
                    tone: OriginColors.danger,
                    icon: Icons.error_outline_rounded,
                  ),
                ],
                const SizedBox(height: 18),
                PrimaryButton(
                  label: submitting ? '正在提交…' : '重置密码',
                  icon: Icons.lock_reset_rounded,
                  onPressed: submitting ? null : _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
