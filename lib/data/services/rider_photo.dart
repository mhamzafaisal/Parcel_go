import 'dart:typed_data';

import 'package:image/image.dart' as image;

import '../models/rider_application.dart';

/// Re-encodes the picked image as JPEG and removes all EXIF metadata.
Uint8List? prepareRiderPhoto((Uint8List, RiderDocument) input) {
  final (bytes, kind) = input;
  final decoded = image.decodeImage(bytes, frame: 0);
  if (decoded == null) return null;
  final photo = image.bakeOrientation(decoded)..exif = image.ExifData();
  final maxEdge = kind == RiderDocument.portrait ? 480 : 1650;
  final landscape = photo.width >= photo.height;
  final edge = landscape ? photo.width : photo.height;
  final resized = edge <= maxEdge
      ? photo
      : image.copyResize(
          photo,
          width: landscape ? maxEdge : null,
          height: landscape ? null : maxEdge,
          interpolation: image.Interpolation.average,
        );
  for (final quality in [86, 72, 60, 48]) {
    final jpeg = image.encodeJpg(resized, quality: quality);
    if (jpeg.length <= kind.maxBytes) return jpeg;
  }
  return null;
}
