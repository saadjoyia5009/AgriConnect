import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import 'otp_verification_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController emailController = TextEditingController();

  static const Color darkGreen = Color(0xFF0E5A3C);

  late AnimationController _animationController;
  late AuthProvider _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    emailController.text = _auth.resetEmail;

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _auth.clearPasswordReset(notify: false);
    _animationController.dispose();
    emailController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp(
    AuthProvider authProvider,
    LanguageProvider lang,
  ) async {
    if (authProvider.isLoading) return;
    final email = emailController.text.trim().toLowerCase();

    if (email.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
        SnackBar(
          content: Text(lang.t("pleaseEnterEmail")),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final success = await authProvider.forgotPassword(email: email);

    if (!mounted) return;

    if (!success) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
        SnackBar(
          content: Text(
            authProvider.errorMessage ?? lang.t("resetRequestFailed"),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
      SnackBar(
        content: Text(lang.t("resetInstructionsSent")),
        backgroundColor: Colors.blueGrey,
      ),
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OtpVerificationScreen(email: email)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final lang = context.watch<LanguageProvider>();
    final wait = authProvider.resetRequestWaitSeconds(emailController.text);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              26,
              22,
              26,
              22 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: authProvider.isLoading
                      ? null
                      : () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F8F5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new,
                      size: 18,
                      color: darkGreen,
                    ),
                  ),
                ),

                const SizedBox(height: 45),

                Center(
                  child: Container(
                    height: 82,
                    width: 82,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7F0),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.lock_reset,
                      color: darkGreen,
                      size: 42,
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                Center(
                  child: Text(
                    lang.t("forgotPassword"),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF1D1D1D),
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Center(
                  child: Text(
                    lang.t("forgotPasswordSubtitle"),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF4A4A4A),
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                ),

                const SizedBox(height: 38),

                Text(
                  lang.t("emailAddress"),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF26332D),
                  ),
                ),

                const SizedBox(height: 10),

                TextField(
                  controller: emailController,
                  onChanged: (_) => setState(() {}),
                  enabled: !authProvider.isLoading,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: lang.t("signupEmailHint"),
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: darkGreen,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAF9),
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD8E6DE)),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD8E6DE)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: darkGreen,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: authProvider.isLoading || wait > 0
                        ? null
                        : () => _sendOtp(authProvider, lang),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: darkGreen,
                      foregroundColor: Colors.white,
                      elevation: 8,
                      shadowColor: darkGreen.withValues(alpha: 0.25),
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
                            wait > 0
                                ? lang.t("resetRetryIn").replaceAll("{seconds}", "$wait")
                                : lang.t("sendOtp"),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
