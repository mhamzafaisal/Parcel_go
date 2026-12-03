import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/errors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/rider_application.dart';
import '../../data/repositories/rider_application_repository.dart';
import '../../data/services/auth_service.dart';
import '../rider/verification/rider_document_photo.dart';
import '../rider/verification/rider_verification_providers.dart';

class AdminRidersScreen extends ConsumerWidget {
  const AdminRidersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rider approvals'),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await ref.read(authServiceProvider).signOut();
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(friendlyError(error))));
                }
              }
            },
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: ref
          .watch(pendingRiderApplicationsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => ErrorView(
              error: error,
              onRetry: () => ref.invalidate(pendingRiderApplicationsProvider),
            ),
            data: (applications) {
              if (applications.isEmpty) {
                return const Center(
                  child: Text('No riders are waiting for review.'),
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: applications.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final application = applications[index];
                      final submitted = application.submittedAt?.toDate();
                      return AppCard(
                        child: ListTile(
                          leading: const Icon(Icons.person_search_outlined),
                          title: Text(application.name),
                          subtitle: Text(
                            [
                              application.vehicleModel,
                              if (submitted != null) formatDateTime(submitted),
                            ].join(' • '),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(
                            '/admin/riders/review',
                            extra: application,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
    );
  }
}

class AdminRiderReviewScreen extends ConsumerStatefulWidget {
  const AdminRiderReviewScreen({super.key, required this.application});

  final RiderApplication application;

  @override
  ConsumerState<AdminRiderReviewScreen> createState() =>
      _AdminRiderReviewScreenState();
}

class _AdminRiderReviewScreenState
    extends ConsumerState<AdminRiderReviewScreen> {
  bool _saving = false;

  Future<String?> _rejectionReason() {
    final form = GlobalKey<FormState>();
    var reason = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject application'),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            maxLines: 3,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Reason shown to the rider',
            ),
            onChanged: (value) => reason = value.trim(),
            validator: (_) => reason.isEmpty ? 'Enter a reason' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.of(context).pop(reason);
              }
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Future<void> _review(Uint8List portrait, {String? rejectionReason}) async {
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (_saving || uid == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(riderApplicationRepositoryProvider)
          .review(
            application: widget.application,
            adminUid: uid,
            portrait: portrait,
            rejectionReason: rejectionReason,
          )
          .timeout(const Duration(seconds: 25));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            rejectionReason == null
                ? 'Rider approved.'
                : 'Application rejected.',
          ),
        ),
      );
      context.go('/admin/riders');
    } catch (error) {
      if (!mounted) return;
      final changed = error is RiderApplicationChanged;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            changed
                ? 'This application has changed. Open it again from the list.'
                : actionError(
                    error,
                    'Could not save the decision. Please try again.',
                  ),
          ),
        ),
      );
      if (changed) context.go('/admin/riders');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final application = widget.application;
    final theme = Theme.of(context);
    final documents = riderDocumentsProvider(application);
    return Scaffold(
      appBar: AppBar(title: const Text('Review rider')),
      body: ref
          .watch(documents)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => ErrorView(
              error: error,
              onRetry: () => ref.invalidate(documents),
              title: 'Could not load the documents',
            ),
            data: (photos) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            application.name,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${application.vehicleType} • ${application.vehicleModel}',
                          ),
                          Text(
                            'Registration ${application.registrationNumber}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('Documents', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    for (final kind in RiderDocument.values)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox.square(
                          dimension: 48,
                          child: RiderDocumentPhoto(photos[kind]!),
                        ),
                        title: Text(kind.label),
                        trailing: const Icon(Icons.zoom_in),
                        onTap: () =>
                            showRiderDocument(context, kind, photos[kind]!),
                      ),
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Approve rider',
                      icon: Icons.verified_outlined,
                      isLoading: _saving,
                      onPressed: () => _review(photos[RiderDocument.portrait]!),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () async {
                              final reason = await _rejectionReason();
                              if (reason == null || !mounted) return;
                              await _review(
                                photos[RiderDocument.portrait]!,
                                rejectionReason: reason,
                              );
                            },
                      child: const Text('Reject with reason'),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}
