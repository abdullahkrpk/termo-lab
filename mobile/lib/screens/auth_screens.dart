import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../state/app_controller.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';
import '../widgets/legal_documents_sheet.dart';

enum _AuthView { login, register, otp, forgotEmail, forgotCode, forgotNew }

enum _OtpPurpose { registerVerify, loginOtp }

class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  _AuthView _view = _AuthView.login;
  _OtpPurpose _otpPurpose = _OtpPurpose.loginOtp;

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureNewPassword = true;
  bool _termsAccepted = false;
  bool _marketingOptIn = false;
  bool _busy = false;

  String? _errorText;
  String? _infoText;
  String? _challengeToken;
  String? _resetToken;
  String? _devOtp;
  int _cooldownSeconds = 60;
  int? _remainingAttempts;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _switchView(_AuthView target, {String? info}) {
    if (!mounted) return;
    _passwordCtrl.clear();
    _newPasswordCtrl.clear();
    _confirmPasswordCtrl.clear();
    _obscurePassword = _obscureNewPassword = true;
    if (target != _AuthView.otp || _otpPurpose != _OtpPurpose.loginOtp) {
      _challengeToken = null;
    }
    if (target != _AuthView.forgotNew) _resetToken = null;
    if (target != _AuthView.otp && target != _AuthView.forgotCode) {
      _devOtp = null;
    }
    if (target == _AuthView.register) {
      _termsAccepted = _marketingOptIn = false;
    }
    setState(() {
      _view = target;
      _errorText = null;
      _infoText = info;
      _remainingAttempts = null;
    });
  }

  String? _previewCode(Map<String, dynamic> response) {
    if (!kDebugMode ||
        !AppConfig.isLocalTestUrl(widget.controller.api.baseUrl)) {
      return null;
    }
    return response['dev_otp'] as String?;
  }

  Future<void> _handleGoogle(String mode) async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.controller.api.checkGoogleStart(mode);
      if (mounted) {
        showAppSnackbar(context, AppConfig.googleUnavailable, isError: true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorText = e.message);
        showAppSnackbar(context, e.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleLogin() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorText = 'E-posta ve şifre alanlarını doldur.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      final res = await widget.controller.api.login(email, password);
      final next = res['next_step'] as String?;
      _cooldownSeconds =
          (res['resend_cooldown_seconds'] as num?)?.toInt() ?? 60;
      _devOtp = _previewCode(res);
      if (next == 'verify_email') {
        _otpPurpose = _OtpPurpose.registerVerify;
        _switchView(
          _AuthView.otp,
          info: 'E-postan henüz doğrulanmamış. Yeni 6 haneli kod gönderildi.',
        );
      } else {
        _challengeToken = res['challenge_token'] as String?;
        _otpPurpose = _OtpPurpose.loginOtp;
        _switchView(
          _AuthView.otp,
          info: 'Giriş doğrulama kodu e-postana gönderildi.',
        );
      }
    } on ApiException catch (e) {
      setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleRegister() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.length < 8) {
      setState(
        () =>
            _errorText = 'Geçerli bir e-posta ve en az 8 karakterli şifre gir.',
      );
      return;
    }
    if (!_termsAccepted) {
      setState(
        () => _errorText =
            'Devam etmek için KVKK ve Kullanım Koşullarını onaylamalısın.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      final res = await widget.controller.api.register(
        email: email,
        password: password,
        termsAccepted: _termsAccepted,
        termsVersion: AppConfig.activeTermsVersion,
        emailMarketingOptIn: _marketingOptIn,
      );
      _cooldownSeconds =
          (res['resend_cooldown_seconds'] as num?)?.toInt() ?? 60;
      _devOtp = _previewCode(res);
      _otpPurpose = _OtpPurpose.registerVerify;
      _switchView(
        _AuthView.otp,
        info: 'Kayıt doğrulama kodu e-postana gönderildi.',
      );
    } on ApiException catch (e) {
      setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleVerifyOtp(String code) async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      Map<String, dynamic> res;
      if (_otpPurpose == _OtpPurpose.registerVerify) {
        res = await widget.controller.api.verifyEmail(
          _emailCtrl.text.trim(),
          code,
        );
      } else {
        res = await widget.controller.api.verifyLoginOtp(
          _challengeToken ?? '',
          code,
        );
      }
      final userJson = res['user'] as Map<String, dynamic>?;
      if (userJson != null) {
        await widget.controller.applyAuthenticatedUser(
          UserProfile.fromJson(userJson),
        );
      } else {
        final me = await widget.controller.api.getMe();
        await widget.controller.applyAuthenticatedUser(me);
      }
    } on ApiException catch (e) {
      setState(() {
        _errorText = e.message;
        _remainingAttempts = e.remainingAttempts;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<int?> _handleResend(String purpose) async {
    setState(() => _errorText = null);
    try {
      final res = await widget.controller.api.resendCode(
        _emailCtrl.text.trim(),
        purpose,
      );
      setState(() {
        _devOtp = _previewCode(res);
        _remainingAttempts = null;
      });
      if (mounted) {
        showAppSnackbar(context, 'Yeni doğrulama kodu gönderildi.');
      }
      return (res['resend_cooldown_seconds'] as num?)?.toInt() ?? 60;
    } on ApiException catch (e) {
      setState(() => _errorText = e.message);
      return e.retryAfterSeconds;
    }
  }

  Future<void> _handleForgotEmail() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _errorText = 'E-posta adresini gir.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final res = await widget.controller.api.forgotPassword(email);
      _cooldownSeconds =
          (res['resend_cooldown_seconds'] as num?)?.toInt() ?? 60;
      _devOtp = _previewCode(res);
      _switchView(
        _AuthView.forgotCode,
        info:
            (res['message'] as String?) ??
            'Eğer bu e-posta sistemde kayıtlıysa 6 haneli doğrulama kodu gönderildi.',
      );
    } on ApiException catch (e) {
      setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleForgotVerifyCode(String code) async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final res = await widget.controller.api.verifyForgotCode(
        _emailCtrl.text.trim(),
        code,
      );
      _resetToken = res['reset_token'] as String?;
      _switchView(
        _AuthView.forgotNew,
        info: 'Kod doğrulandı. Yeni şifreni oluştur.',
      );
    } on ApiException catch (e) {
      setState(() {
        _errorText = e.message;
        _remainingAttempts = e.remainingAttempts;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleForgotSetNewPassword() async {
    final p1 = _newPasswordCtrl.text;
    final p2 = _confirmPasswordCtrl.text;
    if (p1.length < 8) {
      setState(() => _errorText = 'Yeni şifre en az 8 karakter olmalı.');
      return;
    }
    if (p1 != p2) {
      setState(() => _errorText = 'Şifreler eşleşmiyor.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.controller.api.resetPassword(_resetToken ?? '', p1);
      _switchView(
        _AuthView.login,
        info:
            'Şifren güncellendi ve eski oturumların kapatıldı. Yeni şifreni girip giriş doğrulama koduyla giriş yap.',
      );
    } on ApiException catch (e) {
      setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final enteringCode =
        _view == _AuthView.otp || _view == _AuthView.forgotCode;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            maxWidth: 460,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/images/termolab_logo.png',
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        semanticLabel: 'TermoLab logosu',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TermoLab',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            'Isı kaybı ve tesisat hesabı · TS 825 / TS 2164',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: enteringCode && compact ? 12 : 20,
                      vertical: 20,
                    ),
                    child: _buildCurrentView(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentView(BuildContext context) {
    switch (_view) {
      case _AuthView.login:
        return _buildLogin(context);
      case _AuthView.register:
        return _buildRegister(context);
      case _AuthView.otp:
        return _buildOtp(context);
      case _AuthView.forgotEmail:
        return _buildForgotEmail(context);
      case _AuthView.forgotCode:
        return _buildForgotCode(context);
      case _AuthView.forgotNew:
        return _buildForgotNew(context);
    }
  }

  Widget _infoBanner(BuildContext context) {
    if (_infoText == null) return const SizedBox.shrink();
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surface2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: t.border),
        ),
        child: Text(_infoText!, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }

  Widget _errorBanner(BuildContext context) {
    if (_errorText == null) return const SizedBox.shrink();
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.critBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: t.critBorder),
        ),
        child: Text(
          _errorText!,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: t.critText),
        ),
      ),
    );
  }

  Widget _buildLogin(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Giriş yap', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          'E-postanı ve şifreni gir. Ardından e-postana gelen kodu doğrula.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        _infoBanner(context),
        _errorBanner(context),
        OutlinedButton.icon(
          key: const Key('login_google_btn'),
          onPressed: _busy ? null : () => _handleGoogle('login'),
          icon: const Icon(Icons.login_outlined, size: 20),
          label: const Text('Google ile Devam Et'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Divider(color: t.border)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('veya', style: Theme.of(context).textTheme.bodySmall),
            ),
            Expanded(child: Divider(color: t.border)),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('login_email_field'),
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'E-posta',
            hintText: 'ad@ornek.com',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('login_password_field'),
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Şifre',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              tooltip: _obscurePassword ? 'Şifreyi göster' : 'Şifreyi gizle',
            ),
          ),
          onSubmitted: (_) => _handleLogin(),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('forgot_password_link'),
            onPressed: _busy ? null : () => _switchView(_AuthView.forgotEmail),
            child: const Text('Şifremi unuttum'),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('login_submit_btn'),
          onPressed: _busy ? null : _handleLogin,
          child: _busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.onAccent,
                  ),
                )
              : const Text('Giriş yap'),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Hesabın yok mu?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            TextButton(
              key: const Key('go_register_btn'),
              onPressed: _busy ? null : () => _switchView(_AuthView.register),
              child: const Text('Kayıt ol'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRegister(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Kayıt ol', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          'Hesabını oluştur, e-postanı 6 haneli kodla doğrula.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        _errorBanner(context),
        OutlinedButton.icon(
          key: const Key('register_google_btn'),
          onPressed: _busy ? null : () => _handleGoogle('register'),
          icon: const Icon(Icons.login_outlined, size: 20),
          label: const Text('Google ile Devam Et'),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('register_email_field'),
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'E-posta',
            hintText: 'ad@ornek.com',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('register_password_field'),
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Şifre (en az 8 karakter)',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              tooltip: _obscurePassword ? 'Şifreyi göster' : 'Şifreyi gizle',
            ),
          ),
        ),
        const SizedBox(height: 12),
        CheckboxListTile(
          key: const Key('register_terms_checkbox'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _termsAccepted,
          onChanged: (v) => setState(() => _termsAccepted = v ?? false),
          title: Text(
            'Kullanım Sözleşmesi ve KVKK Aydınlatma Metni\'ni (${AppConfig.activeTermsVersion}) okudum, onaylıyorum.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                key: const Key('register_read_terms_btn'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: _busy
                    ? null
                    : () => showLegalDocumentSheet(
                          context,
                          onAccept: () => setState(() => _termsAccepted = true),
                        ),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Sözleşme metnini oku'),
              ),
            ],
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _marketingOptIn,
          onChanged: (v) => setState(() => _marketingOptIn = v ?? false),
          title: Text(
            'Ürün duyuru ve bilgilendirme e-postalarını almak istiyorum (isteğe bağlı).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('register_submit_btn'),
          onPressed: _busy ? null : _handleRegister,
          child: _busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.onAccent,
                  ),
                )
              : const Text('Kayıt ol'),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Zaten hesabın var mı?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            TextButton(
              onPressed: _busy ? null : () => _switchView(_AuthView.login),
              child: const Text('Giriş yap'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOtp(BuildContext context) {
    final isReg = _otpPurpose == _OtpPurpose.registerVerify;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isReg ? 'E-posta doğrulama kodu' : 'Giriş doğrulama kodu',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          '${_emailCtrl.text.trim()} adresine gönderilen 6 haneli kodu gir.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        _infoBanner(context),
        OtpCodeInput(
          initialCooldownSeconds: _cooldownSeconds,
          devOtp: _devOtp,
          remainingAttempts: _remainingAttempts,
          errorText: _errorText,
          busy: _busy,
          onCompleted: _handleVerifyOtp,
          onResend: () =>
              _handleResend(isReg ? 'register_verify' : 'login_otp'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : () => _switchView(_AuthView.login),
          child: const Text('Giriş ekranına dön'),
        ),
      ],
    );
  }

  Widget _buildForgotEmail(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Şifremi unuttum',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          '1/3: E-posta adresini gir. 6 haneli sıfırlama kodu gönderilecek.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        _errorBanner(context),
        TextField(
          key: const Key('forgot_email_field'),
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'E-posta',
            hintText: 'ad@ornek.com',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('forgot_send_btn'),
          onPressed: _busy ? null : _handleForgotEmail,
          child: _busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.onAccent,
                  ),
                )
              : const Text('Sıfırlama kodu gönder'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : () => _switchView(_AuthView.login),
          child: const Text('Giriş ekranına dön'),
        ),
      ],
    );
  }

  Widget _buildForgotCode(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sıfırlama kodunu gir',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          '2/3: E-postana gelen 6 haneli kodu doğrula.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        _infoBanner(context),
        OtpCodeInput(
          initialCooldownSeconds: _cooldownSeconds,
          devOtp: _devOtp,
          remainingAttempts: _remainingAttempts,
          errorText: _errorText,
          busy: _busy,
          onCompleted: _handleForgotVerifyCode,
          onResend: () => _handleResend('password_reset'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : () => _switchView(_AuthView.login),
          child: const Text('Vazgeç'),
        ),
      ],
    );
  }

  Widget _buildForgotNew(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Yeni şifre oluştur',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          '3/3: Yeni şifren kaydedilince tüm eski oturumların kapatılır ve giriş ekranına yönlendirilirsin.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        _infoBanner(context),
        _errorBanner(context),
        TextField(
          key: const Key('forgot_new_password_field'),
          controller: _newPasswordCtrl,
          obscureText: _obscureNewPassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Yeni şifre (en az 8 karakter)',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscureNewPassword = !_obscureNewPassword),
              icon: Icon(
                _obscureNewPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              tooltip: _obscureNewPassword ? 'Şifreyi göster' : 'Şifreyi gizle',
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('forgot_confirm_password_field'),
          controller: _confirmPasswordCtrl,
          obscureText: _obscureNewPassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Yeni şifre (tekrar)'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('forgot_reset_submit_btn'),
          onPressed: _busy ? null : _handleForgotSetNewPassword,
          child: _busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.onAccent,
                  ),
                )
              : const Text('Şifreyi güncelle'),
        ),
      ],
    );
  }
}
