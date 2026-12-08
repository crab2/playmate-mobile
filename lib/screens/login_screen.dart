import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/auth/auth_fields.dart';
import '../features/auth/auth_models.dart';
import '../features/auth/remembered_account_store.dart';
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
  bool remember = true;
  bool submitting = false;
  bool brandLoading = true;
  String error = '';
  ClubBrand? brand;
  String? brandError;

  RememberedAccountStore get _remembered =>
      RememberedAccountStore(ClubScope.of(context).tenantCode);

  bool get _brandDisabled => brand?.disabled == true;

  bool get _loginBlocked => brandLoading || brand == null || _brandDisabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bootstrap();
    });
  }

  @override
  void dispose() {
    mobileController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final remembered = await _remembered.read();
    if (mounted && remembered.isNotEmpty) {
      mobileController.text = remembered;
    }
    await _loadBrand();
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
        brandError = result.disabled ? '当前俱乐部已关闭，暂不可登录' : null;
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
      await ClubScope.of(context).login(mobile: mobile, password: password);
      if (remember) {
        await _remembered.write(mobile);
      } else {
        await _remembered.clear();
      }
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
    final title = brand?.displayName.isNotEmpty == true
        ? brand!.displayName
        : state.isLive
        ? '俱乐部'
        : '起源电竞';
    final hasBrandFailure = brandError != null || _brandDisabled;
    final subtitle = brandLoading
        ? '正在同步店铺品牌信息…'
        : hasBrandFailure
        ? (brandError ?? '当前俱乐部已关闭，暂不可登录')
        : '使用已注册手机号登录俱乐部账号';

    return DetailScaffold(
      title: '登录',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: hasBrandFailure
                    ? const [Color(0xDC2A151B), Color(0xDC111822)]
                    : const [Color(0xDC1B1630), Color(0xDC111822)],
              ),
              border: Border.all(
                color: hasBrandFailure
                    ? OriginColors.danger.withValues(alpha: .55)
                    : TwitchDiscoveryColors.violet.withValues(alpha: .52),
              ),
              boxShadow: [
                BoxShadow(
                  color:
                      (hasBrandFailure
                              ? OriginColors.danger
                              : TwitchDiscoveryColors.violet)
                          .withValues(alpha: .16),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                if (hasBrandFailure)
                  const SizedBox.square(
                    dimension: 58,
                    child: Icon(
                      Icons.gpp_bad_rounded,
                      color: OriginColors.danger,
                      size: 30,
                    ),
                  )
                else
                  const OriginBrandMark(size: 58),
                const SizedBox(height: 12),
                Text(
                  brandLoading ? '正在加载…' : title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: hasBrandFailure
                        ? OriginColors.danger
                        : OriginColors.secondary,
                    fontSize: 12.5,
                    fontWeight: hasBrandFailure
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                if (brandLoading) ...[
                  const SizedBox(height: 12),
                  const ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                    child: LinearProgressIndicator(minHeight: 3),
                  ),
                ],
                if (!brandLoading && brand == null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loadBrand,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('重新加载店铺信息'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      foregroundColor: OriginColors.signal,
                      side: BorderSide(
                        color: OriginColors.signal.withValues(alpha: .55),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const TwitchSectionHeader(
            title: '账号登录',
            accent: OriginColors.signal,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: mobileController,
                  enabled: !_loginBlocked && !submitting,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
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
                const SizedBox(height: 12),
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
                const SizedBox(height: 4),
                CheckboxListTile(
                  value: remember,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    '记住当前账号',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    '仅保存手机号，不保存密码',
                    style: TextStyle(fontSize: 11.5, color: OriginColors.muted),
                  ),
                  onChanged: _loginBlocked
                      ? null
                      : (value) => setState(() => remember = value ?? true),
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
                  label: submitting
                      ? '正在登录…'
                      : brandLoading
                      ? '正在同步店铺…'
                      : '登录',
                  icon: Icons.login_rounded,
                  onPressed: submitting || _loginBlocked ? null : _submit,
                ),
              ],
            ),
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
                    : () => pushScreen(context, const ResetPasswordScreen()),
                style: TextButton.styleFrom(
                  foregroundColor: OriginColors.secondary,
                ),
                child: const Text('忘记密码？'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '登录即代表你同意《用户服务协议》和《隐私政策》',
            textAlign: TextAlign.center,
            style: TextStyle(color: OriginColors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
