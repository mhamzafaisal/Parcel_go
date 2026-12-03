import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/utils/errors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/app_user.dart';
import '../../data/services/auth_service.dart';
import '../auth/auth_providers.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final role = ref.read(appUserProvider).value?.role;
    try {
      await ref
          .read(authServiceProvider)
          .changePassword(_current.text, _next.text)
          .timeout(const Duration(seconds: 20));
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(role == UserRole.rider ? '/rider-profile' : '/profile');
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Password changed')));
    } catch (e) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(passwordError(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField(
                  label: 'Current password',
                  icon: Icons.lock_outline,
                  controller: _current,
                  obscureText: _obscure,
                  suffix: IconButton(
                    tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                      color: context.muted,
                    ),
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Enter your current password'
                      : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'New password',
                  hint: 'At least 8 characters, letters and numbers',
                  icon: Icons.lock_reset,
                  controller: _next,
                  obscureText: _obscure,
                  validator: (v) {
                    final error = validatePassword(v);
                    if (error != null) return error;
                    if (v == _current.text) {
                      return 'Choose a different password';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Confirm new password',
                  icon: Icons.lock_reset,
                  controller: _confirm,
                  obscureText: _obscure,
                  validator: (v) =>
                      v == _next.text ? null : 'The passwords do not match',
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Change password',
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
