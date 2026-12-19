import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../utils/validators.dart';
import '../widgets/brand_wordmark.dart';
import '../widgets/gradient_button.dart';

/// Sign-in screen for customers, riders, and admins.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  // Used on web to pick between local and session persistence.
  bool _keepSignedIn = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Validates inputs, sets web persistence, and signs the user in.
  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final auth = context.read<AuthProvider>();
    if (kIsWeb) {
      await auth.setKeepSignedIn(_keepSignedIn);
      if (!mounted) {
        return;
      }
    }
    await auth.login(_emailController.text.trim(), _passwordController.text);
    // Failures, cooldown and attempts-left feedback render inline from
    // AuthProvider state, so nothing else is needed here.
  }

  void _open(String route) {
    if (context.read<AuthProvider>().isBusy) {
      return;
    }
    Navigator.of(context).pushNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canSubmit = !auth.isBusy && !auth.isInCooldown;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HeroHeader(topInset: topInset),
                  Transform.translate(
                    offset: const Offset(0, -30),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        24,
                        28,
                        24,
                        28 + bottomInset,
                      ),
                      child: AutofillGroup(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Welcome Back',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                              const SizedBox(height: 20),
                              _buildEmailField(),
                              const SizedBox(height: 14),
                              _buildPasswordField(canSubmit),
                              const SizedBox(height: 4),
                              if (kIsWeb)
                                _buildOptionsRow(auth)
                              else
                                _buildNativeOptionsRow(auth),
                              if (kIsWeb && !_keepSignedIn) ...[
                                const SizedBox(height: 8),
                                _buildWebPersistenceNote(),
                              ],
                              if (auth.errorMessage != null) ...[
                                const SizedBox(height: 16),
                                _MessageBanner(
                                  icon: Icons.error_outline_rounded,
                                  message: auth.errorMessage!,
                                  background: AppColors.errorSoft,
                                  foreground: AppColors.error,
                                ),
                              ],
                              if (auth.isInCooldown) ...[
                                const SizedBox(height: 10),
                                _MessageBanner(
                                  icon: Icons.timer_outlined,
                                  message:
                                      'Too many failed attempts. Try again in '
                                      '${auth.cooldownSeconds} s.',
                                  background: AppColors.warningSoft,
                                  foreground: AppColors.warningText,
                                ),
                              ] else if (auth.failedAttempts > 0) ...[
                                const SizedBox(height: 10),
                                Text(
                                  '${auth.attemptsLeft} '
                                  '${auth.attemptsLeft == 1 ? 'attempt' : 'attempts'} left.',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 22),
                              GradientButton(
                                label: 'Log In',
                                isLoading: auth.isBusy,
                                onPressed: canSubmit ? _submit : null,
                              ),
                              const SizedBox(height: 18),
                              _FooterPrompt(
                                prompt: "Don't have an account?",
                                actionLabel: 'Sign Up',
                                onPressed: auth.isBusy
                                    ? null
                                    : () => _open(AppRoutes.signup),
                              ),
                              const SizedBox(height: 4),
                              Center(
                                child: TextButton.icon(
                                  onPressed: auth.isBusy
                                      ? null
                                      : () => _open(AppRoutes.riderSignup),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(0, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  icon: const Icon(
                                    Icons.delivery_dining_rounded,
                                    size: 17,
                                  ),
                                  label: const Text(
                                    'Want to deliver with us? Apply as a rider',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.charcoal,
      ),
      decoration: const InputDecoration(
        hintText: 'Email address',
        prefixIcon: Icon(Icons.mail_outline_rounded, size: 21),
      ),
      validator: Validators.email,
    );
  }

  Widget _buildPasswordField(bool canSubmit) {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.password],
      enableSuggestions: false,
      autocorrect: false,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.charcoal,
        letterSpacing: _obscurePassword ? 1.2 : 0,
      ),
      decoration: InputDecoration(
        hintText: 'Password',
        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 21),
        suffixIcon: IconButton(
          tooltip: _obscurePassword ? 'Show password' : 'Hide password',
          onPressed: () {
            setState(() => _obscurePassword = !_obscurePassword);
          },
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 21,
          ),
        ),
      ),
      validator: (value) =>
          Validators.requiredText(value, message: 'Password is required.'),
      onFieldSubmitted: (_) {
        if (canSubmit) {
          _submit();
        }
      },
    );
  }

  Widget _buildOptionsRow(AuthProvider auth) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _KeepSignedInCheckbox(
              value: _keepSignedIn,
              onChanged: auth.isBusy
                  ? null
                  : (value) => setState(() => _keepSignedIn = value),
            ),
          ),
        ),
        TextButton(
          onPressed: auth.isBusy
              ? null
              : () => _open(AppRoutes.recoverPassword),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Forgot Password?'),
        ),
      ],
    );
  }

  Widget _buildNativeOptionsRow(AuthProvider auth) {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: auth.isBusy ? null : () => _open(AppRoutes.recoverPassword),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('Forgot Password?'),
      ),
    );
  }

  Widget _buildWebPersistenceNote() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1.5),
          child: Icon(
            Icons.info_outline_rounded,
            size: 15,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'You will be signed out when you close this browser tab.',
            style: GoogleFonts.inter(
              fontSize: 12,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.topInset});

  final double topInset;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
      ),
      padding: EdgeInsets.fromLTRB(24, topInset + 28, 16, 60),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final illustrationSize = (width * 0.38).clamp(96.0, 150.0);
          final wordmarkSize = width < 300 ? 23.0 : 27.0;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: BrandWordmark(fontSize: wordmarkSize),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Fresh groceries,\nright at your door.',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        height: 1.45,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Image.asset(
                'assets/branding/logo.png',
                width: illustrationSize,
                height: illustrationSize,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                semanticLabel: 'Grocery Store logo',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KeepSignedInCheckbox extends StatelessWidget {
  const _KeepSignedInCheckbox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Semantics(
      checked: value,
      button: true,
      enabled: enabled,
      child: InkWell(
        onTap: enabled ? () => onChanged!(!value) : null,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: value ? AppColors.leaf : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: value ? AppColors.leaf : AppColors.borderStrong,
                    width: 1.6,
                  ),
                ),
                child: value
                    ? const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                'Keep me signed in',
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: enabled ? AppColors.charcoal : AppColors.textHint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
    required this.icon,
    required this.message,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String message;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterPrompt extends StatelessWidget {
  const _FooterPrompt({
    required this.prompt,
    required this.actionLabel,
    required this.onPressed,
  });

  final String prompt;
  final String actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 2,
      children: [
        Text(
          prompt,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.textSecondary,
          ),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Text(actionLabel),
        ),
      ],
    );
  }
}
