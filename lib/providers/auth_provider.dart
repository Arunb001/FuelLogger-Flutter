import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../services/supabase_service.dart';
import '../services/cache_service.dart';
import '../widgets/update_dialog.dart';

class AuthProvider extends ChangeNotifier {
  User? _user = SupabaseService.currentUser;
  bool _isGuest = false;
  bool _isLoading = false;
  String _errorMessage = '';
  String? _deepLinkError;
  String? _customName;
  String? _customAvatarUrl;

  User? get user => _user;
  bool get isAuthenticated => (_user != null && SupabaseService.hasValidSession) || _isGuest;
  bool get isGuest => _isGuest;
  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;
  String get userEmail => _isGuest ? 'guest@fuellogger.app' : (_user?.email ?? 'guest@fuellogger.app');

  String get googleDisplayName {
    if (_isGuest || _user == null) return '';
    final meta = _user!.userMetadata;
    final raw = (meta?['full_name'] ?? meta?['name'] ?? '').toString().trim();
    return raw;
  }

  String get googleAvatarUrl {
    if (_isGuest || _user == null) return '';
    final meta = _user!.userMetadata;
    final raw = (meta?['avatar_url'] ?? meta?['picture'] ?? '').toString().trim();
    return raw;
  }

  String get displayName {
    if (_customName != null && _customName!.trim().isNotEmpty) {
      return _customName!.trim();
    }
    if (googleDisplayName.isNotEmpty) return googleDisplayName;
    if (!_isGuest && (_user?.email?.isNotEmpty ?? false)) {
      final prefix = _user!.email!.split('@').first.trim();
      if (prefix.isNotEmpty) return prefix;
    }
    return 'Guest Rider';
  }

  String? get avatarUrl {
    if (_customAvatarUrl != null && _customAvatarUrl!.trim().isNotEmpty) {
      return _customAvatarUrl!.trim();
    }
    if (!_isGuest && googleAvatarUrl.isNotEmpty) {
      return googleAvatarUrl;
    }
    return null;
  }

  bool get hasCustomProfile =>
      (_customName != null && _customName!.trim().isNotEmpty) ||
      (_customAvatarUrl != null && _customAvatarUrl!.trim().isNotEmpty);

  String? takeDeepLinkError() {
    final msg = _deepLinkError;
    _deepLinkError = null;
    return msg;
  }

  AuthProvider() {
    _loadCachedProfile();
    if (_user != null && SupabaseService.hasValidSession) {
      refreshProfile();
    }
    try {
      Supabase.instance.client.auth.onAuthStateChange.listen(
        (data) {
          if (data.session != null) {
            _user = data.session?.user;
            _isGuest = false;
            _errorMessage = '';
            _deepLinkError = null;
            _loadCachedProfile();
            notifyListeners();
            refreshProfile();
          }
        },
        onError: (Object error) {
          final cleaned = _cleanError(error.toString());
          _errorMessage = cleaned;
          _deepLinkError = cleaned;
          notifyListeners();
        },
      );
    } catch (_) {}
  }

  void _loadCachedProfile() {
    final uid = _isGuest ? 'guest' : (_user?.id ?? '');
    final cached = CacheService.getCachedUserProfile(uid);
    _customName = cached['customName'];
    _customAvatarUrl = cached['customAvatarUrl'];
  }

  Future<void> refreshProfile() async {
    final profile = await SupabaseService.getUserProfile();
    _customName = profile['customName'];
    _customAvatarUrl = profile['customAvatarUrl'];
    notifyListeners();
  }

