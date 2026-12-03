import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../data/models/rider_application.dart';

class RiderDocumentPhoto extends StatelessWidget {
  const RiderDocumentPhoto(this.bytes, {super.key});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Image.memory(
      bytes,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stack) =>
          const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }
}

void showRiderDocument(
  BuildContext context,
  RiderDocument kind,
  Uint8List bytes,
) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      child: Column(
        children: [
          ListTile(
            title: Text(kind.label),
            trailing: IconButton(
              tooltip: 'Close photo',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ),
          Expanded(
            child: InteractiveViewer(
              maxScale: 6,
              child: Center(child: RiderDocumentPhoto(bytes)),
            ),
          ),
        ],
      ),
    ),
  );
}
