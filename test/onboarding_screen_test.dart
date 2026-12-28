import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/auth/login_screen.dart';
import 'package:agriconnect/screens/onboarding/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('OnboardingScreen advances through all 3 video screens to LoginScreen', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final languageProvider = LanguageProvider();
    final authProvider = AuthProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<LanguageProvider>.value(value: languageProvider),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ],
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );

    // Screen 1
    expect(find.text('Smart Farming Starts Here'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Screen 2
    expect(find.text('Buy & Sell Smarter'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Screen 3 (frame-based animation + localized Direct Marketplace)
    expect(find.text('Direct Marketplace'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Advance animation frames to verify no exceptions during frame updates
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    // Tap Get Started -> navigates to LoginScreen
    await tester.tap(find.text('Get Started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
