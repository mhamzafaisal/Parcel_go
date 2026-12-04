import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/errors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/fare_offer.dart';
import '../../../data/repositories/fare_offer_repository.dart';
import '../../auth/auth_providers.dart';

final _riderFareOfferProvider = StreamProvider.autoDispose
    .family<FareOffer?, (String, String)>((ref, key) {
      return ref
          .watch(fareOfferRepositoryProvider)
          .watchRiderOffer(key.$1, key.$2);
    });

class RiderFareOfferAction extends ConsumerWidget {
  final String shipmentId;
  const RiderFareOfferAction({super.key, required this.shipmentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
    if (uid == null) return const SizedBox.shrink();

    final provider = _riderFareOfferProvider((shipmentId, uid));
    return ref
        .watch(provider)
        .when(
          loading: () =>
              const PrimaryButton(label: 'Send fare offer', isLoading: true),
          error: (_, _) => PrimaryButton(
            label: 'Retry loading offer',
            onPressed: () => ref.invalidate(provider),
          ),
          data: (offer) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (offer != null) ...[
                Text('Offer sent · ${formatRs(offer.amount)}'),
                const SizedBox(height: 6),
              ],
              PrimaryButton(
                label: offer == null ? 'Send fare offer' : 'Edit fare offer',
                icon: Icons.payments_outlined,
                onPressed: () => showDialog<void>(
                  context: context,
              barrierDismissible: false,
                  builder: (_) => _FareOfferDialog(
                    shipmentId: shipmentId,
                    riderId: uid,
                    initialAmount: offer?.amount,
                  ),
                ),
              ),
            ],
          ),
        );
  }
}

class _FareOfferDialog extends ConsumerStatefulWidget {
  final String shipmentId;
  final String riderId;
  final int? initialAmount;

  const _FareOfferDialog({
    required this.shipmentId,
    required this.riderId,
    required this.initialAmount,
  });

  @override
  ConsumerState<_FareOfferDialog> createState() => _FareOfferDialogState();
}

class _FareOfferDialogState extends ConsumerState<_FareOfferDialog> {
  final _form = GlobalKey<FormState>();
  bool _sending = false;
  String? _error;
  late int _amount;

  Future<void> _send() async {
    if (_sending || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await ref
          .read(fareOfferRepositoryProvider)
          .sendOffer(
            shipmentId: widget.shipmentId,
            riderId: widget.riderId,
            amount: _amount,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is FareOfferException
            ? e.message
            : actionError(
                e,
                'Could not send your fare offer. Please try again.',
              );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initialAmount != null;
    return AlertDialog(
      title: Text(editing ? 'Edit fare offer' : 'Send fare offer'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: widget.initialAmount?.toString(),
              autofocus: true,
              enabled: !_sending,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Fare (PKR)'),
              validator: (value) {
                final amount = int.tryParse(value ?? '');
                if (amount == null ||
                    amount < 1 ||
                    amount > FareOffer.maxAmount) {
                  return 'Enter an amount from 1 to ${FareOffer.maxAmount}.';
                }
                return null;
              },
              onSaved: (value) => _amount = int.parse(value!),
              onFieldSubmitted: (_) => _send(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: Text(
            _sending ? 'Sending…' : (editing ? 'Save offer' : 'Send offer'),
          ),
        ),
      ],
    );
  }
}
