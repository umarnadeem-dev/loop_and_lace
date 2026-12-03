import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// User-friendly authentication exception mapped from Firebase errors.
class AuthException implements Exception {
  final String message;
  final String? code;

  const AuthException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Encapsulates all Firebase Authentication operations away from UI widgets.
class AuthService {
  AuthService({FirebaseAuth? firebaseAuth}) : _injectedAuth = firebaseAuth;

  static final AuthService instance = AuthService();

  final FirebaseAuth? _injectedAuth;

  bool get isFirebaseConfigured =>
      _injectedAuth != null || Firebase.apps.isNotEmpty;

  FirebaseAuth get _auth {
    if (_injectedAuth != null) {
      return _injectedAuth;
    }
    if (Firebase.apps.isEmpty) {
      throw const AuthException(
        'Firebase is not configured yet. Please add your Firebase configuration files and restart the app.',
        code: 'not-configured',
      );
    }
    return FirebaseAuth.instance;
  }

  /// Emits when authentication state or user profile (e.g. displayName) changes.
  Stream<User?> get userChanges {
    if (!isFirebaseConfigured) {
      return Stream<User?>.value(null);
    }
    return _auth.userChanges();
  }

  /// Currently signed-in Firebase user, if any.
  User? get currentUser => isFirebaseConfigured ? _auth.currentUser : null;

  /// Returns a friendly name for display (displayName, falling back to email).
  static String displayNameOrEmail(User? user) {
    final name = user?.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final email = user?.email?.trim() ?? '';
    if (email.isNotEmpty) return email;
    return 'Crafter';
  }

  /// Returns first name when displayName is set, otherwise email.
  static String greetingLabel(User? user) {
    final name = user?.displayName?.trim() ?? '';
    if (name.isNotEmpty) {
      return name.split(RegExp(r'\s+')).first;
    }
    final email = user?.email?.trim() ?? '';
    if (email.isNotEmpty) return email;
    return 'Crafter';
  }

  Future<UserCredential> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(fullName.trim());
        await user.reload();
      }
      return credential;
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseError(e), code: e.code);
    } catch (_) {
      throw const AuthException(
        'Unable to create your account right now. Please try again.',
      );
    }
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseError(e), code: e.code);
    } catch (_) {
      throw const AuthException(
        'Unable to log in right now. Please try again.',
      );
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseError(e), code: e.code);
    } catch (_) {
      throw const AuthException(
        'Unable to send password reset email right now. Please try again.',
      );
    }
  }

  Future<void> updateDisplayName(String fullName) async {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty || !isFirebaseConfigured) return;
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.updateDisplayName(trimmed);
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseError(e), code: e.code);
    }
  }

  Future<void> signOut() async {
    if (!isFirebaseConfigured) return;
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseError(e), code: e.code);
    } catch (_) {
      throw const AuthException(
        'Unable to log out right now. Please try again.',
      );
    }
  }

  static String mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'user-not-found':
        return 'No account found with this email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
        return 'Invalid email or password. Please check your credentials and try again.';
      case 'email-already-in-use':
        return 'An account already exists with this email address.';
      case 'weak-password':
        return 'Please choose a stronger password (at least 6 characters).';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase Console.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'channel-error':
        return 'Please fill in all required fields.';
      default:
        return e.message?.isNotEmpty == true
            ? e.message!
            : 'Authentication failed. Please try again.';
    }
  }
}
