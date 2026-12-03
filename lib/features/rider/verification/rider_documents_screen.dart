import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/errors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/rider_application.dart';
import '../../../data/repositories/rider_application_repository.dart';
import '../../../data/services/rider_photo.dart';
import '../../auth/auth_providers.dart';
import 'rider_document_photo.dart';
import 'rider_verification_providers.dart';

class RiderDocumentsScreen extends ConsumerWidget {
  const RiderDocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(appUserProvider).value;
    final application = ref.watch(riderApplicationProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rider verification'),
        actions: [
          TextButton(
            onPressed: () => context.go('/rider-home'),
            child: const Text('Dashboard'),
          ),
        ],
      ),
      body: application.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(riderApplicationProvider),
        ),
        data: (submission) {
          if (rider == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return switch (submission?.status) {
            RiderReviewStatus.approved => const _StatusMessage(
              icon: Icons.verified_outlined,
              title: 'Documents approved',
              message: 'You can go online from the rider dashboard.',
            ),
            RiderReviewStatus.pending => const _StatusMessage(
              icon: Icons.schedule,
              title: 'Documents under review',
              message:
                  'You can go online after an admin approves your application.',
            ),
            RiderReviewStatus.rejected => _RejectedForm(
              rider: rider,
              application: submission!,
            ),
            null => _DocumentForm(key: ValueKey(rider.uid), rider: rider),
          };
        },
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 42),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _RejectedForm extends ConsumerWidget {
  const _RejectedForm({required this.rider, required this.application});

  final AppUser rider;
  final RiderApplication application;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(riderDocumentsProvider(application))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(riderDocumentsProvider(application)),
          ),
          data: (documents) => _DocumentForm(
            key: ValueKey((rider.uid, application.submittedAt)),
            rider: rider,
            previous: application,
            previousDocuments: documents,
          ),
        );
  }
}

class _DocumentForm extends ConsumerStatefulWidget {
  const _DocumentForm({
    super.key,
    required this.rider,
    this.previous,
    this.previousDocuments = const {},
  });

  final AppUser rider;
  final RiderApplication? previous;
  final Map<RiderDocument, Uint8List> previousDocuments;

  @override
  ConsumerState<_DocumentForm> createState() => _DocumentFormState();
}

class _DocumentFormState extends ConsumerState<_DocumentForm> {
  final _form = GlobalKey<FormState>();
  late final _model = TextEditingController(
    text: widget.previous?.vehicleModel,
  );
  late final _registration = TextEditingController(
    text: widget.previous?.registrationNumber,
  );
  late final _documents = Map.of(widget.previousDocuments);
  late var _vehicleType = widget.previous?.vehicleType;
  RiderDocument? _picking;
  bool _submitting = false;

  @override
  void dispose() {
    _model.dispose();
    _registration.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _choosePhoto(RiderDocument kind) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose a photo'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
            if (kIsWeb ||
                defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.iOS)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
          ],
        ),
      ),
    );
    if (source == null || !mounted || _picking != null || _submitting) return;
    setState(() => _picking = kind);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 90,
      );
      if (file == null) return;
      if (await file.length() > 16 * 1024 * 1024) {
        if (mounted) _message('Choose a photo under 16 MB.');
        return;
      }
      final bytes = await compute(prepareRiderPhoto, (
        await file.readAsBytes(),
        kind,
      ));
      if (!mounted) return;
      if (bytes == null) {
        _message('Choose a clear JPEG or PNG photo of the document.');
        return;
      }
      setState(() => _documents[kind] = bytes);
    } catch (_) {
      if (mounted) _message('Could not open the photo. Please try again.');
    } finally {
      if (mounted) setState(() => _picking = null);
    }
  }

  Future<void> _submit() async {
    if (_submitting || _picking != null || !_form.currentState!.validate()) {
      return;
    }
    if (_documents.length != RiderDocument.values.length) {
      _message('Add all five photos to submit your documents.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      await ref
          .read(riderApplicationRepositoryProvider)
          .submit(
            rider: widget.rider,
            vehicleType: _vehicleType!,
            vehicleModel: _model.text.trim(),
            registrationNumber: _registration.text.trim().toUpperCase(),
            documents: _documents,
          )
          .timeout(const Duration(seconds: 30));
    } catch (error) {
      if (mounted) {
        _message(
          actionError(
            error,
            'Could not submit your documents. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _photoTile(RiderDocument kind) {
    final photo = _documents[kind];
    final busy = _picking != null || _submitting;
    return ListTile(
      leading: SizedBox.square(
        dimension: 40,
        child: photo == null
            ? const Icon(Icons.insert_drive_file_outlined)
            : ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: RiderDocumentPhoto(photo),
              ),
      ),
      title: Text(kind.label),
      subtitle: kind == RiderDocument.portrait
          ? const Text('Used as your customer-facing photo after approval')
          : null,
      onTap: photo == null
          ? (busy ? null : () => _choosePhoto(kind))
          : () => showRiderDocument(context, kind, photo),
      trailing: _picking == kind
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              tooltip: photo == null ? 'Add photo' : 'Replace photo',
              onPressed: busy ? null : () => _choosePhoto(kind),
              icon: Icon(
                photo == null
                    ? Icons.add_a_photo_outlined
                    : Icons.edit_outlined,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final previous = widget.previous;
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (previous != null) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Changes requested',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(previous.rejectionReason),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Text('Documents', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Upload a clear photo of each document for admin review.',
              ),
              const SizedBox(height: 12),
              for (final kind in RiderDocument.values) _photoTile(kind),
              const SizedBox(height: 20),
              Text('Vehicle details', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(labelText: 'Vehicle type'),
                items: [
                  for (final type in ['Motorcycle', 'Car', 'Van'])
                    DropdownMenuItem(value: type, child: Text(type)),
                ],
                onChanged: _submitting ? null : (type) => _vehicleType = type,
                validator: (value) =>
                    value == null ? 'Choose a vehicle type' : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Make and model',
                hint: 'e.g. Honda CD 70',
                controller: _model,
                maxLength: 60,
                validator: (value) => (value?.trim().length ?? 0) < 2
                    ? 'Enter the make and model'
                    : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Vehicle registration number',
                hint: 'e.g. ABC-123',
                controller: _registration,
                textCapitalization: TextCapitalization.characters,
                maxLength: 20,
                validator: (value) {
                  final plate = (value ?? '').trim().toUpperCase();
                  return RegExp(r'^[A-Z0-9][A-Z0-9 -]{0,18}[A-Z0-9]$')
                          .hasMatch(plate)
                      ? null
                      : 'Enter a registration number using letters and digits';
                },
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: previous == null
                    ? 'Submit for review'
                    : 'Resubmit for review',
                isLoading: _submitting,
                onPressed: _picking == null ? _submit : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
