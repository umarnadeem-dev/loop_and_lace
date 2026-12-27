import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/user_profile_service.dart';
import '../utils/screen_catalog.dart';

/// ViewModel managing authentication state and actions for
/// [LoginScreen], [SignUpScreen], and [ForgotPasswordScreen].
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    AuthService? authService,
    UserProfileService? userProfileService,
  })  : _authService = authService ?? AuthService.instance,
        _userProfileService =
            userProfileService ?? UserProfileService.instance;

  final AuthService _authService;
  final UserProfileService _userProfileService;

  bool _isEmailLoading = false;
  bool _isGoogleLoading = false;
  bool _isResetLoading = false;
  bool _emailSent = false;
  String? _errorMessage;
  AppRole _selectedRole = AppRole.customer;

  bool get isEmailLoading => _isEmailLoading;
  bool get isGoogleLoading => _isGoogleLoading;
  bool get isResetLoading => _isResetLoading;
  bool get isBusy => _isEmailLoading || _isGoogleLoading || _isResetLoading;
  bool get emailSent => _emailSent;
  String? get errorMessage => _errorMessage;
  AppRole get selectedRole => _selectedRole;

  AuthService get authService => _authService;
  UserProfileService get userProfileService => _userProfileService;

  void selectRole(AppRole role) {
    if (_selectedRole == role || isBusy) return;
    _selectedRole = role;
    notifyListeners();
  }

  void clearMessages() {
    if (_errorMessage == null && !_emailSent) return;
    _errorMessage = null;
    _emailSent = false;
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _errorMessage = null;
    _isEmailLoading = true;
    notifyListeners();

    try {
      final credential = await _authService.signIn(
        email: email.trim(),
        password: password,
      );
      if (credential.user != null) {
        await _userProfileService.ensureUserDocument(credential.user!);
      }
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on UserProfileException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isEmailLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _errorMessage = null;
    _isEmailLoading = true;
    notifyListeners();

    final trimmedName = fullName.trim();
    final applyAsVendor = _selectedRole == AppRole.vendor;
    try {
      final credential = await _authService.signUp(
        fullName: trimmedName,
        email: email.trim(),
        password: password,
      );
      if (credential.user != null) {
        await _userProfileService.ensureUserDocument(
          credential.user!,
          preferredName: trimmedName,
          applyAsVendor: applyAsVendor,
        );
      }
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on UserProfileException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isEmailLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle({bool applyAsVendor = false}) async {
    _errorMessage = null;
    _isGoogleLoading = true;
    notifyListeners();

    try {
      final credential = await _authService.signInWithGoogle();
      if (credential == null) {
        return false;
      }
      if (credential.user != null) {
        await _userProfileService.ensureUserDocument(
          credential.user!,
          applyAsVendor: applyAsVendor,
        );
      }
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on UserProfileException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isGoogleLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendPasswordReset({required String email}) async {
    _errorMessage = null;
    _emailSent = false;
    _isResetLoading = true;
    notifyListeners();

    try {
      await _authService.sendPasswordResetEmail(email: email.trim());
      _emailSent = true;
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isResetLoading = false;
      notifyListeners();
    }
  }
}
