import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' as picker;

import '../utils/image_source.dart';

class ImageUploadException implements Exception {
  final String message;

  const ImageUploadException(this.message);

  @override
  String toString() => message;
}

/// Opens the platform file dialog / photo picker and returns the raw files.
typedef DeviceImagePicker = Future<List<Uint8List>> Function(int limit);

/// Lets users add photos from their own computer or phone.
///
/// The project has no Firebase Storage bucket, so photos are scaled down,
/// compressed to JPEG, and saved inside the Firestore document itself.
class ImageUploadService {
  ImageUploadService({DeviceImagePicker? devicePicker})
      : _devicePicker = devicePicker ?? _pickFromDevice;

  static ImageUploadService instance = ImageUploadService();

  static const int _maxEdge = 900;
  static const int _thumbnailEdge = 200;
  static const int _maxFileBytes = 25 * 1024 * 1024;

  final DeviceImagePicker _devicePicker;

  /// Returns up to [limit] photos ready to store, or an empty list when the
  /// user closes the dialog.
  Future<List<String>> pickImages({int limit = 1}) async {
    if (limit < 1) return const [];
    final List<Uint8List> files;
    try {
      files = await _devicePicker(limit);
    } on ImageUploadException {
      rethrow;
    } catch (_) {
      throw const ImageUploadException(
        'Unable to open the file picker on this device.',
      );
    }
    return [
      for (final bytes in files.take(limit)) await toStoredImage(bytes),
    ];
  }

  Future<String?> pickSingle() async {
    final images = await pickImages();
    return images.isEmpty ? null : images.first;
  }

  Future<String> toStoredImage(Uint8List bytes) =>
      _compress(bytes, maxEdge: _maxEdge);

  /// Small copy of an uploaded photo. Orders repeat the image of every line
  /// item, so full-size photos would push them over Firestore's size limit.
  Future<String> toThumbnail(String imagePath) async {
    if (!ImageSource.isUploaded(imagePath)) return imagePath;
    final bytes = ImageSource.decode(imagePath);
    if (bytes == null) return '';
    try {
      return await _compress(bytes, maxEdge: _thumbnailEdge);
    } on ImageUploadException {
      return '';
    }
  }

  static Future<List<Uint8List>> _pickFromDevice(int limit) async {
    final imagePicker = picker.ImagePicker();
    final List<picker.XFile> files;
    if (limit == 1) {
      final file = await imagePicker.pickImage(
        source: picker.ImageSource.gallery,
      );
      files = [?file];
    } else {
      files = await imagePicker.pickMultiImage(limit: limit);
    }
    return [for (final file in files.take(limit)) await file.readAsBytes()];
  }

  static Future<String> _compress(
    Uint8List bytes, {
    required int maxEdge,
  }) async {
    if (bytes.length > _maxFileBytes) {
      throw const ImageUploadException(
        'That photo is too large. Please choose one under 25 MB.',
      );
    }

    final ui.Image decoded;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          final longest = width > height ? width : height;
          if (longest <= maxEdge) {
            return ui.TargetImageSize(width: width, height: height);
          }
          final scale = maxEdge / longest;
          return ui.TargetImageSize(
            width: (width * scale).round().clamp(1, maxEdge),
            height: (height * scale).round().clamp(1, maxEdge),
          );
        },
      );
      decoded = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (_) {
      throw const ImageUploadException(
        'That file is not a supported image. Please use JPG, PNG, or WebP.',
      );
    }

    final width = decoded.width;
    final height = decoded.height;
    final raw = await decoded.toByteData();
    decoded.dispose();
    if (raw == null) {
      throw const ImageUploadException('Unable to read that photo.');
    }

    // JPEG has no transparency: blend premultiplied pixels onto white.
    final rgba = Uint8List.fromList(raw.buffer.asUint8List());
    for (var i = 0; i < rgba.length; i += 4) {
      final missing = 255 - rgba[i + 3];
      if (missing == 0) continue;
      for (var c = 0; c < 3; c++) {
        rgba[i + c] = (rgba[i + c] + missing).clamp(0, 255);
      }
      rgba[i + 3] = 255;
    }

    var image = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      numChannels: 4,
    );
    while (true) {
      for (final quality in const [82, 70, 58, 46]) {
        final stored = ImageSource.encode(
          img.encodeJpg(image, quality: quality),
        );
        if (stored.length <= ImageSource.maxDataUriLength) return stored;
      }
      image = img.copyResize(image, width: (image.width * 0.75).round());
    }
  }
}
