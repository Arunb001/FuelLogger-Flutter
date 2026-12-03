import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/update_dialog.dart';
import '../shell/main_shell.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      UpdateDialog.checkAndShow(context);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onSuccess() {
    if (_navigated) return;
    _navigated = true;
    context.read<GarageProvider>().loadGarage();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    final auth = context.read<AuthProvider>();
    final success = await auth.signInWithGoogle();

    if (!mounted) return;

    if (success) {
      showCustomSnackBar(context, 'Signed in with Google!');
      _onSuccess();
    } else if (auth.errorMessage.isNotEmpty) {
      showCustomSnackBar(context, auth.errorMessage, isError: true);
    }
  }

  Future<void> _handleEmailAction({
    required bool isSignUpMode,
    required StateSetter setSheetState,
    required void Function(String msg, {bool isError}) setStatus,
  }) async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setStatus('Please enter a valid email address.', isError: true);
      return;
    }

    final password = _passwordController.text.trim();
    if (password.length < 6) {
      setStatus('Password must be at least 6 characters.', isError: true);
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = isSignUpMode
        ? await auth.signUpWithPassword(email, password)
        : await auth.signInWithPassword(email, password);

    if (!mounted) return;

    if (success) {
      Navigator.pop(context);
      showCustomSnackBar(context, 'Welcome to Tadren!');
      _onSuccess();
    } else {
      final isPendingConfirmation =
          auth.errorMessage.startsWith('Account created!');
      setStatus(auth.errorMessage, isError: !isPendingConfirmation);
      setSheetState(() {});
    }
  }

  Future<void> _showEmailAuthSheet({required bool initialSignUp}) async {
    final c = context.appColors;
    bool isSignUpMode = initialSignUp;
    bool obscurePassword = true;
    String statusMsg = '';
    bool statusError = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final auth = context.watch<AuthProvider>();
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                24 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: c.subtleBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Icon(
                          isSignUpMode
                              ? PhosphorIconsRegular.userPlus
                              : PhosphorIconsRegular.envelope,
                          color: c.accentPrimary,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isSignUpMode
                                    ? 'Create Account'
                                    : 'Sign In with Email',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                isSignUpMode
                                    ? 'Use your email and a 6+ character password.'
                                    : 'Enter your Tadren account credentials.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        hintText: 'name@gmail.com',
                        prefixIcon: Icon(PhosphorIconsRegular.envelope, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText:
                            isSignUpMode ? 'Create Password' : 'Password',
                        hintText: '••••••••',
                        prefixIcon:
                            const Icon(PhosphorIconsRegular.lock, size: 19),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? PhosphorIconsRegular.eyeSlash
                                : PhosphorIconsRegular.eye,
                            size: 19,
                          ),
                          onPressed: () => setSheetState(
                            () => obscurePassword = !obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    if (!isSignUpMode) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _showForgotPasswordDialog();
                          },
                          child: Text(
                            'Forgot password?',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ] else
                      const SizedBox(height: 14),
                    if (statusMsg.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (statusError
                                  ? c.accentPrimary
                                  : c.mileageGreen)
                              .withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (statusError
                                    ? c.accentPrimary
                                    : c.mileageGreen)
                                .withOpacity(0.4),
                          ),
                        ),
                        child: Text(
                          statusMsg,
                          style: TextStyle(
                            fontSize: 12,
                            color: statusError
                                ? c.accentPrimary
                                : c.mileageGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: auth.isLoading
                            ? null
                            : () => _handleEmailAction(
                                  isSignUpMode: isSignUpMode,
                                  setSheetState: setSheetState,
                                  setStatus: (msg, {bool isError = true}) {
                                    setSheetState(() {
                                      statusMsg = msg;
                                      statusError = isError;
                                    });
                                  },
                                ),
                        child: auth.isLoading
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isSignUpMode
                                    ? 'Create Account & Sign In'
                                    : 'Sign In',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: () => setSheetState(() {
                          isSignUpMode = !isSignUpMode;
                          statusMsg = '';
                        }),
                        child: Text(
                          isSignUpMode
                              ? 'Already have an account? Sign In'
                              : 'New to Tadren? Create account',
                          style: TextStyle(
                            color: c.accentPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showForgotPasswordDialog() {
    final c = context.appColors;
    final resetCtrl = TextEditingController(text: _emailController.text.trim());
    final linkCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool emailSent = false;
    bool isWorking = false;
    bool useCodeMode = true;
    String statusMsg = '';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: c.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: c.subtleBorder),
              ),
              title: Row(
                children: [
                  Icon(PhosphorIconsRegular.key, color: c.costAmber, size: 22),
                  const SizedBox(width: 8),
                  const Text(
                    'Reset Password',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!emailSent) ...[
                      Text(
                        'Enter your email to receive a recovery code or reset link.',
                        style: TextStyle(fontSize: 13, color: c.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: resetCtrl,
                        keyboardType: TextInputType.emailAddress,
                        enabled: !isWorking,
                        decoration: const InputDecoration(
                          labelText: 'Email Address *',
                          prefixIcon:
                              Icon(PhosphorIconsRegular.envelope, size: 19),
                        ),
                      ),
                    ] else if (!useCodeMode) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.subtleBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'How to reset using the link:',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: c.costAmber,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '• If your browser opened on localhost:3000, copy that full URL from the address bar and paste below.\n'
                              '• Or long-press "Reset password" in email -> Copy link address.',
                              style: TextStyle(
                                fontSize: 11,
                                color: c.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: linkCtrl,
                              maxLines: 2,
                              style: AppTextStyles.mono(fontSize: 11.5),
                              decoration: const InputDecoration(
                                labelText: 'Paste Reset Link *',
                                hintText: 'https://... or localhost:3000/#...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            icon: Icon(
                              PhosphorIconsRegular.copy,
                              color: c.accentPrimary,
                            ),
                            tooltip: 'Paste from clipboard',
                            onPressed: () async {
                              final data = await Clipboard.getData(
                                Clipboard.kTextPlain,
                              );
                              if (data?.text != null &&
                                  data!.text!.isNotEmpty) {
                                setDialogState(() {
                                  linkCtrl.text = data.text!;
                                });
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: newPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New Password (min 6 chars) *',
                          prefixIcon: Icon(PhosphorIconsRegular.lock, size: 19),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () => setDialogState(() => useCodeMode = true),
                          child: Text(
                            'Received a 6-digit code instead?',
                            style: TextStyle(
                              color: c.accentPrimary,
                              fontSize: 11,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Text(
                        'Enter the 6-digit code sent to ${resetCtrl.text.trim()} and your new password.',
                        style: TextStyle(fontSize: 13, color: c.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: codeCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.mono(
                          letterSpacing: 4,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                        decoration: const InputDecoration(
                          labelText: '6-Digit Recovery Code *',
                          hintText: '123456',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: newPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New Password (min 6 chars) *',
                          prefixIcon: Icon(PhosphorIconsRegular.lock, size: 19),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () =>
                              setDialogState(() => useCodeMode = false),
                          child: Text(
                            'Received an email link instead?',
                            style: TextStyle(
                              color: c.accentPrimary,
                              fontSize: 11,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (statusMsg.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        statusMsg,
                        style: TextStyle(
                          fontSize: 12,
                          color: statusMsg.contains('Error') ||
                                  statusMsg.contains('Failed') ||
                                  statusMsg.contains('Invalid') ||
                                  statusMsg.contains('Could not')
                              ? c.accentPrimary
                              : c.mileageGreen,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isWorking ? null : () => Navigator.pop(ctx),
                  child:
                      Text('Cancel', style: TextStyle(color: c.textSecondary)),
                ),
                if (!emailSent)
                  ElevatedButton(
                    onPressed: isWorking
                        ? null
                        : () async {
                            final email = resetCtrl.text.trim();
                            if (email.isEmpty || !email.contains('@')) {
                              setDialogState(() =>
                                  statusMsg = 'Please enter a valid email.');
                              return;
                            }
                            setDialogState(() {
                              isWorking = true;
                              statusMsg = 'Sending reset email...';
                            });
                            final ok = await context
                                .read<AuthProvider>()
                                .resetPassword(email);
                            setDialogState(() {
                              isWorking = false;
                              if (ok) {
                                emailSent = true;
                                statusMsg =
                                    'Reset email sent! Check your inbox.';
                              } else {
                                statusMsg =
                                    context.read<AuthProvider>().errorMessage;
                              }
                            });
                          },
                    child: Text(isWorking ? 'Sending...' : 'Send Reset Email'),
                  )
                else if (!useCodeMode)
                  ElevatedButton(
                    onPressed: isWorking
                        ? null
                        : () async {
                            final rawUrl = linkCtrl.text.trim();
                            final newPass = newPassCtrl.text.trim();
                            if (rawUrl.isEmpty) {
                              setDialogState(() =>
                                  statusMsg = 'Please paste the reset link.');
                              return;
                            }
                            if (newPass.length < 6) {
                              setDialogState(() => statusMsg =
                                  'Password must be at least 6 characters.');
                              return;
                            }
                            setDialogState(() {
                              isWorking = true;
                              statusMsg = 'Validating link...';
                            });
                            final ok = await context
                                .read<AuthProvider>()
                                .resetPasswordWithPastedLink(
                                  rawUrl: rawUrl,
                                  newPassword: newPass,
                                );
                            if (ok) {
                              Navigator.pop(ctx);
                              showCustomSnackBar(
                                  context, 'Password updated! Welcome.');
                              _onSuccess();
                            } else {
                              setDialogState(() {
                                isWorking = false;
                                statusMsg =
                                    context.read<AuthProvider>().errorMessage;
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.mileageGreen,
                      foregroundColor:
                          context.isDarkTheme ? Colors.black : Colors.white,
                    ),
                    child: Text(isWorking ? 'Updating...' : 'Set Password'),
                  )
                else
                  ElevatedButton(
                    onPressed: isWorking
                        ? null
                        : () async {
                            final code = codeCtrl.text.trim();
                            final newPass = newPassCtrl.text.trim();
                            if (code.length < 6) {
                              setDialogState(() =>
                                  statusMsg = 'Please enter the 6-digit code.');
                              return;
                            }
                            if (newPass.length < 6) {
                              setDialogState(() => statusMsg =
                                  'Password must be at least 6 characters.');
                              return;
                            }
                            setDialogState(() {
                              isWorking = true;
                              statusMsg = 'Verifying and updating...';
                            });
                            final ok = await context
                                .read<AuthProvider>()
                                .verifyOtpAndSetPassword(
                                  email: resetCtrl.text.trim(),
                                  token: code,
                                  newPassword: newPass,
                                );
                            if (ok) {
                              Navigator.pop(ctx);
                              showCustomSnackBar(
                                  context, 'Password reset! Logged in.');
                              _onSuccess();
                            } else {
                              setDialogState(() {
                                isWorking = false;
                                statusMsg =
                                    context.read<AuthProvider>().errorMessage;
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.mileageGreen,
                      foregroundColor:
                          context.isDarkTheme ? Colors.black : Colors.white,
                    ),
                    child: Text(isWorking ? 'Updating...' : 'Set Password'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Onboarding 1A is intentionally rendered on the Matte Carbon cockpit stage
    // across all global ThemeModes, while modals/sheets respect active theme.
    const sc = AppSemanticColors.dark;
    const creamSurface = Color(0xFFF4F4F0);
    const creamInk = Color(0xFF121212);
    const guestBg = Color(0xFF141416);

    final auth = context.watch<AuthProvider>();
    final deepLinkError = auth.takeDeepLinkError();
    if (deepLinkError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showCustomSnackBar(context, deepLinkError, isError: true);
      });
    } else if (auth.isAuthenticated && !_navigated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _navigated) return;
        showCustomSnackBar(context, 'Email verified! Welcome to Tadren.');
        _onSuccess();
      });
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: sc.canvasBg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _MinimalTelemetryPainter(
                lineColor: sc.subtleBorder,
                accentColor: sc.accentPrimary,
                watermarkColor: sc.textPrimary,
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final topBreather =
                          (constraints.maxHeight * 0.14).clamp(20.0, 92.0);
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (constraints.maxHeight - 40)
                                .clamp(0.0, double.infinity),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Top Brand Lockup & Headline (Minimalist 1A)
                              Padding(
                                padding: EdgeInsets.only(top: topBreather),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 52,
                                          height: 52,
                                          decoration: BoxDecoration(
                                            color: guestBg,
                                            borderRadius:
                                                BorderRadius.circular(13),
                                            border: Border.all(
                                              color: sc.subtleBorder,
                                              width: 1,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Image.asset(
                                              'assets/logo.png',
                                              width: 52,
                                              height: 52,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Icon(
                                                PhosphorIconsRegular.gasPump,
                                                color: sc.accentPrimary,
                                                size: 24,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Tadren',
                                              style: TextStyle(
                                                fontFamily: AppTextStyles
                                                    .displayFontFamily,
                                                fontSize: 28,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.6,
                                                color: sc.textPrimary,
                                                height: 1.0,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            Text(
                                              'BIKE • CAR • FLEET',
                                              style: AppTextStyles.mono(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 1.8,
                                                color: sc.accentPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 30),
                                    Text(
                                      'Every run\nleaves a mark.',
                                      style: TextStyle(
                                        fontFamily:
                                            AppTextStyles.displayFontFamily,
                                        fontSize: 36,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -1.0,
                                        height: 1.07,
                                        color: sc.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 36),

                              // Bottom Pill CTA Stack
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    height: 52,
                                    child: ElevatedButton.icon(
                                      onPressed: auth.isLoading
                                          ? null
                                          : _handleGoogleSignIn,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: creamSurface,
                                        foregroundColor: creamInk,
                                        elevation: 0,
                                        shape: const StadiumBorder(),
                                      ),
                                      icon: const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CustomPaint(
                                          painter: _GoogleLogoPainter(),
                                        ),
                                      ),
                                      label: const Text(
                                        'Continue with Google',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 11),
                                  SizedBox(
                                    height: 52,
                                    child: ElevatedButton.icon(
                                      onPressed: auth.isLoading
                                          ? null
                                          : () => _showEmailAuthSheet(
                                              initialSignUp: false),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: creamSurface,
                                        foregroundColor: creamInk,
                                        elevation: 0,
                                        shape: const StadiumBorder(),
                                      ),
                                      icon: const Icon(
                                        PhosphorIconsRegular.envelope,
                                        size: 18,
                                        color: creamInk,
                                      ),
                                      label: const Text(
                                        'Continue with Email',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 11),
                                  SizedBox(
                                    height: 50,
                                    child: OutlinedButton.icon(
                                      onPressed: auth.isLoading
                                          ? null
                                          : () {
                                              HapticFeedback.selectionClick();
                                              auth.continueAsGuest();
                                              _onSuccess();
                                            },
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: guestBg,
                                        foregroundColor: sc.textPrimary,
                                        side: BorderSide(
                                          color: sc.subtleBorder,
                                          width: 1,
                                        ),
                                        shape: const StadiumBorder(),
                                      ),
                                      icon: Icon(
                                        PhosphorIconsRegular.user,
                                        size: 17,
                                        color: sc.textPrimary,
                                      ),
                                      label: const Text(
                                        'Continue as Guest (Offline)',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Center(
                                    child: TextButton(
                                      onPressed: auth.isLoading
                                          ? null
                                          : () => _showEmailAuthSheet(
                                              initialSignUp: true),
                                      child: Text(
                                        'Create account',
                                        style: TextStyle(
                                          color: sc.accentPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = s * 0.21;
    final radius = (s - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    canvas.drawArc(rect, -0.72, -1.78, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, 2.50, -1.80, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, 0.65, 1.88, false, arcPaint(const Color(0xFF34A853)));
    // Blue right arc
    canvas.drawArc(rect, -0.05, 0.80, false, arcPaint(const Color(0xFF4285F4)));

    // Blue horizontal crossbar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - strokeWidth * 0.5,
        center.dx + radius + strokeWidth * 0.48,
        center.dy + strokeWidth * 0.5,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) => false;
}

class _MinimalTelemetryPainter extends CustomPainter {
  final Color lineColor;
  final Color accentColor;
  final Color watermarkColor;

  const _MinimalTelemetryPainter({
    required this.lineColor,
    required this.accentColor,
    required this.watermarkColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgLinePaint = Paint()
      ..color = lineColor.withOpacity(0.55)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final accentLinePaint = Paint()
      ..color = accentColor.withOpacity(0.22)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    // Two sleek diagonal track lines sweeping down from upper-right edge
    final track1 = Path()
      ..moveTo(size.width * 1.05, size.height * 0.04)
      ..lineTo(size.width * 0.55, size.height * 0.50);
    canvas.drawPath(track1, bgLinePaint);

    final track2 = Path()
      ..moveTo(size.width * 1.05, size.height * 0.11)
      ..lineTo(size.width * 0.61, size.height * 0.54);
    canvas.drawPath(track2, accentLinePaint);

    // Architectural Tadren typographic watermark overlapping upper lockup
    final tp = TextPainter(
      text: TextSpan(
        text: 'TAD\nREN',
        style: TextStyle(
          fontFamily: AppTextStyles.displayFontFamily,
          fontSize: 124,
          fontWeight: FontWeight.w700,
          height: 0.85,
          letterSpacing: -5,
          color: watermarkColor.withOpacity(0.045),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(14, size.height * 0.065));
  }

  @override
  bool shouldRepaint(covariant _MinimalTelemetryPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.watermarkColor != watermarkColor;
  }
}
