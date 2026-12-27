import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

/// What a View should tell the user after an action.
typedef ActionResult = ({String message, bool isError});

/// Ignores updates that arrive after the screen using a ViewModel has closed,
/// for example when a sheet is dismissed while it is still saving.
mixin SafeNotifier on ChangeNotifier {
  bool _isDisposed = false;

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// Returns [uid], or the signed-in user's id when none was given.
String resolveUid(String? uid) {
  final given = uid?.trim() ?? '';
  return given.isNotEmpty
      ? given
      : (AuthService.instance.currentUser?.uid ?? '');
}

/// Returns [email], or the signed-in user's email when none was given.
String resolveEmail(String? email) {
  final given = email?.trim() ?? '';
  return given.isNotEmpty
      ? given
      : (AuthService.instance.currentUser?.email ?? '');
}

/// Returns [name], or the signed-in user's name when none was given.
String resolveDisplayName(String? name) {
  final given = name?.trim() ?? '';
  return given.isNotEmpty
      ? given
      : AuthService.displayNameOrEmail(AuthService.instance.currentUser);
}

/// Signs out and returns an error message, or null when it worked.
Future<String?> signOutWith(AuthService authService) async {
  try {
    await authService.signOut();
    return null;
  } on AuthException catch (e) {
    return e.message;
  }
}
