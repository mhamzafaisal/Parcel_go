import 'package:flutter/material.dart';

import '../../app/theme.dart';

Future<bool> confirmCancelBooking(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cancel booking?'),
      content: const Text(
        'This parcel request will be cancelled and riders will no longer see it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Keep booking'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(
            'Cancel booking',
            style: TextStyle(color: AppColors.danger),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}
