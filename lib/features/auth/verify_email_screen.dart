import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/services/auth_service.dart';
import 'email_verified_provider.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  Timer? _poll;
  Timer? _cooldownTimer;
  int _cooldown = 0;
  bool _checking = false;
  bool _resending = false;
  bool _discarding = false;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _check(silent: true),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _check({bool silent = false}) async {
    if (_checking || _discarding) return;
    setState(() => _checking = true);
    try {
      final ok = await ref.read(emailVerifiedProvider.notifier).refresh();
      if (!ok && !silent && mounted) {
        _snack('Not verified yet. Open the link in the email first.');
      }
    } catch (e) {
      if (!silent && mounted) _snack(AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _discarding || _cooldown > 0) return;
    setState(() => _resending = true);
    try {
      await ref.read(authServiceProvider).resendVerification();
      if (!mounted) return;
      _snack('Verification email sent. Check your inbox and spam.');
      setState(() => _cooldown = 60);
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _cooldown--);
        if (_cooldown == 0) timer.cancel();
      });
    } catch (e) {
      if (mounted) _snack(AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _useDifferentEmail() async {
    if (_resending || _discarding) return;
    setState(() => _discarding = true);
    try {
      await ref.read(authServiceProvider).discardUnverifiedAccount();
    } catch (e) {
      if (mounted) _snack(AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _discarding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authServiceProvider).currentUser?.email ?? '';
    final canResend = !_discarding && !_resending && _cooldown == 0;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 72,
                    width: 72,
                    decoration: BoxDecoration(
                      color: AppColors.green.withAlpha(0x26),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mark_email_unread_outlined,
                      color: AppColors.green,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Verify your email',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'We sent a verification link to',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(email, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Open the link, then come back here. Check your spam folder if you do not see it.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 28),
                  PrimaryButton(
                    label: 'I have verified',
                    icon: Icons.check_circle_outline,
                    isLoading: _checking,
                    onPressed: _discarding ? null : _check,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: canResend ? _resend : null,
                      child: Text(
                        _cooldown > 0
                            ? 'Resend email in $_cooldown s'
                            : 'Resend email',
                        style: TextStyle(
                          color: canResend ? AppColors.green : context.muted,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: _resending || _discarding
                          ? null
                          : _useDifferentEmail,
                      child: Text(
                        'Use a different email',
                        style: TextStyle(color: context.muted),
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
}
