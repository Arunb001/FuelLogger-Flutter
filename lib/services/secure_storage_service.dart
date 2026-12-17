import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Encrypted storage wrapper backed by [FlutterSecureStorage] with a
/// synchronous in-memory mirror and graceful fallback in headless unit tests.
class SecureStorageService {
  SecureStorageService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static final Map<String, String> _memory = <String, String>{};
  static SharedPreferences? _testFallbackPrefs;
  static bool _useTestFallback = false;

  static Future<void> init({
    SharedPreferences? prefs,
    List<String> sensitivePrefixes = const [],
  }) async {
    _testFallbackPrefs = prefs;
    _memory.clear();
    _useTestFallback = false;

    try {
      final all = await _storage.readAll();
      _memory.addAll(all);
    } on MissingPluginException {
      _useTestFallback = true;
    } on PlatformException {
      _useTestFallback = true;
    } catch (_) {
      _useTestFallback = true;
    }

    if (prefs != null && sensitivePrefixes.isNotEmpty) {
      await _migratePlaintextKeys(prefs, sensitivePrefixes);
    }
  }

  static Future<void> _migratePlaintextKeys(
    SharedPreferences prefs,
    List<String> prefixes,
  ) async {
    for (final key in prefs.getKeys().toList()) {
      final matches = prefixes.any((p) => key.startsWith(p));
      if (!matches) continue;
      final val = prefs.getString(key);
      if (val != null && val.isNotEmpty && !_memory.containsKey(key)) {
        await write(key, val);
      }
      if (!_useTestFallback) {
        await prefs.remove(key);
      }
    }
  }

  static String? readSync(String key) {
    if (_memory.containsKey(key)) return _memory[key];
    if (_useTestFallback) return _testFallbackPrefs?.getString(key);
    return null;
  }

  static Future<String?> read(String key) async {
    if (_memory.containsKey(key)) return _memory[key];
    if (_useTestFallback) {
      return _testFallbackPrefs?.getString(key);
    }
    try {
      final val = await _storage.read(key: key);
      if (val != null) _memory[key] = val;
      return val;
    } catch (_) {
      return _testFallbackPrefs?.getString(key);
    }
  }

  static Future<void> write(String key, String value) async {
    _memory[key] = value;
    if (_useTestFallback) {
      await _testFallbackPrefs?.setString(key, value);
      return;
    }
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      await _testFallbackPrefs?.setString(key, value);
    }
  }

  static Future<void> delete(String key) async {
    _memory.remove(key);
    if (_useTestFallback) {
      await _testFallbackPrefs?.remove(key);
      return;
    }
    try {
      await _storage.delete(key: key);
    } catch (_) {}
    await _testFallbackPrefs?.remove(key);
  }

  static Future<void> deleteByPrefixes(List<String> prefixes) async {
    final matching = _memory.keys
        .where((k) => prefixes.any((p) => k.startsWith(p)))
        .toList();
    for (final k in matching) {
      await delete(k);
    }
  }
}

/// Encrypted [LocalStorage] implementation for Supabase Auth session tokens.
class SecureLocalStorage extends LocalStorage {
  SecureLocalStorage({this.persistSessionKey = 'supabase.auth.token'});

  final String persistSessionKey;

  @override
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final existingSecure = await SecureStorageService.read(persistSessionKey);
    if (existingSecure == null || existingSecure.isEmpty) {
      final legacy = prefs.getString(persistSessionKey);
      if (legacy != null && legacy.isNotEmpty) {
        await SecureStorageService.write(persistSessionKey, legacy);
        await prefs.remove(persistSessionKey);
      }
    }
  }

  @override
  Future<bool> hasAccessToken() async {
    final token = await SecureStorageService.read(persistSessionKey);
    return token != null && token.isNotEmpty;
  }

  @override
  Future<String?> accessToken() async {
    return SecureStorageService.read(persistSessionKey);
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    await SecureStorageService.write(persistSessionKey, persistSessionString);
  }

  @override
  Future<void> removePersistedSession() async {
    await SecureStorageService.delete(persistSessionKey);
  }
}
