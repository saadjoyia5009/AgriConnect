import 'package:agriconnect/utils/token_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'access_token': 'legacy-access',
      'refresh_token': 'legacy-refresh',
    });
  });

  test('saves tokens in secure storage and removes legacy plaintext', () async {
    await TokenStorage.saveTokens('access', 'refresh');

    expect(await TokenStorage.getAccessToken(), 'access');
    expect(await TokenStorage.getRefreshToken(), 'refresh');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('access_token'), isFalse);
    expect(prefs.containsKey('refresh_token'), isFalse);
  });

  test('clear removes secure and legacy credentials', () async {
    await TokenStorage.saveTokens('access', 'refresh');
    await TokenStorage.clearTokens();

    expect(await TokenStorage.getAccessToken(), isNull);
    expect(await TokenStorage.getRefreshToken(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('access_token'), isFalse);
    expect(prefs.containsKey('refresh_token'), isFalse);
  });
}
