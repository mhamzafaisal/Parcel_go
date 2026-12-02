import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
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

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _cnic = TextEditingController();
  final _city = TextEditingController();
  final _dobText = TextEditingController();

  UserRole _role = UserRole.customer;
  DateTime? _dob;
  bool _accepted = false;
  bool _saving = false;
  bool _loggingOut = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _cnic.dispose();
    _city.dispose();
    _dobText.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDob() async {
    final now = DateTime.now().toUtc();
    final year = now.year - 18;
    final latest = DateTime(
      year,
      now.month,
      min(now.day, DateUtils.getDaysInMonth(year, now.month)),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? latest,
      firstDate: DateTime(1900),
      lastDate: latest,
      helpText: 'Date of birth',
    );
    if (!mounted || picked == null) return;
    setState(() {
      _dob = picked;
      _dobText.text = DateFormat('d MMM yyyy').format(picked);
    });
  }

  String? _validateDob(String? _) {
    final dob = _dob;
    if (dob == null) return 'Choose your date of birth';
    if (!isAdult(dob, DateTime.now().toUtc())) {
      return 'You must be at least 18 years old';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    if (normalizePkPhone(value ?? '') == null) {
      return 'Enter a valid mobile number, e.g. 03001234567';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_saving || _loggingOut) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_accepted) {
      _snack('Please accept the terms to continue');
      return;
    }
    final firebaseUser = ref.read(authServiceProvider).currentUser;
    if (firebaseUser == null) {
      context.go('/login');
      return;
    }

    final dob = _dob!;
    final user = AppUser(
      uid: firebaseUser.uid,
      name: _name.text.trim(),
      email: firebaseUser.email,
      phone: normalizePkPhone(_phone.text)!,
      role: _role,
      dob: DateTime.utc(dob.year, dob.month, dob.day),
      cnic: normalizeCnic(_cnic.text),
      city: _city.text.trim(),
    );

    setState(() => _saving = true);
    try {
      await ref
          .read(userRepositoryProvider)
          .registerUser(user)
          .timeout(const Duration(seconds: 20));
      // Home ka route profile milne par khulta hai.
    } on TimeoutException catch (e) {
      if (mounted) _snack(friendlyError(e));
    } on FirebaseException catch (e) {
      debugPrint('Register failed: ${e.code}');
      if (!mounted) return;
      if (e.code == 'permission-denied') {
        _snack(
          'Could not create the account. This CNIC may already be registered with another email.',
        );
      } else {
        _snack(
          actionError(e, 'Could not create your account. Please try again.'),
        );
      }
    } catch (_) {
      if (mounted) _snack('Could not create your account. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logOut() async {
    if (_saving || _loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await ref.read(authServiceProvider).signOut();
      if (mounted) context.go('/login');
    } catch (e) {
      if (mounted) _snack(friendlyError(e));
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authServiceProvider).currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Complete your profile'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.verified, color: AppColors.green),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Verified email',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            Text(
                              email,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _saving || _loggingOut ? null : _logOut,
                        child: Text(
                          'Log out',
                          style: TextStyle(color: context.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'I want to',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                _RoleCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'Send parcels',
                  subtitle: 'I am a customer',
                  selected: _role == UserRole.customer,
                  onTap: () => setState(() => _role = UserRole.customer),
                ),
                const SizedBox(height: 12),
                _RoleCard(
                  icon: Icons.two_wheeler_outlined,
                  title: 'Deliver parcels',
                  subtitle: 'I am a rider. I will be asked for documents.',
                  selected: _role == UserRole.rider,
                  onTap: () => setState(() => _role = UserRole.rider),
                ),
                const SizedBox(height: 24),
                AppTextField(
                  label: 'Full name',
                  hint: 'As on your CNIC',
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
                  validator: _validatePhone,
                ),
                const SizedBox(height: 6),
                Text(
                  'Used to contact you about deliveries. It is not verified by SMS.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Text(
                  'Date of birth',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.ink,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _dobText,
                  readOnly: true,
                  onTap: _pickDob,
                  validator: _validateDob,
                  decoration: InputDecoration(
                    hintText: 'Choose your date of birth',
                    prefixIcon: Icon(Icons.cake_outlined, color: context.muted),
                    suffixIcon: Icon(
                      Icons.calendar_month,
                      color: context.muted,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'CNIC number',
                  hint: '12345-1234567-1',
                  icon: Icons.badge_outlined,
                  controller: _cnic,
                  keyboardType: TextInputType.number,
                  inputFormatters: [CnicInputFormatter()],
                  validator: validateCnic,
                ),
                const SizedBox(height: 6),
                Text(
                  'Used for verification. It is never shown to other users.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'City',
                  hint: 'e.g. Faisalabad',
                  icon: Icons.location_city_outlined,
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 40,
                  validator: validateCity,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.green,
                  value: _accepted,
                  onChanged: (value) =>
                      setState(() => _accepted = value ?? false),
                  title: const Text(
                    'I confirm that these details are correct and I accept the terms of use.',
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Create account',
                  isLoading: _saving,
                  onPressed: _loggingOut ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 200),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppColors.green.withAlpha(0x20) : context.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.green : context.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 30, color: AppColors.green),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? AppColors.green : context.line,
            ),
          ],
        ),
      ),
    );
  }
}
