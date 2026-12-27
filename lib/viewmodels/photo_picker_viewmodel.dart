import 'package:flutter/foundation.dart';

import '../services/image_upload_service.dart';
import 'view_model_support.dart';

/// ViewModel for the single-photo picker sheet.
class PhotoPickerViewModel extends ChangeNotifier with SafeNotifier {
  PhotoPickerViewModel({ImageUploadService? imageUploadService})
    : _service = imageUploadService ?? ImageUploadService.instance;

  final ImageUploadService _service;
  bool _isUploading = false;
  String? _errorMessage;

  bool get isUploading => _isUploading;
  String? get errorMessage => _errorMessage;

  /// Returns the chosen photo, or null when cancelled or failed.
  Future<String?> upload() async {
    _isUploading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await _service.pickSingle();
    } on ImageUploadException catch (e) {
      _errorMessage = e.message;
      return null;
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }
}
