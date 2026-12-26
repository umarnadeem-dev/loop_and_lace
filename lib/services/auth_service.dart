import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

typedef GoogleCredentialFetcher = Future<AuthCredential?> Function();
typedef GoogleSignOutHandler = Future<void> Function();

/// User-friendly authentication exception mapped from Firebase or Google errors.
class AuthException implements Exception {
  final String message;
  final String? code;

  const AuthException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Encapsulates all Firebase Authentication operations away from UI widgets.
class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
    this.googleCredentialFetcher,
    this.googleSignOutHandler,
  }) : _injectedAuth = firebaseAuth;

  static final AuthService instance = AuthService();

  final FirebaseAuth? _injectedAuth;
  @visibleForTesting
  final GoogleCredentialFetcher? googleCredentialFetcher;
  @visibleForTesting
  final GoogleSignOutHandler? googleSignOutHandler;
  Future<void>? _googleInitFuture;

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

  /// Signs in with Google via Firebase Authentication.
  /// Returns `null` if the user cancelled the Google sign-in prompt.
  Future<UserCredential?> signInWithGoogle() async {
    try {
      if (googleCredentialFetcher != null) {
        final credential = await googleCredentialFetcher!();
        if (credential == null) return null;
        return await _auth.signInWithCredential(credential);
      }

      if (kIsWeb) {
        final provider = GoogleAuthProvider()..addScope('email');
        return await _auth.signInWithPopup(provider);
      }

      final credential = await _fetchNativeGoogleCredential();
      if (credential == null) {
        return null;
      }
      return await _auth.signInWithCredential(credential);
    } on AuthException {
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw AuthException(mapGoogleSignInError(e), code: e.code.name);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return null;
      }
      throw AuthException(mapFirebaseError(e), code: e.code);
    } catch (_) {
      throw const AuthException(
        'Unable to sign in with Google right now. Please try again.',
      );
    }
  }

  Future<void> _ensureGoogleSignInInitialized() {
    return _googleInitFuture ??= GoogleSignIn.instance.initialize();
  }

  Future<AuthCredential?> _fetchNativeGoogleCredential() async {
    await _ensureGoogleSignInInitialized();
    final googleSignIn = GoogleSignIn.instance;

    if (!googleSignIn.supportsAuthenticate()) {
      throw const AuthException(
        'Google Sign-In is not supported on this platform yet. Please use Email & Password.',
        code: 'unsupported-platform',
      );
    }

    final account = await googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    final authz = await account.authorizationClient.authorizationForScopes(
      const <String>['email'],
    );

    if (idToken == null && authz?.accessToken == null) {
      throw const AuthException(
        'Google Sign-In did not return valid authentication tokens.',
        code: 'missing-google-tokens',
      );
    }

    return GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: authz?.accessToken,
    );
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
      if (googleSignOutHandler != null) {
        await googleSignOutHandler!();
      } else if (!kIsWeb && _googleInitFuture != null) {
        await GoogleSignIn.instance.signOut().catchError((_) {});
      }
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseError(e), code: e.code);
    } catch (_) {
      throw const AuthException(
        'Unable to log out right now. Please try again.',
      );
    }
  }

  static String mapGoogleSignInError(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Google sign-in was cancelled.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Google sign-in was interrupted. Please try again.';
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Google Sign-In is not configured for this app yet. Please verify your Firebase SHA-1 fingerprint and google-services.json.';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google Sign-In is currently unavailable on this device.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Google Sign-In dialog could not be opened right now.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'Selected Google account does not match the active session.';
      case GoogleSignInExceptionCode.unknownError:
        return e.description?.isNotEmpty == true
            ? e.description!
            : 'Google Sign-In failed. Please try again.';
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
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using a different sign-in method.';
      case 'weak-password':
        return 'Please choose a stronger password (at least 6 characters).';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Console.';
      case 'popup-blocked':
        return 'Sign-in popup was blocked by the browser. Please allow popups and try again.';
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
