import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/google_auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    AuthService? authService,
    DateTime Function()? resetClock,
    this.onSessionExpired,
    this.onOfflineLogout,
  }) : _authService = authService ?? AuthService(),
       _resetClock = resetClock ?? DateTime.now {
    _expirySubscription = _authService.sessionExpired.listen(_onSessionExpired);
    _adminSubscription = _authService.adminDenied.listen((_) {
      if (!canAccessAdmin) return;
      _adminAllowed = false;
      notifyListeners();
    });
  }

  final AuthService _authService;
  final GoogleAuthService _googleAuthService = GoogleAuthService();
  final VoidCallback? onSessionExpired;
  final VoidCallback? onOfflineLogout;
  late final StreamSubscription<void> _expirySubscription;
  late final StreamSubscription<void> _adminSubscription;

  bool isPasswordHidden = true;
  bool rememberMe = false;
  bool isLoading = false;
  String? errorMessage;
  bool isGoogleUser = false;
  bool needsRoleSelection = false;
  bool requiresEmailVerification = false;
  bool verificationEmailSent = false;

  String selectedRole = "Farmer";

  String _userName = "";
  String _email = "";
  String _phone = "";
  String _role = "";
  bool _adminAllowed = false;
  String _location = "";
  String _resetEmail = "";
  String _resetToken = '';
  DateTime? _resetTokenExpiresAt;
  final DateTime Function() _resetClock;
  final Map<String, DateTime> _resetRequestCooldowns = {};
  DateTime? _resetActionCooldown;
  Timer? _resetTimer;
  bool _resetNeedsNewCode = false;
  bool _resetDisposed = false;
  int _resetGeneration = 0;
  String? _profileImagePath;
  int? _userId;

  String get userName => _userName;
  String get email => _email;
  String get phone => _phone;
  String get role => _role;
  bool get canAccessAdmin =>
      _role == 'admin' && _userId != null && _adminAllowed;
  String get location => _location;
  String get resetEmail => _resetEmail;
  bool get canResetPassword => _resetToken.isNotEmpty &&
      _resetTokenExpiresAt != null && _resetClock().isBefore(_resetTokenExpiresAt!);
  bool get resetNeedsNewCode => _resetNeedsNewCode ||
      (_resetToken.isNotEmpty && !canResetPassword);
  int get resetActionWaitSeconds => _resetWait(_resetActionCooldown);

  int resetRequestWaitSeconds(String email) =>
      _resetWait(_resetRequestCooldowns[email.trim().toLowerCase()]);

  int _resetWait(DateTime? until) {
    if (until == null) return 0;
    final remaining = until.difference(_resetClock()).inMicroseconds;
    return remaining <= 0 ? 0 : (remaining + 999999) ~/ 1000000;
  }

  void _watchResetDeadline() {
    _resetTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (_resetToken.isNotEmpty && !canResetPassword) {
        _resetToken = '';
        _resetTokenExpiresAt = null;
        _resetNeedsNewCode = true;
      }
      if (!canResetPassword && resetActionWaitSeconds == 0 &&
          !_resetRequestCooldowns.values.any((until) => _resetWait(until) > 0)) {
        _resetTimer?.cancel();
        _resetTimer = null;
      }
      notifyListeners();
    });
  }

  void _recordResetWait(AuthResponse response) {
    final seconds = response.retryAfterSeconds;
    if (seconds != null && seconds > 0) {
      _resetActionCooldown = _resetClock().add(Duration(seconds: seconds));
      _watchResetDeadline();
    }
  }

  bool _resetActionBlocked() {
    if (isLoading) return true;
    final seconds = resetActionWaitSeconds;
    if (seconds == 0) return false;
    errorMessage = 'Please wait $seconds seconds before trying again.';
    notifyListeners();
    return true;
  }

  void clearPasswordReset({bool notify = true}) {
    _resetGeneration++;
    _resetEmail = '';
    _resetToken = '';
    _resetTokenExpiresAt = null;
    _resetNeedsNewCode = false;
    _resetActionCooldown = null;
    _resetRequestCooldowns.clear();
    _resetTimer?.cancel();
    _resetTimer = null;
    if (notify && !_resetDisposed) notifyListeners();
  }
  String? get profileImagePath => _profileImagePath;
  int? get userId => _userId;

  Future<String?> restoreSession() async {
    final user = await _authService.restoreSession();
    if (user == null) return null;
    final role = user['role'];
    final route = switch (role) {
      'farmer' => '/farmerDashboard',
      'buyer' => '/buyerDashboard',
      'admin' => '/adminDashboard',
      _ => null,
    };
    final id = user['id'];
    if (route == null || id is! int) {
      if (user.isNotEmpty) {
        throw const FormatException('Invalid session response.');
      }
      return '/login';
    }

    _role = role as String;
    _adminAllowed = user['can_access_admin'] == true;
    _userId = id;
    _userName = user['username']?.toString() ?? '';
    _email = user['email']?.toString() ?? '';
    _phone = user['phone']?.toString() ?? '';
    _location = user['address']?.toString() ?? '';
    _profileImagePath = user['profile_image']?.toString();
    isGoogleUser = user['google_login'] == true;
    notifyListeners();
    return route;
  }

  void _onSessionExpired(void _) {
    final wasAuthenticated = _role.isNotEmpty;
    _clearAuthenticatedUserData();
    unawaited(_signOutGoogle());
    notifyListeners();
    if (wasAuthenticated) onSessionExpired?.call();
  }

  Future<void> _signOutGoogle() async {
    try {
      await _googleAuthService.signOut();
    } on Exception {
      // Application credentials are independent of the Google SDK session.
    }
  }

  @override
  void dispose() {
    _resetDisposed = true;
    clearPasswordReset(notify: false);
    _adminSubscription.cancel();
    _expirySubscription.cancel();
    super.dispose();
  }

  void togglePasswordVisibility() {
    isPasswordHidden = !isPasswordHidden;
    notifyListeners();
  }

  void toggleRememberMe(bool value) {
    rememberMe = value;
    notifyListeners();
  }

  void selectRole(String role) {
    final normalizedRole = role.trim().toLowerCase();

    if (normalizedRole == "farmer") {
      selectedRole = "Farmer";
    } else if (normalizedRole == "buyer") {
      selectedRole = "Buyer";
    } else {
      errorMessage = "Only Farmer or Buyer role can be selected.";
      notifyListeners();
      return;
    }

    errorMessage = null;
    notifyListeners();
  }

  String _backendRole(String role) {
    final normalizedRole = role.trim().toLowerCase();

    if (normalizedRole != "farmer" && normalizedRole != "buyer") {
      return "farmer";
    }

    return normalizedRole;
  }

  Future<bool> login({required String email, required String password}) async {
    if (isLoading) return false;
    requiresEmailVerification = false;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await _authService.login(
        email: email.trim().toLowerCase(),
        password: password,
      );
      requiresEmailVerification = response.requiresEmailVerification;

      if (response.success) {
        _userName = (response.username ?? "").trim();
        _email = (response.email ?? email).trim();
        _role = (response.role ?? "").trim().toLowerCase();
        _userId = response.userId;
        _adminAllowed = response.canAccessAdmin;
        isGoogleUser = false;
        needsRoleSelection = false;

        /*
         * Phone aur location login response mein available hon
         * to AuthService response model mein unhein map karke yahan set karein.
         *
         * Filhal fake/default values set nahi ki ja rahi hain.
         */
        _phone = "";
        _location = "";

        errorMessage = null;
        return true;
      }

      errorMessage = response.message;
      return false;
    } catch (error) {
      errorMessage = "Login failed. Please check your internet connection.";
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> loginWithGoogle({String? role}) async {
    if (isLoading) return false;
    isLoading = true;
    errorMessage = null;
    needsRoleSelection = false;
    notifyListeners();

    try {
      final idToken = await _googleAuthService.getIdToken();
      if (idToken == null) return false;

      final response = await _authService.googleLogin(
        idToken: idToken,
        role: role,
      );

      if (response.needsRole) {
        needsRoleSelection = true;
        return false;
      }

      if (response.success) {
        _userName = (response.username ?? '').trim();
        _email = (response.email ?? '').trim();
        _phone = (response.phone ?? '').trim();
        _location = (response.address ?? '').trim();
        _role = (response.role ?? '').trim().toLowerCase();
        _userId = response.userId;
        _adminAllowed = response.canAccessAdmin;
        isGoogleUser = true;
        errorMessage = null;
        return true;
      }

      errorMessage = response.message;
      return false;
    } catch (_) {
      errorMessage = 'Google login failed. Please try again.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signup({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String address,
  }) async {
    if (isLoading) return false;
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = phone.trim();
    final cleanAddress = address.trim();

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await _authService.register(
        username: cleanName,
        email: cleanEmail,
        password: password,
        password2: password,
        role: _backendRole(selectedRole),
        phone: cleanPhone,
        address: cleanAddress,
      );

      if (response.success) {
        _clearAuthenticatedUserData();
        verificationEmailSent = response.verificationEmailSent;

        errorMessage = null;
        return true;
      }

      errorMessage = response.message;
      return false;
    } catch (error) {
      errorMessage =
          "Account creation failed. Please check your internet connection.";
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<String> resendEmailOtp(String email) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final response = await _authService.resendEmailOtp(email);
      if (!response.success) errorMessage = response.message;
      return response.message;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanOtp = otp.trim();

    if (cleanEmail.isEmpty) {
      errorMessage = "Email not found. Please register again.";
      notifyListeners();
      return false;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(cleanOtp)) {
      errorMessage = "Please enter a valid 6 digit OTP.";
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await _authService.verifyEmailOtp(
        email: cleanEmail,
        otp: cleanOtp,
      );

      if (response.success) {
        requiresEmailVerification = false;
        errorMessage = null;
        return true;
      }

      errorMessage = response.message;
      return false;
    } catch (error) {
      errorMessage =
          "OTP verification failed. Please check your internet connection.";
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> forgotPassword({required String email}) async {
    if (isLoading) return false;
    final cleanEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(cleanEmail)) {
      errorMessage = 'Please enter a valid email address.';
      notifyListeners();
      return false;
    }
    final wait = resetRequestWaitSeconds(cleanEmail);
    if (wait > 0) {
      errorMessage = 'Please wait $wait seconds before requesting another code.';
      notifyListeners();
      return false;
    }
    // A request may invalidate a previous grant even if its reply is lost.
    _resetToken = '';
    _resetTokenExpiresAt = null;
    _resetNeedsNewCode = false;
    _resetEmail = cleanEmail;
    final generation = ++_resetGeneration;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final response = await _authService.forgotPassword(email: cleanEmail);
      if (_resetDisposed || generation != _resetGeneration) return false;
      final wait = response.success ? 60 : response.retryAfterSeconds;
      if (wait != null && wait > 0) {
        _resetRequestCooldowns[cleanEmail] =
            _resetClock().add(Duration(seconds: wait));
        _watchResetDeadline();
      }
      errorMessage = response.success ? null : response.message;
      return response.success;
    } catch (_) {
      if (!_resetDisposed && generation == _resetGeneration) {
        errorMessage = 'Unable to request a reset code. Please try again later.';
      }
      return false;
    } finally {
      if (!_resetDisposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> verifyOtp({required String otp}) async {
    if (_resetActionBlocked()) return false;
    final cleanOtp = otp.trim();
    if (_resetEmail.isEmpty) {
      errorMessage = 'Email not found. Please request OTP again.';
      notifyListeners();
      return false;
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(cleanOtp)) {
      errorMessage = 'Please enter a valid 6 digit OTP.';
      notifyListeners();
      return false;
    }
    _resetToken = '';
    _resetTokenExpiresAt = null;
    final generation = _resetGeneration;
    final started = _resetClock();
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final response = await _authService.verifyResetOtp(
        email: _resetEmail,
        otp: cleanOtp,
      );
      if (_resetDisposed || generation != _resetGeneration) return false;
      final token = response.resetToken;
      if (response.success && token != null && token.trim().isNotEmpty) {
        _resetToken = token;
        // Start conservatively at request time, rather than extending server TTL.
        _resetTokenExpiresAt = started.add(const Duration(minutes: 10));
        _resetNeedsNewCode = false;
        _watchResetDeadline();
        errorMessage = null;
        return true;
      }
      _resetNeedsNewCode = response.requiresNewResetCode || response.success;
      _recordResetWait(response);
      errorMessage = response.success
          ? 'Verification could not be confirmed. Please request a new code.'
          : response.message;
      return false;
    } catch (_) {
      if (!_resetDisposed && generation == _resetGeneration) {
        _resetNeedsNewCode = true;
        errorMessage = 'Verification could not be confirmed. Please request a new code.';
      }
      return false;
    } finally {
      if (!_resetDisposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> resetPassword({
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (_resetActionBlocked()) return false;
    if (_resetEmail.isEmpty || !canResetPassword) {
      _resetToken = '';
      _resetTokenExpiresAt = null;
      _resetNeedsNewCode = true;
      errorMessage = 'Your reset session has expired. Please request a new code.';
      notifyListeners();
      return false;
    }
    if (newPassword.isEmpty || confirmPassword.isEmpty) {
      errorMessage = 'Please fill all fields.';
      notifyListeners();
      return false;
    }
    if (newPassword.length < 8 || newPassword.length > 128) {
      errorMessage = 'Password must be between 8 and 128 characters.';
      notifyListeners();
      return false;
    }
    if (newPassword != confirmPassword) {
      errorMessage = 'Passwords do not match.';
      notifyListeners();
      return false;
    }
    final generation = _resetGeneration;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final response = await _authService.resetPassword(
        email: _resetEmail,
        resetToken: _resetToken,
        newPassword: newPassword,
      );
      if (_resetDisposed || generation != _resetGeneration) return false;
      if (response.success) {
        clearPasswordReset(notify: false);
        errorMessage = null;
        return true;
      }
      if (response.requiresNewResetCode) {
        _resetToken = '';
        _resetTokenExpiresAt = null;
        _resetNeedsNewCode = true;
      }
      _recordResetWait(response);
      errorMessage = response.message;
      return false;
    } catch (_) {
      if (!_resetDisposed && generation == _resetGeneration) {
        errorMessage = 'Could not confirm the password reset. Please try signing in or request a new code.';
      }
      return false;
    } finally {
      if (!_resetDisposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> logout() async {
    isLoading = true;
    notifyListeners();

    try {
      final revoked = await _authService.logout();
      await _signOutGoogle();
      if (!revoked) onOfflineLogout?.call();
    } finally {
      _clearAuthenticatedUserData();

      clearPasswordReset(notify: false);
      rememberMe = false;
      selectedRole = "Farmer";
      errorMessage = null;
      isLoading = false;

      notifyListeners();
    }
  }

  void _clearAuthenticatedUserData() {
    _adminAllowed = false;
    requiresEmailVerification = false;
    verificationEmailSent = false;
    _userName = "";
    _email = "";
    _phone = "";
    _role = "";
    _location = "";
    _profileImagePath = null;
    _userId = null;
    isGoogleUser = false;
    needsRoleSelection = false;
  }

  bool isChangingPassword = false;
  String? passwordChangeError;

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (isChangingPassword) return false;
    isChangingPassword = true;
    passwordChangeError = null;
    notifyListeners();
    try {
      final response = await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (!response.success) {
        passwordChangeError = response.message;
        return false;
      }
      _clearAuthenticatedUserData();
      await _signOutGoogle();
      return true;
    } finally {
      isChangingPassword = false;
      notifyListeners();
    }
  }

  void updateProfile({
    required String name,
    required String email,
    required String phone,
    required String location,
  }) {
    _userName = name.trim();
    _email = email.trim();
    _phone = phone.trim();
    _location = location.trim();

    notifyListeners();
  }

  void updateProfileImage(String imagePath) {
    _profileImagePath = imagePath;
    notifyListeners();
  }

  void setUserData({
    required String name,
    required String email,
    required String phone,
    required String location,
    String? profileImage,
  }) {
    _userName = name.trim();
    _email = email.trim();
    _phone = phone.trim();
    _location = location.trim();
    _profileImagePath = profileImage;

    notifyListeners();
  }
}
