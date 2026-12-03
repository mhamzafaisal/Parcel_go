import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/messenger.dart';
import '../../app/theme.dart';
import '../../core/utils/errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/account_deletion_service.dart';
import '../../data/services/auth_service.dart';
import '../auth/account_deletion_provider.dart';
import '../auth/auth_providers.dart';

class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _understood = false;
  bool _busy = false;
  double _progress = 0;
  String _status = '';

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _delete() async {
    if (_busy || ref.read(deletionInProgressProvider)) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_understood) {
      _snack('Please tick the box to confirm');
      return;
    }

    final auth = ref.read(authServiceProvider);
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    final user = ref.read(appUserProvider).value;
    final resumeWithoutProfile =
        ref.read(pendingAccountDeletionProvider).value == uid;
    if (user?.uid != uid && !resumeWithoutProfile) return;

    final service = ref.read(accountDeletionServiceProvider);
    final inProgress = ref.read(deletionInProgressProvider.notifier);
    final pending = ref.read(pendingAccountDeletionProvider.notifier);

    setState(() {
      _busy = true;
      _progress = 0;
      _status = 'Checking your password...';
    });
    inProgress.set(true);
    try {
      await auth.reauthenticate(_password.text);
      if (auth.currentUser?.uid != uid) {
        throw FirebaseAuthException(code: 'unauthenticated');
      }
      await service.deleteEverything(
        uid: uid,
        resumeWithoutProfile: resumeWithoutProfile,
        beforeProfileRemoval: () => pending.set(uid, true),
        onProgress: (message, fraction) {
          if (mounted) {
            setState(() {
              _status = message;
              _progress = fraction;
            });
          }
        },
      );
      if (mounted) {
        setState(() {
          _status = 'Removing your login...';
          _progress = 0.99;
        });
      }
      await auth.deleteAuthUser(expectedUid: uid);
      rootMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Your account and data were deleted.')),
        );
      try {
        await pending.set(uid, false);
      } catch (e) {
        debugPrint('Could not clear the local account deletion marker: $e');
      }
    } on DeletionBlocked catch (e) {
      if (mounted) _snack(e.message);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        _snack(
          e.code == 'requires-recent-login'
              ? 'Enter your password again to finish deleting your account.'
              : passwordError(e),
        );
      }
    } catch (e) {
      debugPrint('Account deletion failed: $e');
      if (mounted) {
        _snack(
          actionError(
            e,
            'Could not finish deleting your account. Tap Delete my account to try again.',
          ),
        );
      }
    } finally {
      inProgress.set(false);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appUserProvider).value;
    final uid = ref.watch(authStateProvider).value?.uid;
    final pending = ref.watch(pendingAccountDeletionProvider).value;
    final finishingLogin = user == null && uid != null && uid == pending;
    final isRider = user?.role == UserRole.rider;
    final items = <String>[
      'Your profile: name, phone, CNIC, date of birth, city',
      'Saved addresses and notifications',
      if (isRider)
        'Your earnings, ratings and rating summary'
      else
        'Your bookings with their photos, delivery codes and tracking history',
      'Your login (email and password)',
    ];

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Delete account')),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            finishingLogin
                                ? 'Enter your password to finish deleting your account.'
                                : 'This permanently deletes your account and cannot be undone.',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!finishingLogin) ...[
                    const SizedBox(height: 20),
                    Text(
                      'What will be deleted',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.remove, size: 18, color: context.muted),
                            const SizedBox(width: 8),
                            Expanded(child: Text(item)),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      isRider
                          ? 'Parcels you delivered stay in the customers\' history, but without your account.'
                          : 'Wait until your parcels on the way are delivered before deleting your account.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  if (user?.deleting == true && !_busy) ...[
                    const SizedBox(height: 16),
                    AppCard(
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: context.muted),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'A previous deletion did not finish. Enter your password to continue.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  AppTextField(
                    label: 'Enter your password to confirm',
                    icon: Icons.lock_outline,
                    controller: _password,
                    obscureText: _obscure,
                    suffix: IconButton(
                      tooltip: _obscure ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility : Icons.visibility_off,
                        color: context.muted,
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Enter your password' : null,
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.danger,
                    value: _understood,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _understood = v ?? false),
                    title: const Text(
                      'I understand that my data will be deleted for good.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_busy) ...[
                    LinearProgressIndicator(
                      value: _progress == 0 ? null : _progress,
                      color: AppColors.danger,
                      backgroundColor: context.line,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _status,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: _busy || (user == null && !finishingLogin)
                          ? null
                          : _delete,
                      icon: const Icon(Icons.delete_forever),
                      label: const Text(
                        'Delete my account',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: AppColors.white,
                        disabledBackgroundColor: AppColors.danger.withAlpha(
                          0x88,
                        ),
                        disabledForegroundColor: AppColors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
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
}
