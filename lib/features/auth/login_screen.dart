import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/utils/phone.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/services/auth_service.dart';
import 'auth_intent.dart';
import 'otp_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  bool _loading = false;

  String? _validate(String? value) {
    if (normalizePkPhone(value ?? '') == null) {
      return 'Enter a valid mobile number, e.g. 3001234567';
    }
    return null;
  }

  Future<void> _sendCode() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final phone = normalizePkPhone(_phoneController.text)!;
    try {
      final session = await ref.read(authServiceProvider).sendOtp(phone);
      if (!mounted) return;
      // Android par code khud mil jaye to router sign-in ke baad sambhal lega.
      if (ref.read(authServiceProvider).currentUser != null) return;
      context.push(
        '/otp',
        extra: OtpArgs(phone: phone, session: session),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final registering = ref.watch(authIntentProvider) == AuthIntent.register;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  registering ? 'Create your account' : 'Welcome back',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  registering
                      ? 'First, let us verify your mobile number. We will send you a 6-digit code.'
                      : 'Enter your mobile number. We will send you a 6-digit code.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
                AppTextField(
                  label: 'Mobile number (+92)',
                  hint: '3001234567',
                  icon: Icons.phone_outlined,
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  validator: _validate,
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Send code',
                  isLoading: _loading,
                  onPressed: _sendCode,
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: _loading
                        ? null
                        : () => ref
                              .read(authIntentProvider.notifier)
                              .set(
                                registering
                                    ? AuthIntent.login
                                    : AuthIntent.register,
                              ),
                    child: Text(
                      registering
                          ? 'Already have an account? Log in'
                          : 'New here? Create an account',
                      style: const TextStyle(color: AppColors.green),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
