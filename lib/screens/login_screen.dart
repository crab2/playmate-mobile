import '../widgets/auth_puzzle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/auth/auth_fields.dart';
import '../features/auth/auth_models.dart';
import '../widgets/origin_brand_mark.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'register_screen.dart';
import 'reset_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final mobileController = TextEditingController();
  final passwordController = TextEditingController();
  bool obscure = true;
  bool submitting = false;
  bool brandLoading = true;
  String error = '';
  ClubBrand? brand;
  String? brandError;

  bool get _brandDisabled => brand?.disabled == true;

  bool get _loginBlocked => brandLoading || brand == null || _brandDisabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBrand();
    });
  }

  @override
  void dispose() {
    mobileController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadBrand() async {
    setState(() {
      brandLoading = true;
      brandError = null;
    });
    try {
      final result = await ClubScope.of(context).loadBrand();
      if (!mounted) return;
      setState(() {
        brand = result;
        brandLoading = false;
      });
    } on ApiError catch (err) {
      if (!mounted) return;
      setState(() {
        brand = null;
        brandLoading = false;
        brandError = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        brand = null;
        brandLoading = false;
        brandError = '店铺品牌信息暂不可用';
      });
    }
  }

  Future<void> _submit() async {
    final mobile = mobileController.text.trim();
    final password = passwordController.text;
    if (_loginBlocked) {
      setState(() {
        error = _brandDisabled ? '当前俱乐部已关闭，暂不可登录' : '店铺品牌信息加载中或暂不可用';
      });
      return;
    }
    if (!AuthFields.isLoginMobile(mobile)) {
      setState(() => error = '请输入已注册的 11 位手机号码');
      return;
    }
    if (!AuthFields.isLoginPassword(password)) {
      setState(() => error = '登录密码长度应为 4–32 位');
      return;
    }
    setState(() {
      error = '';
      submitting = true;
    });
    try {
      await runWithAuthPuzzle(
        context,
        (state, proof) =>
            state.login(mobile: mobile, password: password, proof: proof),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiError catch (err) {
      if (!mounted) return;
      setState(() => error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => error = '登录失败，请稍后重试');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _openRegister() async {
    final registered = await pushScreen<bool>(context, const RegisterScreen());
    if (!mounted) return;
    if (registered == true && ClubScope.of(context).authenticated) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final name = brand?.displayName ?? '';
    final slogan = brand?.brandSlogan ?? '';
    final brandSubtitle = slogan.isEmpty ? '使用已注册手机号登录俱乐部账号' : slogan;
    final statusMessage = _brandDisabled ? '当前俱乐部已关闭，暂不可登录' : brandError;
    final hasBrandFailure = statusMessage != null;
    final subtitle = brandLoading
        ? '正在同步店铺品牌信息…'
        : statusMessage ?? brandSubtitle;

    return AppFrame(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AppBackdrop(
          scene: BackdropScene.profile,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 40,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: '返回',
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back_rounded, size: 20),
                          style: IconButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            backgroundColor: OriginColors.surface.withValues(
                              alpha: .88,
                            ),
                            foregroundColor: OriginColors.text,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                color: OriginColors.border,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: hasBrandFailure
                            ? Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: OriginColors.dangerSoft,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: OriginColors.dangerBorder,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.gpp_bad_rounded,
                                  color: OriginColors.danger,
                                  size: 30,
                                ),
                              )
                            : const OriginBrandMark(size: 58),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        brandLoading ? '正在加载…' : (name.isEmpty ? '俱乐部' : name),
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 26,
                          height: 1.18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: hasBrandFailure
                              ? OriginColors.danger
                              : OriginColors.secondary,
                          fontSize: 13.5,
                          height: 1.45,
                          fontWeight: hasBrandFailure
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (brandLoading) ...[
                        const SizedBox(height: 14),
                        const ClipRRect(
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                          child: LinearProgressIndicator(minHeight: 3),
                        ),
                      ],
                      if (!brandLoading && brand == null) ...[
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _loadBrand,
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('重新加载店铺信息'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 42),
                              foregroundColor: OriginColors.accent,
                              side: BorderSide(
                                color: OriginColors.accent.withValues(
                                  alpha: .52,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),
                      TextField(
                        controller: mobileController,
                        enabled: !_loginBlocked && !submitting,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        autofillHints: null,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(11),
                        ],
                        onChanged: (_) {
                          if (error.isNotEmpty) setState(() => error = '');
                        },
                        decoration: const InputDecoration(
                          labelText: '手机号码',
                          hintText: '请输入注册手机号…',
                          prefixIcon: Icon(
                            Icons.phone_iphone_rounded,
                            size: 19,
                            color: OriginColors.secondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: passwordController,
                        enabled: !_loginBlocked && !submitting,
                        obscureText: obscure,
                        maxLength: 32,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (!submitting && !_loginBlocked) _submit();
                        },
                        autofillHints: const [AutofillHints.password],
                        onChanged: (_) {
                          if (error.isNotEmpty) setState(() => error = '');
                        },
                        decoration: InputDecoration(
                          labelText: '登录密码',
                          hintText: '请输入登录密码…',
                          counterText: '',
                          prefixIcon: const Icon(
                            Icons.lock_outline_rounded,
                            size: 19,
                            color: OriginColors.secondary,
                          ),
                          suffixIcon: IconButton(
                            tooltip: obscure ? '显示密码' : '隐藏密码',
                            onPressed: _loginBlocked
                                ? null
                                : () => setState(() => obscure = !obscure),
                            icon: Icon(
                              obscure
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
                      const SizedBox(height: 22),
                      PrimaryButton(
                        label: submitting
                            ? '正在登录…'
                            : brandLoading
                            ? '正在同步店铺…'
                            : '登录',
                        icon: Icons.login_rounded,
                        onPressed: submitting || _loginBlocked ? null : _submit,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (state.playerRegisterEnabled)
                            TextButton(
                              onPressed: _loginBlocked ? null : _openRegister,
                              child: const Text('手机号注册'),
                            )
                          else
                            const SizedBox.shrink(),
                          const Spacer(),
                          TextButton(
                            onPressed: _loginBlocked
                                ? null
                                : () => pushScreen(
                                    context,
                                    const ResetPasswordScreen(),
                                  ),
                            style: TextButton.styleFrom(
                              foregroundColor: OriginColors.secondary,
                            ),
                            child: const Text('忘记密码？'),
                          ),
                        ],
                      ),
                      const Spacer(),
                      const SizedBox(height: 20),
                      const Text(
                        '登录即代表你同意《用户服务协议》和《隐私政策》',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
