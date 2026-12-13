import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuthService {
  static const String serverClientId =
      '300944378866-bbj5h98f33pa8j42695elq7b5ttaknps.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  Future<void>? _initialization;
  String? _idToken;

  Future<String?> getIdToken() async {
    if (_idToken != null) return _idToken;

    await (_initialization ??= _googleSignIn.initialize(
      serverClientId: serverClientId,
    ));

    try {
      final account = await _googleSignIn.authenticate();
      final authentication = account.authentication;
      final idToken = authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Google did not return an ID token.');
      }

      _idToken = idToken;
      return _idToken;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    _idToken = null;
    if (_initialization == null) return;

    await _initialization;
    await _googleSignIn.signOut();
  }
}
