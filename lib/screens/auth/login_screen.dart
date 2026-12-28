import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:animations/animations.dart';

import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import '../../widgets/auth/auth_background.dart';
import '../../widgets/auth/auth_input_field.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';
import 'verify_email_otp_screen.dart';

import '../farmer/farmer_dashboard_screen.dart';
import '../buyer/buyer_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  static const Color darkGreen = Color(0xFF0E5A3C);

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Route _animatedRoute(Widget page) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 500),
      reverseTransitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (_, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SharedAxisTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          transitionType: SharedAxisTransitionType.horizontal,
          child: child,
        );
      },
    );
  }

  void _openForgotPassword() {
    Navigator.push(context, _animatedRoute(const ForgotPasswordScreen()));
  }

  void _openSignup() {
    Navigator.push(context, _animatedRoute(const SignupScreen()));
  }

  void _navigateByRole(String role) {
    Widget? screen;

    switch (role.toLowerCase()) {
      case "farmer":
        screen = const FarmerDashboardScreen();
        break;
      case "buyer":
        screen = const BuyerDashboardScreen();
        break;
      case "admin":
        Navigator.pushReplacementNamed(context, '/adminDashboard');
        return;
    }

    if (screen == null) return;

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, __, ___) => screen!,
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          return FadeThroughTransition(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            child: child,
          );
        },
      ),
    );
  }

  Future<void> _login(AuthProvider authProvider, LanguageProvider lang) async {
    if (authProvider.isLoading) return;
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(lang.t("enterEmailPassword")),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final success = await authProvider.login(email: email, password: password);

    if (!mounted) return;

    if (!success) {
      if (authProvider.requiresEmailVerification) {
        Navigator.push(context, _animatedRoute(VerifyEmailOtpScreen(email: email)));
        return;
      }
      final message =
          authProvider.errorMessage ??
          context.read<LanguageProvider>().t("loginFailed");

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );

      return;
    }

    _navigateByRole(authProvider.role);
  }

  Future<void> _loginWithGoogle(AuthProvider authProvider) async {
    if (authProvider.isLoading) return;
    var success = await authProvider.loginWithGoogle();

    if (!mounted) return;

    if (authProvider.needsRoleSelection) {
      final role = await _showGoogleRoleDialog();
      if (!mounted || role == null) return;
      success = await authProvider.loginWithGoogle(role: role);
      if (!mounted) return;
    }

    if (success) {
      _navigateByRole(authProvider.role);
      return;
    }

    final message = authProvider.errorMessage;
    if (message != null && message.isNotEmpty) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  Future<String?> _showGoogleRoleDialog() {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose your role'),
        content: const Text('Please select how you want to use AgriConnect.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'buyer'),
            child: const Text('Buyer'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, 'farmer'),
            child: const Text('Farmer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final lang = context.watch<LanguageProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.transparent,
      body: AuthBackground(
        child: SizedBox.expand(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: RepaintBoundary(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.74),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _logo(lang),
                        const SizedBox(height: 30),

                        Center(
                          child: Text(
                            lang.t("welcomeBack"),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1D1D1D),
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        Center(
                          child: Text(
                            lang.t("loginSubtitle"),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Color(0xFF4A4A4A),
                            ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        _label(lang.t("email")),
                        const SizedBox(height: 8),
                        AuthInputField(
                          controller: emailController,
                          hintText: lang.t("emailHint"),
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                        ),

                        const SizedBox(height: 18),

                        _label(lang.t("password")),
                        const SizedBox(height: 8),
                        AuthInputField(
                          controller: passwordController,
                          hintText: lang.t("passwordHint"),
                          icon: Icons.lock_outline,
                          obscureText: authProvider.isPasswordHidden,
                          suffixIcon: IconButton(
                            onPressed: authProvider.togglePasswordVisibility,
                            icon: Icon(
                              authProvider.isPasswordHidden
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        Row(
                          children: [
                            const Spacer(),
                            TextButton(
                              onPressed: authProvider.isLoading
                                  ? null
                                  : _openForgotPassword,
                              child: Text(
                                lang.t("forgotPassword"),
                                style: const TextStyle(
                                  color: darkGreen,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),

                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: authProvider.isLoading
                                ? null
                                : () => _login(authProvider, lang),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: darkGreen,
                              foregroundColor: Colors.white,
                              elevation: 4,
                              shadowColor: darkGreen.withValues(alpha: 0.20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: authProvider.isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.4,
                                    ),
                                  )
                                : Text(
                                    lang.t("login"),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: authProvider.isLoading
                                ? null
                                : () => _loginWithGoogle(authProvider),
                            icon: const Text(
                              'G',
                              style: TextStyle(
                                color: Color(0xFF4285F4),
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                              ),
                            ),
                            label: const Text('Continue with Google'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF26332D),
                              side: const BorderSide(color: Color(0xFFB8C4BD)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        Center(
                          child: GestureDetector(
                            onTap: authProvider.isLoading ? null : _openSignup,
                            child: Text.rich(
                              TextSpan(
                                text: lang.t("dontHaveAccount"),
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 14,
                                ),
                                children: [
                                  TextSpan(
                                    text: lang.t("signup"),
                                    style: const TextStyle(
                                      color: darkGreen,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logo(LanguageProvider lang) {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: darkGreen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.eco, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              lang.t("appName"),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: darkGreen,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w900,
        color: Color(0xFF26332D),
      ),
    );
  }
}
