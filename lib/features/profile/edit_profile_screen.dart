import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/utils/errors.dart';
import '../../core/utils/phone.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/app_user.dart';
import '../../data/models/saved_address.dart';
import '../../data/repositories/user_repository.dart';
import '../../data/services/auth_service.dart';
import '../auth/auth_providers.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  String? _prefilledUid;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(appUserProvider, (_, next) {
      final user = next.value;
      if (user == null || user.uid == _prefilledUid) return;
      _prefilledUid = user.uid;
      _name.text = user.name;
      _phone.text = user.phone.replaceFirst(RegExp(r'^\+92'), '0');
      _city.text = user.city ?? '';
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final user = ref.read(appUserProvider).value;
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (user == null || user.uid != uid || user.uid != _prefilledUid) return;

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      await ref
          .read(userRepositoryProvider)
          .updateDetails(
            user.uid,
            name: _name.text.trim(),
            phone: normalizePkPhone(_phone.text)!,
            city: _city.text.trim(),
          )
          .timeout(const Duration(seconds: 15));
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(user.role == UserRole.rider ? '/rider-profile' : '/profile');
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (e) {
      debugPrint('Profile update failed: $e');
      if (!mounted) return;
      final message = actionError(
        e,
        'Could not update your profile. Please try again.',
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(appUserProvider);
    final user = profile.value;
    final email = ref.watch(authStateProvider).value?.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: user == null
          ? Center(
              child: profile.hasError
                  ? const Text('Could not load your profile.')
                  : const CircularProgressIndicator(),
            )
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppTextField(
                        label: 'Full name',
                        icon: Icons.person_outline,
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 40,
                        validator: validatePersonName,
                      ),
                      const SizedBox(height: 8),
                      AppTextField(
                        label: 'Mobile number',
                        hint: '03001234567',
                        icon: Icons.phone_outlined,
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        validator: (v) => normalizePkPhone(v ?? '') == null
                            ? 'Enter a valid mobile number, e.g. 03001234567'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'City',
                        icon: Icons.location_city_outlined,
                        controller: _city,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 40,
                        validator: validateCity,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Locked details',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'These cannot be changed because they identify you.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      AppCard(
                        child: Column(
                          children: [
                            _LockedRow('Email', email ?? '-'),
                            _LockedRow('CNIC', maskCnic(user.cnic ?? '')),
                            _LockedRow(
                              'Date of birth',
                              user.dob == null
                                  ? '-'
                                  : DateFormat('d MMM yyyy').format(user.dob!),
                            ),
                            _LockedRow(
                              'Account type',
                              user.role == UserRole.rider
                                  ? 'Rider'
                                  : 'Customer',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      PrimaryButton(
                        label: 'Save changes',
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

class _LockedRow extends StatelessWidget {
  const _LockedRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: context.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}
