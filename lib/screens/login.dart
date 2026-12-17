import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../providers/auth_provider.dart';
import '../utils/validators.dart';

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

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    final auth = context.read<AuthProvider>();
    final success = await auth.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted || success) {
      return;
    }

    final message = auth.errorMessage ?? 'Login failed. Please try again.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final canSubmit = !auth.isBusy && !auth.isInCooldown;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.local_grocery_store,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Online Grocery Store',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sign in with your email and password',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) => Validators.requiredText(
                        value,
                        message: 'Password is required.',
                      ),
                      onFieldSubmitted: (_) {
                        if (canSubmit) {
                          _submit();
                        }
                      },
                    ),
                    if (auth.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        auth.errorMessage!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    if (auth.isInCooldown) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Too many failed attempts. Try again in '
                        '${auth.cooldownSeconds} s.',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ] else if (auth.failedAttempts > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${auth.attemptsLeft} '
                        '${auth.attemptsLeft == 1 ? 'attempt' : 'attempts'} '
                        'left.',
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: canSubmit ? _submit : null,
                      child: auth.isBusy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Login'),
                    ),
                    TextButton(
                      onPressed: auth.isBusy
                          ? null
                          : () {
                              Navigator.of(context)
                                  .pushNamed(AppRoutes.recoverPassword);
                            },
                      child: const Text('Forgot password?'),
                    ),
                    TextButton(
                      onPressed: auth.isBusy
                          ? null
                          : () {
                              Navigator.of(context).pushNamed(AppRoutes.signup);
                            },
                      child: const Text('Create an account'),
                    ),
                    TextButton.icon(
                      onPressed: auth.isBusy
                          ? null
                          : () {
                              Navigator.of(context)
                                  .pushNamed(AppRoutes.riderSignup);
                            },
                      icon: const Icon(Icons.delivery_dining),
                      label: const Text('Apply to deliver as a rider'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
