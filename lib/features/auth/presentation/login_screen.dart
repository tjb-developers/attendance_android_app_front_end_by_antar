import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/portal_widgets.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _loadSavedEmail();
  }

  Future<void> _loadSavedEmail() async {
    final repo = ref.read(authRepositoryProvider);
    final savedEmail = await repo.getSavedEmail();
    final savedPassword = await repo.getSavedPassword();
    if (!mounted) return;
    if (savedEmail != null && savedEmail.isNotEmpty && _email.text.isEmpty) {
      _email.text = savedEmail;
    }
    if (savedPassword != null &&
        savedPassword.isNotEmpty &&
        _password.text.isEmpty) {
      _password.text = savedPassword;
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate() || ref.read(authProvider).isLoading) {
      return;
    }
    final email = _email.text.trim();
    final password = _password.text;
    final success = await ref
        .read(authProvider.notifier)
        .signIn(
          email: email,
          password: password,
          rememberMe: _remember,
        );
    if (!mounted) return;
    if (success) {
      TextInput.finishAutofillContext();
      context.go('/home');
      return;
    }
    final auth = ref.read(authProvider);
    if (auth.emailVerificationRequired) {
      ref.read(authProvider.notifier).clearVerificationPrompt();
      await _showEmailOtpDialog(
        email: auth.verificationEmail ?? email,
        password: password,
      );
    }
  }

  Future<void> _showEmailOtpDialog({
    required String email,
    required String password,
  }) async {
    final otpCtrl = TextEditingController();
    String? dialogError;
    String? dialogInfo;
    bool verifying = false;
    bool resending = false;

    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => PopScope(
          canPop: !verifying && !resending,
          child: AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                IconButton(
                  tooltip: 'Back to login',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.arrow_back_rounded, color: portalBlue),
                  onPressed: (verifying || resending)
                      ? null
                      : () => Navigator.of(ctx).pop(false),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.mark_email_read_outlined, color: portalTeal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Verify Email OTP',
                    style: portalType(18, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Enter the OTP sent to $email to verify your account and sign in.',
                    style: portalType(13, color: const Color(0xff5a6270)),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    maxLength: 8,
                    decoration: _decoration('Enter OTP', Icons.pin_outlined)
                        .copyWith(counterText: ''),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: portalType(
                        12.5,
                        color: const Color(0xffc92a2a),
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (dialogInfo != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogInfo!,
                      style: portalType(
                        12.5,
                        color: portalTeal,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: (verifying || resending)
                    ? null
                    : () => Navigator.of(ctx).pop(false),
                child: const Text('Back to Login'),
              ),
              TextButton(
                onPressed: (verifying || resending)
                    ? null
                    : () async {
                        setDialogState(() {
                          resending = true;
                          dialogError = null;
                          dialogInfo = null;
                        });
                        final err = await ref
                            .read(authProvider.notifier)
                            .resendVerificationOtp(
                              email: email,
                              password: password,
                              rememberMe: _remember,
                            );
                        if (!ctx.mounted) return;
                        setDialogState(() {
                          resending = false;
                          if (err != null) {
                            dialogError = err;
                          } else {
                            dialogInfo = 'A new OTP has been sent to $email.';
                          }
                        });
                      },
                child: Text(resending ? 'Sending...' : 'Resend OTP'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: portalBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: (verifying || resending)
                    ? null
                    : () async {
                        final otp = otpCtrl.text.trim();
                        if (otp.isEmpty) {
                          setDialogState(() {
                            dialogError =
                                'Please enter the OTP sent to your email.';
                            dialogInfo = null;
                          });
                          return;
                        }
                        setDialogState(() {
                          verifying = true;
                          dialogError = null;
                          dialogInfo = null;
                        });
                        final err = await ref
                            .read(authProvider.notifier)
                            .verifyEmailAndSignIn(
                              email: email,
                              password: password,
                              otp: otp,
                              rememberMe: _remember,
                            );
                        if (!ctx.mounted) return;
                        if (err == null) {
                          Navigator.of(ctx).pop(true);
                        } else {
                          setDialogState(() {
                            verifying = false;
                            dialogError = err;
                          });
                        }
                      },
                child: verifying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Verify & Sign In'),
              ),
            ],
          ),
        ),
      ),
    );
    otpCtrl.dispose();

    if (verified == true && mounted) {
      TextInput.finishAutofillContext();
      context.go('/home');
    }
  }

  InputDecoration _decoration(String hint, IconData icon, {Widget? suffix}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xffcbd1d9)),
    );
    return InputDecoration(
      isDense: true,
      hintText: hint,
      fillColor: const Color(0xfff8fbff),
      filled: true,
      prefixIcon: Icon(icon, color: const Color(0xff94a3b8), size: 19),
      prefixIconConstraints: const BoxConstraints(minWidth: 40),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: portalTeal, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final label = portalType(
      11,
      color: const Color(0xff73777e),
      weight: FontWeight.w700,
      spacing: .6,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xfff0f4f9),
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        bottom: -28,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xff071f35),
                                Color(0xff0d2a45),
                                portalBlue,
                              ],
                            ),
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(36),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(36),
                            ),
                            child: CustomPaint(painter: const _SealPattern()),
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 27, 12, 27),
                            child: Column(
                              children: [
                                Container(
                                  width: 80,
                                  height: 80,
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.white30,
                                        spreadRadius: 4,
                                      ),
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 14,
                                      ),
                                    ],
                                  ),
                                  child: ClipOval(
                                    child: Image.asset(
                                      'assets/images/portal_seal.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white12,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white24),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.circle,
                                        size: 6,
                                        color: Color(0xff34d399),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'AUTHORIZED PERSONNEL ONLY',
                                        style: portalType(
                                          10.5,
                                          color: const Color(0xffd6ebff),
                                          weight: FontWeight.w700,
                                          spacing: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Attendance Tracker',
                                  textAlign: TextAlign.center,
                                  style: portalType(
                                    20,
                                    color: Colors.white,
                                    weight: FontWeight.w700,
                                    spacing: -.65,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: PortalCard(
                        radius: 24,
                        raised: true,
                        padding: const EdgeInsets.all(24),
                        child: AutofillGroup(
                          child: Form(
                            key: _form,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const PortalIcon(
                                      Icons.verified_user_outlined,
                                      size: 32,
                                      fill: Color(0xffecf5ff),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Authenticate to mark attendance',
                                            style: portalType(
                                              16,
                                              weight: FontWeight.w700,
                                              spacing: -.4,
                                            ),
                                          ),
                                          Text(
                                            'Use your registered email and password.',
                                            style: portalType(
                                              11,
                                              color: const Color(0xff42474e),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                const Divider(height: 1, color: portalLine),
                                const SizedBox(height: 20),
                                if (auth.errorMessage case final message?) ...[
                                  Text(
                                    message,
                                    style: portalType(12, color: portalRose),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                Text('OFFICIAL EMAIL ID', style: label),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [
                                    AutofillHints.email,
                                    AutofillHints.username,
                                  ],
                                  enableInteractiveSelection: true,
                                  contextMenuBuilder: (context, editableTextState) =>
                                      AdaptiveTextSelectionToolbar.editableText(
                                        editableTextState: editableTextState,
                                      ),
                                  textInputAction: TextInputAction.next,
                                  decoration: _decoration(
                                    'name@gmail.com',
                                    Icons.mail_outline_rounded,
                                  ),
                                  style: portalType(
                                    14,
                                    weight: FontWeight.w600,
                                  ),
                                  validator: (v) =>
                                      v == null ||
                                          !v.trim().contains('@') ||
                                          !v.trim().contains('.')
                                      ? 'Enter a valid email address'
                                      : null,
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  children: [
                                    Text(
                                      'SECURITY PIN / PASSWORD',
                                      style: label,
                                    ),
                                    InkWell(
                                      onTap: () =>
                                          context.push('/forgot-password'),
                                      child: Text(
                                        'Forgot PIN?',
                                        style: portalType(
                                          12,
                                          color: portalTeal,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _obscure,
                                  keyboardType: TextInputType.visiblePassword,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  enableInteractiveSelection: true,
                                  contextMenuBuilder: (context, editableTextState) =>
                                      AdaptiveTextSelectionToolbar.editableText(
                                        editableTextState: editableTextState,
                                      ),
                                  autofillHints: const [AutofillHints.password],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _signIn(),
                                  style: portalType(
                                    14,
                                    weight: FontWeight.w600,
                                  ),
                                  decoration: _decoration(
                                    'Enter security PIN',
                                    Icons.key_outlined,
                                    suffix: IconButton(
                                      tooltip: _obscure
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: () =>
                                          setState(() => _obscure = !_obscure),
                                      icon: Icon(
                                        _obscure
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 19,
                                        color: const Color(0xff94a3b8),
                                      ),
                                    ),
                                  ),
                                  validator: (v) => (v?.length ?? 0) < 6
                                      ? 'Password must be at least 6 characters'
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    InkWell(
                                      onTap: () => setState(
                                        () => _remember = !_remember,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 20,
                                            height: 32,
                                            child: Checkbox(
                                              activeColor: portalTeal,
                                              value: _remember,
                                              onChanged: (v) => setState(
                                                () => _remember = v ?? false,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              'Save Login ID & Password',
                                              style: portalType(12),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          size: 13,
                                          color: portalTeal,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Geofence Active',
                                          style: portalType(
                                            11,
                                            color: portalMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                PortalAction(
                                  'Sign In',
                                  onTap: _signIn,
                                  loading: auth.isLoading,
                                  trailing: Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  gradient: portalGradient,
                                  height: 48,
                                  fontSize: 14,
                                  bold: true,
                                ),
                                const SizedBox(height: 20),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xfff4f9fe),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.shield_outlined,
                                        size: 14,
                                        color: portalTeal,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Secure Login',
                                        style: portalType(
                                          11,
                                          color: portalMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(top: false, child: PortalFooter(login: true)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SealPattern extends CustomPainter {
  const _SealPattern();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x12ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .65;
    for (var x = 16.0; x < size.width + 16; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      for (var y = 16.0; y < size.height + 16; y += 32) {
        canvas.drawCircle(Offset(x, y), 14, paint);
        if (x == 16) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SealPattern oldDelegate) => false;
}