  Future<bool> updateProfile({
    String? customName,
    Uint8List? newAvatarRawBytes,
    bool keepExistingAvatar = true,
  }) async {
    _setLoading(true);
    try {
      String? resolvedUrl = keepExistingAvatar ? _customAvatarUrl : null;
      if (newAvatarRawBytes != null) {
        final compressed =
            SupabaseService.compressAndCropAvatar(newAvatarRawBytes);
        if (compressed == null) {
          _errorMessage = 'Could not decode selected image.';
          notifyListeners();
          return false;
        }
        if (!_isGuest && SupabaseService.isAuthenticated) {
          final uploaded = await SupabaseService.uploadAvatarJpeg(compressed);
          if (uploaded == null) {
            _errorMessage = 'Failed to upload profile photo. Check connection.';
            notifyListeners();
            return false;
          }
          resolvedUrl = uploaded;
        }
      }

      final cleanName =
          (customName != null && customName.trim().isNotEmpty)
              ? customName.trim()
              : null;
      final ok = await SupabaseService.saveUserProfile(
        customName: cleanName,
        customAvatarUrl: resolvedUrl,
      );
      _customName = cleanName;
      _customAvatarUrl = resolvedUrl;
      notifyListeners();
      return ok;
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> resetProfile() async {
    _setLoading(true);
    try {
      final ok = await SupabaseService.resetUserProfile();
      _customName = null;
      _customAvatarUrl = null;
      notifyListeners();
      return ok;
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  void continueAsGuest() {
    if (!AppConfig.isDev) return;
    _isGuest = true;
    _user = null;
    _errorMessage = '';
    _loadCachedProfile();
    notifyListeners();
  }

  Future<bool> signInWithPassword(String email, String password) async {
    _setLoading(true);
    try {
      final res = await SupabaseService.signInWithPassword(email: email, password: password);
      if (res.session != null && res.user != null) {
        _user = res.user;
        _isGuest = false;
        _errorMessage = '';
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Email verification required. Please check your inbox or sign in with Google.';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signUpWithPassword(String email, String password) async {
    _setLoading(true);
    try {
      final res = await SupabaseService.signUpWithPassword(email: email, password: password);
      if (res.session != null && res.user != null) {
        _user = res.user;
        _isGuest = false;
        _errorMessage = '';
        notifyListeners();
        return true;
      } else {
        _errorMessage =
            'If this email is eligible, please check your inbox for next steps or sign in.';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signInWithGoogle() async {
    _setLoading(true);
    try {
      final res = await SupabaseService.signInWithGoogleNative();
      if (res != null && res.user != null && res.session != null) {
        _user = res.user;
        _isGuest = false;
        _errorMessage = '';
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> resetPassword(String email) async {
    _setLoading(true);
    try {
      await SupabaseService.resetPassword(email);
      _errorMessage = '';
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> resetPasswordWithPastedLink({
    required String rawUrl,
    required String newPassword,
  }) async {
    _setLoading(true);
    try {
      String clean = rawUrl.trim();
      final lower = clean.toLowerCase();
      if (!lower.startsWith('https://') &&
          !lower.startsWith('fuellogger://auth') &&
          !lower.startsWith('com.fuellogger.app://auth') &&
          !lower.startsWith('com.fuellogger.app.dev://auth')) {
        _errorMessage =
            'Please paste a valid HTTPS or Tadren auth recovery link.';
        notifyListeners();
        return false;
      }
      final uri = Uri.parse(clean);

      // 1. Try Supabase built-in getSessionFromUrl
      try {
        final res = await Supabase.instance.client.auth.getSessionFromUrl(uri);
        await Supabase.instance.client.auth.updateUser(UserAttributes(password: newPassword.trim()));
        _user = res.session.user;
        _isGuest = false;
        _errorMessage = '';
        notifyListeners();
        return true;
      } catch (_) {}

      // 2. Try URL Fragment parsing (#access_token=...&refresh_token=...)
      String fragment = uri.fragment;
      if (fragment.isEmpty && clean.contains('#')) {
        fragment = clean.substring(clean.indexOf('#') + 1);
      }
      if (fragment.isNotEmpty) {
        final q = Uri.splitQueryString(fragment);
        final refreshToken = q['refresh_token'];
        if (refreshToken != null && refreshToken.isNotEmpty) {
          try {
            await Supabase.instance.client.auth.setSession(refreshToken);
            await Supabase.instance.client.auth.updateUser(UserAttributes(password: newPassword.trim()));
            _user = SupabaseService.currentUser;
            _isGuest = false;
            _errorMessage = '';
            notifyListeners();
            return true;
          } catch (_) {}
        }
      }

      // 3. Try query token parameter
      final q = uri.queryParameters;
      final token = q['token'];
      if (token != null && token.isNotEmpty) {
        final res = await Supabase.instance.client.auth.verifyOTP(
          tokenHash: token,
          type: OtpType.recovery,
        );
        if (res.session != null) {
          await Supabase.instance.client.auth.updateUser(UserAttributes(password: newPassword.trim()));
          _user = res.session?.user ?? SupabaseService.currentUser;
          _isGuest = false;
          _errorMessage = '';
          notifyListeners();
          return true;
        }
      }

      _errorMessage = 'Could not extract session from pasted link. Make sure to copy the full URL.';
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> verifyOtpAndSetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    _setLoading(true);
    try {
      final res = await Supabase.instance.client.auth.verifyOTP(
        email: email.trim(),
        token: token.trim(),
        type: OtpType.recovery,
      );
      if (res.session != null) {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(password: newPassword.trim()),
        );
        _user = res.user ?? SupabaseService.currentUser;
        _isGuest = false;
        _errorMessage = '';
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Invalid or expired 6-digit recovery code.';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updatePassword(String newPassword) async {
    _setLoading(true);
    try {
      await SupabaseService.updatePassword(newPassword);
      _errorMessage = '';
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> signOut() async {
    UpdateDialog.resetSessionFlag();
    final uid = _user?.id ?? SupabaseService.userId;
    final vehicleIds =
        CacheService.getCachedVehicles().map((v) => v.id).toList();
    await CacheService.clearUserCache(userId: uid, vehicleIds: vehicleIds);
    await SupabaseService.signOut();
    _user = null;
    _isGuest = false;
    _customName = null;
    _customAvatarUrl = null;
    notifyListeners();
  }

  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  String _cleanError(String raw) {
    if (raw.contains('invalid_credentials') || raw.contains('Invalid login credentials')) {
      return 'Incorrect email or password.';
    }
    if (raw.contains('email_not_confirmed') || raw.contains('Email not confirmed')) {
      return 'Please confirm your email address first. Check your inbox for the verification link.';
    }
    if (raw.contains('otp_expired') || raw.contains('Email link is invalid or has expired')) {
      return 'This link has already been used or expired. If you opened a reset link in Chrome, copy the Chrome URL and paste it here, or sign in with your password / request a fresh link.';
    }
    if (raw.contains('ApiException: 10') || raw.contains('sign_in_failed') || raw.contains('api.ApiException')) {
      return AppConfig.isDev
          ? 'Google Sign-In configuration error (unregistered SHA-1). Please sign in with password or use Guest Mode.'
          : 'Google Sign-In failed. Please try again or sign in with Email & Password.';
    }
    if (raw.contains('over_email_send_rate_limit') || raw.contains('rate limit')) {
      return 'Rate limit reached. Please sign in with Google or try again later.';
    }
    if (raw.contains('User already registered') || raw.contains('already exists')) {
      return 'Unable to complete registration. Please try signing in or resetting your password.';
    }
    if (raw.contains('network_error') || raw.contains('SocketException')) {
      return AppConfig.isDev
          ? 'Network connection issue. You can continue in Guest (Offline) Mode.'
          : 'Network connection issue. Please check your internet connection and try again.';
    }
    return raw
        .replaceAll('AuthException', '')
        .replaceAll('AuthApiException', '')
        .replaceAll('Exception:', '')
        .replaceAll('PostgrestException', '')
        .replaceAll('message:', '')
        .trim();
  }
}
