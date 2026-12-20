import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/utils/errors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/fare_offer.dart';
import '../../../data/repositories/fare_offer_repository.dart';
import '../../auth/auth_providers.dart';
import '../home/job_providers.dart';

class RiderFareOfferAction extends ConsumerStatefulWidget {
  final String shipmentId;
  final int jobPrice;
  const RiderFareOfferAction({
    super.key,
    required this.shipmentId,
    required this.jobPrice,
  });

  @override
  ConsumerState<RiderFareOfferAction> createState() =>
      _RiderFareOfferActionState();
}

class _RiderFareOfferActionState extends ConsumerState<RiderFareOfferAction> {
  bool _withdrawing = false;

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openOfferDialog(String riderId, int? initialFare) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FareOfferDialog(
        shipmentId: widget.shipmentId,
        riderId: riderId,
        jobPrice: widget.jobPrice,
        initialAmount: initialFare,
      ),
    );
  }

  Future<void> _withdraw(String riderId) async {
    if (_withdrawing) return;
    setState(() => _withdrawing = true);
    try {
      await ref
          .read(fareOfferRepositoryProvider)
          .withdrawOffer(shipmentId: widget.shipmentId, riderId: riderId);
      if (mounted) _snack('Offer withdrawn.');
    } on FareOfferException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) {
        _snack(
          actionError(e, 'Could not withdraw your offer. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _withdrawing = false);
    }
  }

  Widget _withdrawButton(String riderId) {
    return OutlinedButton.icon(
      onPressed: _withdrawing ? null : () => _withdraw(riderId),
      icon: _withdrawing
          ? const SizedBox(
              height: 16,
              width: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.danger,
              ),
            )
          : const Icon(Icons.close),
      label: Text(_withdrawing ? 'Withdrawing...' : 'Withdraw offer'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: const BorderSide(color: AppColors.danger),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
    if (uid == null) return const SizedBox.shrink();

    final provider = riderFareOfferProvider((widget.shipmentId, uid));
    return ref
        .watch(provider)
        .when(
          loading: () =>
              const PrimaryButton(label: 'Send fare offer', isLoading: true),
          error: (_, _) => PrimaryButton(
            label: 'Retry loading offer',
            onPressed: () => ref.invalidate(provider),
          ),
          data: (offer) {
            if (offer == null || offer.isWithdrawn) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (offer != null) ...[
                    const Text('Offer withdrawn'),
                    const SizedBox(height: 6),
                  ],
                  PrimaryButton(
                    label: offer == null
                        ? 'Send fare offer'
                        : 'Send a new offer',
                    icon: Icons.payments_outlined,
                    onPressed: () => _openOfferDialog(uid, offer?.fare),
                  ),
                ],
              );
            }

            if (offer.isAccepted) {
              return const Text(
                'Offer accepted. Opening your delivery...',
                textAlign: TextAlign.center,
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Waiting for the customer',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  'Your offer: ${formatRs(offer.fare)}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _withdrawing
                            ? null
                            : () => _openOfferDialog(uid, offer.fare),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.green,
                          side: const BorderSide(color: AppColors.green),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Edit offer'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: _withdrawButton(uid)),
                  ],
                ),
              ],
            );
          },
        );
  }
}

class _FareOfferDialog extends ConsumerStatefulWidget {
  final String shipmentId;
  final String riderId;
  final int jobPrice;
  final int? initialAmount;

  const _FareOfferDialog({
    required this.shipmentId,
    required this.riderId,
    required this.jobPrice,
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
    final bounds = FareOffer.fareBounds(widget.jobPrice);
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
                final fare = int.tryParse(value ?? '');
                if (fare == null || fare < bounds.min || fare > bounds.max) {
                  return 'Enter an amount from ${bounds.min} to ${bounds.max}.';
                }
                return null;
              },
              onSaved: (value) => _amount = int.parse(value!),
              onFieldSubmitted: (_) => _send(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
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
            _sending ? 'Sending...' : (editing ? 'Save offer' : 'Send offer'),
          ),
        ),
      ],
    );
  }
}
