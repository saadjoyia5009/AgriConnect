import 'api_service.dart';

class AuthResponse {
  final bool success;
  final String message;
  final String? username;
  final String? email;
  final String? role;
  final int? userId;
  final String? phone;
  final String? address;
  final bool needsRole;
  final bool canAccessAdmin;
  final bool requiresEmailVerification;
  final bool verificationEmailSent;
  final String? resetToken;
  final int? retryAfterSeconds;
  final bool requiresNewResetCode;

  AuthResponse({
    required this.success,
    required this.message,
    this.username,
    this.email,
    this.role,
    this.userId,
    this.phone,
    this.address,
    this.needsRole = false,
    this.canAccessAdmin = false,
    this.requiresEmailVerification = false,
    this.verificationEmailSent = false,
    this.resetToken,
    this.retryAfterSeconds,
    this.requiresNewResetCode = false,
  });
}

class AuthService {
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    try {
      final cleanEmail = email.trim().toLowerCase();

      final response = await ApiService.post("/login/", {
        "email": cleanEmail,
        "password": password,
      });

      final dynamic tokensData = response["tokens"];

      if (tokensData is Map &&
          tokensData["access"] != null &&
          tokensData["refresh"] != null) {
        await ApiService.client.saveSession(
          tokensData["access"].toString(),
          tokensData["refresh"].toString(),
        );
      } else {
        throw Exception("Login tokens were not received from server.");
      }

      final dynamic rawUserData = response["user"];
      final Map<String, dynamic> userData = rawUserData is Map
          ? Map<String, dynamic>.from(rawUserData)
          : <String, dynamic>{};

      final int? parsedUserId = int.tryParse(userData["id"]?.toString() ?? "");

      return AuthResponse(
        success: true,
        message: response["message"]?.toString() ?? "Login successful",
        username: userData["username"]?.toString(),
        email: userData["email"]?.toString() ?? cleanEmail,
        role: userData["role"]?.toString(),
        canAccessAdmin: userData['can_access_admin'] == true,
        userId: parsedUserId,
      );
    } on ApiException catch (error) {
      return AuthResponse(
        success: false,
        message: error.message,
        requiresEmailVerification: error.requiresEmailVerification,
      );
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Unable to log in. Check your connection and try again.',
      );
    }
  }

  Future<AuthResponse> googleLogin({
    required String idToken,
    String? role,
  }) async {
    try {
      final body = <String, dynamic>{"id_token": idToken};
      if (role != null && role.trim().isNotEmpty) {
        body["role"] = role.trim().toLowerCase();
      }

      final response = await ApiService.post("/google-login/", body);

      if (response["needs_role"] == true) {
        return AuthResponse(success: false, needsRole: true, message: "");
      }

      final dynamic tokensData = response["tokens"];
      if (tokensData is Map &&
          tokensData["access"] != null &&
          tokensData["refresh"] != null) {
        await ApiService.client.saveSession(
          tokensData["access"].toString(),
          tokensData["refresh"].toString(),
        );
      } else {
        throw Exception("Login tokens were not received from server.");
      }

      final dynamic rawUserData = response["user"];
      final Map<String, dynamic> userData = rawUserData is Map
          ? Map<String, dynamic>.from(rawUserData)
          : <String, dynamic>{};

      return AuthResponse(
        success: true,
        message: response["message"]?.toString() ?? "Login successful",
        username: userData["username"]?.toString(),
        email: userData["email"]?.toString(),
        role: userData["role"]?.toString(),
        canAccessAdmin: userData['can_access_admin'] == true,
        userId: int.tryParse(userData["id"]?.toString() ?? ""),
        phone: userData["phone"]?.toString(),
        address: userData["address"]?.toString(),
      );
    } on ApiException catch (error) {
      return AuthResponse(success: false, message: error.message);
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Google login failed. Check your connection and try again.',
      );
    }
  }

  Future<AuthResponse> register({
    required String username,
    required String email,
    required String password,
    required String password2,
    required String role,
    required String phone,
    required String address,
  }) async {
    try {
      final cleanUsername = username.trim();
      final cleanEmail = email.trim().toLowerCase();
      final cleanRole = role.trim().toLowerCase();
      final cleanPhone = phone.trim();
      final cleanAddress = address.trim();

      /*
       * Signup se pehle purane tokens clear karna useful hai,
       * taa ke previous user ki session accidentally active na rahe.
       */
      await ApiService.client.clearSession();

      final response = await ApiService.post("/register/", {
        "username": cleanUsername,
        "email": cleanEmail,
        "password": password,
        "password2": password2,
        "role": cleanRole,
        "phone": cleanPhone,
        "address": cleanAddress,
      });

      if (response is! Map || response['requires_email_verification'] != true) {
        return AuthResponse(
          success: false,
          message: 'Email verification is unavailable. Please try again later.',
        );
      }
      final dynamic rawData = response["data"];
      final Map<String, dynamic> data = rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{};

      return AuthResponse(
        success: true,
        message: 'Please verify your email before signing in.',
        requiresEmailVerification: true,
        verificationEmailSent: response['verification_email_sent'] == true,
        username: data["username"]?.toString() ?? cleanUsername,
        email: data["email"]?.toString() ?? cleanEmail,
        role: data["role"]?.toString() ?? cleanRole,
        userId: int.tryParse(data["id"]?.toString() ?? ""),
      );
    } on ApiException catch (error) {
      return AuthResponse(success: false, message: error.message);
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Could not confirm account creation. Check your connection and try again. '
            'If your email is now unavailable, try logging in to continue verification.',
      );
    }
  }

  Future<AuthResponse> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final cleanOtp = otp.trim();

      await ApiService.post("/verify-email-otp/", {
        "email": cleanEmail,
        "otp": cleanOtp,
      });

      return AuthResponse(
        success: true,
        message: 'Email verified successfully.',
        email: cleanEmail,
      );
    } on ApiException catch (error) {
      return AuthResponse(
        success: false,
        message: error.statusCode == 429
            ? 'Too many attempts. Please try again later.'
            : 'Invalid or expired verification code.',
      );
    } catch (_) {
      return AuthResponse(success: false, message: 'Unable to verify your email. Please retry.');
    }
  }

  Future<AuthResponse> resendEmailOtp(String email) async {
    try {
      await ApiService.post('/resend-email-otp/', {'email': email.trim().toLowerCase()});
      return AuthResponse(
        success: true,
        message: 'If verification is pending, check your email for a new code.',
      );
    } catch (error) {
      return AuthResponse(
        success: false,
        message: error is ApiException && error.statusCode == 429
            ? 'Too many requests. Please try again later.'
            : 'Unable to request another code. Please try again.',
      );
    }
  }

  AuthResponse _resetFailure(ApiException error, String fallback) {
    final retry = error.retryAfterSeconds;
    return AuthResponse(
      success: false,
      message: error.statusCode == 429
          ? retry != null
              ? 'Please wait $retry seconds before trying again.'
              : 'Too many reset attempts. Please try again later.'
          : error.statusCode == 400 ? error.message : fallback,
      retryAfterSeconds: error.statusCode == 429 ? retry : null,
      requiresNewResetCode:
          error.statusCode == 400 &&
          error.message == 'Invalid or expired reset token.',
    );
  }

  Future<AuthResponse> forgotPassword({required String email}) async {
    const failure = 'Unable to request a reset code. Please try again later.';
    try {
      final cleanEmail = email.trim().toLowerCase();
      await ApiService.post('/forgot-password/', {
        'email': cleanEmail,
      }).timeout(const Duration(seconds: 35));
      return AuthResponse(
        success: true,
        message: 'Reset request received. If a code arrives, enter it to continue.',
        email: cleanEmail,
      );
    } on ApiException catch (error) {
      return _resetFailure(error, failure);
    } catch (_) {
      return AuthResponse(success: false, message: failure);
    }
  }

  Future<AuthResponse> verifyResetOtp({
    required String email,
    required String otp,
  }) async {
    const failure = 'Unable to verify the code. Check it and try again later.';
    try {
      final cleanEmail = email.trim().toLowerCase();
      final response = await ApiService.post('/verify-reset-otp/', {
        'email': cleanEmail,
        'otp': otp.trim(),
      }).timeout(const Duration(seconds: 35));
      final token = response is Map ? response['reset_token'] : null;
      if (token is! String || token.trim().isEmpty) {
        return AuthResponse(
          success: false,
          message: 'Verification could not be confirmed. Please request a new code.',
          requiresNewResetCode: true,
        );
      }
      return AuthResponse(
        success: true,
        message: 'OTP verified successfully',
        email: cleanEmail,
        resetToken: token,
      );
    } on ApiException catch (error) {
      return _resetFailure(error, failure);
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Verification could not be confirmed. Please request a new code.',
        requiresNewResetCode: true,
      );
    }
  }

  Future<AuthResponse> resetPassword({
    required String email,
    required String resetToken,
    required String newPassword,
  }) async {
    const failure = 'Could not confirm the password reset. Check your connection. '
        'If it reached the server, try signing in with your new password.';
    try {
      await ApiService.post('/reset-password/', {
        'email': email.trim().toLowerCase(),
        'reset_token': resetToken,
        'new_password': newPassword,
      }).timeout(const Duration(seconds: 35));
      return AuthResponse(
        success: true,
        message: 'Password reset successfully',
        email: email.trim().toLowerCase(),
      );
    } on ApiException catch (error) {
      return _resetFailure(error, failure);
    } catch (_) {
      return AuthResponse(success: false, message: failure);
    }
  }

  Stream<void> get sessionExpired => ApiService.client.expired;
  Stream<void> get adminDenied => ApiService.client.adminDenied;

  Future<Map<String, dynamic>?> restoreSession() async {
    if (!await ApiService.client.hasSession()) return null;
    try {
      final response = await ApiService.get('/session/', auth: true)
          .timeout(const Duration(seconds: 35));
      // Only explicit authentication failures should return the login sentinel.
      if (response is! Map<String, dynamic> || response.isEmpty) {
        throw const FormatException('Invalid session response.');
      }
      return response;
    } on ApiException catch (error) {
      if (error.statusCode == 403) {
        await ApiService.client.expireSession();
        if (error.adminAccessDenied) rethrow;
      } else if (error.statusCode != 401) {
        rethrow;
      }
      return {};
    }
  }

  Future<bool> logout() => ApiService.client.logout();

  Future<AuthResponse> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await ApiService.post('/change-password/', {
        'current_password': currentPassword,
        'new_password': newPassword,
      }, auth: true).timeout(const Duration(seconds: 35));
      await ApiService.client.clearSession();
      return AuthResponse(
        success: true,
        message: 'Password changed successfully. Please sign in again.',
      );
    } on ApiException catch (error) {
      return AuthResponse(success: false, message: error.message);
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Could not confirm the password change. Check your connection. If the request reached the server, sign in with your new password.',
      );
    }
  }

}
