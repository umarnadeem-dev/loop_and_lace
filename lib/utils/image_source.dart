import 'dart:convert';
import 'dart:typed_data';

import 'local_image_gallery.dart';

/// Helpers for the two kinds of image strings stored in Firestore:
/// bundled asset paths (`assets/images/...`) and photos uploaded from the
/// user's device (`data:image/jpeg;base64,...`).
class ImageSource {
  const ImageSource._();

  /// Upper bound for one stored photo. Firestore documents are limited to
  /// 1 MiB and a listing holds up to four photos plus a copy of the cover.
  static const int maxDataUriLength = 180000;

  static final RegExp _dataPrefix = RegExp(
    r'^data:image/(jpeg|jpg|png|webp|gif);base64,',
    caseSensitive: false,
  );

  static final Map<String, Uint8List> _decoded = {};
  static const int _maxCacheEntries = 80;

  static bool isUploaded(String path) => _dataPrefix.hasMatch(path.trim());

  /// Whether [path] may be saved on a listing, category, or profile.
  static bool isValid(String path) {
    final trimmed = path.trim();
    if (LocalImageGallery.isValidLocalAssetPath(trimmed)) return true;
    return isUploaded(trimmed) && trimmed.length <= maxDataUriLength;
  }

  static String encode(Uint8List jpegBytes) =>
      'data:image/jpeg;base64,${base64Encode(jpegBytes)}';

  /// Decoded bytes of an uploaded photo, cached so that rebuilding a list
  /// reuses the same instance and does not flicker. Null when malformed.
  static Uint8List? decode(String path) {
    final trimmed = path.trim();
    final cached = _decoded[trimmed];
    if (cached != null) return cached;
    final match = _dataPrefix.firstMatch(trimmed);
    if (match == null) return null;
    try {
      final bytes = base64Decode(trimmed.substring(match.end));
      if (_decoded.length >= _maxCacheEntries) {
        _decoded.remove(_decoded.keys.first);
      }
      return _decoded[trimmed] = bytes;
    } on FormatException {
      return null;
    }
  }
}
