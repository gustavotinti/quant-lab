import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';

/// OAuth *web* client of the Firebase project (client_type 3 in
/// google-services.json). google_sign_in v7 needs it to return an idToken.
/// A public identifier, not a secret.
const _serverClientId =
    '1025412444243-t6or96doo73f02qmj0qc0bagu4c9202a.apps.googleusercontent.com';

/// Initializes Firebase and Google Sign-In (Android only; options come from
/// google-services.json). Called in the background so it never delays the
/// first frame.
Future<void> initializeFirebase() async {
  await Firebase.initializeApp();
  await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);
}

/// Google Sign-In v7 -> Firebase credential flow.
///
/// SDK singletons are read lazily, so constructing this class before
/// [initializeFirebase] completes is safe.
class FirebaseAuthRepository implements AuthRepository {
  const FirebaseAuthRepository();

  FirebaseAuth get _auth => FirebaseAuth.instance;
  GoogleSignIn get _google => GoogleSignIn.instance;

  @override
  Stream<AppUser?> authStateChanges() => _auth.authStateChanges().map(
    (user) => user == null ? null : AppUser(uid: user.uid, email: user.email),
  );

  @override
  Future<void> signIn() async {
    try {
      final account = await _google.authenticate();
      final credential = GoogleAuthProvider.credential(
        idToken: account.authentication.idToken,
      );
      await _auth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthCancelled();
      }
      throw AuthError(e);
    } on FirebaseAuthException catch (e) {
      throw AuthError(e, userMessage: e.message);
    } on FirebaseException catch (e) {
      throw AuthError(e);
    } on Exception catch (e) {
      // e.g. a PlatformException from the Credential Manager.
      throw AuthError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _google.signOut();
      await _auth.signOut();
    } on FirebaseException catch (e) {
      throw AuthError(e, userMessage: 'Sign-out failed. Try again.');
    } on GoogleSignInException catch (e) {
      throw AuthError(e, userMessage: 'Sign-out failed. Try again.');
    }
  }
}
