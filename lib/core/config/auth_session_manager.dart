import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_config.dart';
import '../services/security_guard_service.dart';

/// Manages active authentication session, persistent user identification,
/// single-account-per-device lock, and one-time 2,000-coin lifetime signup bonus.
class AuthSessionManager {
  static const String _keyUserId = 'royal_auth_user_id';
  static const String _keyUserName = 'royal_auth_user_name';
  static const String _keyUserEmail = 'royal_auth_user_email';
  static const String _keyUserAvatar = 'royal_auth_user_avatar';
  static const String _keyUserLanguage = 'royal_auth_user_language';
  static const String _keyUserCountry = 'royal_auth_user_country';
  static const String _keyUserCountryFlag = 'royal_auth_user_country_flag';
  static const String _keyUserBio = 'royal_auth_user_bio';
  static const String _keyUserGender = 'royal_auth_user_gender';
  static const String _keyUserAge = 'royal_auth_user_age';
  static const String _keyUserBirthday = 'royal_auth_user_birthday';
  static const String _keyProfileSetupCompleted = 'royal_auth_profile_setup_completed';

  // Persistent device & bonus tracking (preserved across sign-outs)
  static const String _keyDeviceId = 'royal_persistent_device_id';
  static const String _keyDeviceRegisteredUserId = 'royal_device_registered_uid';
  static const String _keyDeviceRegisteredHint = 'royal_device_registered_hint';
  static const String _keyClaimedBonusUids = 'royal_claimed_2k_bonus_uids';
  static const String _keyAccountVerified = 'royal_auth_account_verified';
  static const String _keyVerifiedMethod = 'royal_auth_verified_method';
  static const String _keyVerifiedContact = 'royal_auth_verified_contact';

  static String? _cachedUserId;
  static String? _cachedUserName;
  static String? _cachedUserEmail;
  static String? _cachedUserAvatar;
  static String? _cachedUserLanguage;
  static String? _cachedUserCountry;
  static String? _cachedUserCountryFlag;
  static String? _cachedUserBio;
  static String? _cachedUserGender;
  static int? _cachedUserAge;
  static String? _cachedUserBirthday;
  static bool _cachedProfileSetupCompleted = false;
  static String? _cachedDeviceRegisteredUserId;
  static bool _cachedAccountVerified = false;
  static String _cachedVerifiedMethod = '';
  static String _cachedVerifiedContact = '';
  static bool _hasSavedCountry = false;
  static bool _hasSavedLanguage = false;
  static int _lastLocalCountrySaveMs = 0;
  static int _lastLocalLanguageSaveMs = 0;

  /// Initializes local session storage from SharedPreferences
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _cachedUserId = prefs.getString(_keyUserId);
      _cachedUserName = prefs.getString(_keyUserName);
      _cachedUserEmail = prefs.getString(_keyUserEmail);
      _cachedUserAvatar = prefs.getString(_keyUserAvatar);

      final savedLang = prefs.getString(_keyUserLanguage)?.trim();
      if (savedLang != null && savedLang.isNotEmpty) {
        _cachedUserLanguage = savedLang;
        _hasSavedLanguage = true;
      } else {
        _cachedUserLanguage = 'English';
        _hasSavedLanguage = false;
      }

      final savedCountryRaw = prefs.getString(_keyUserCountry)?.trim();
      final savedCountry = normalizeCountryName(savedCountryRaw);
      final savedFlag = prefs.getString(_keyUserCountryFlag)?.trim();
      if (savedCountry.isNotEmpty) {
        _cachedUserCountry = savedCountry;
        _cachedUserCountryFlag = (savedFlag != null && savedFlag.isNotEmpty)
            ? savedFlag
            : flagForCountryName(savedCountry);
        _hasSavedCountry = savedCountry != 'Global';
      } else {
        final fallbackRegion = _detectRegionFromLocaleAndTimezone();
        _cachedUserCountry = fallbackRegion['country'];
        _cachedUserCountryFlag = fallbackRegion['flag'];
        _hasSavedCountry = false;
      }

      _cachedUserBio = prefs.getString(_keyUserBio) ?? '';
      _cachedProfileSetupCompleted = prefs.getBool(_keyProfileSetupCompleted) ?? false;
      _cachedUserGender = prefs.getString(_keyUserGender) ?? '♂ 20';
      _cachedUserAge = prefs.getInt(_keyUserAge) ?? 20;
      _cachedUserBirthday = prefs.getString(_keyUserBirthday) ?? '2004-01-01';
      _cachedDeviceRegisteredUserId = prefs.getString(_keyDeviceRegisteredUserId);
      _cachedAccountVerified = prefs.getBool(_keyAccountVerified) ?? false;
      _cachedVerifiedMethod = prefs.getString(_keyVerifiedMethod) ?? '';
      _cachedVerifiedContact = prefs.getString(_keyVerifiedContact) ?? '';

      // Ensure device ID is initialized immediately
      await getOrCreateDeviceId();
      final activeUid = currentUserId;
      if (activeUid != null && activeUid.isNotEmpty) {
        await restoreVerificationStatus(activeUid);
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] Init error: $e');
    }
  }

  /// Returns a stable per-device identifier preserved across sign-outs.
  static Future<String> getOrCreateDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var deviceId = prefs.getString(_keyDeviceId);
      if (deviceId != null && deviceId.isNotEmpty) {
        return deviceId;
      }
      final rand = Random().nextInt(999999).toString().padLeft(6, '0');
      final platformTag = kIsWeb ? 'web' : defaultTargetPlatform.name;
      deviceId = 'dev_${platformTag}_${DateTime.now().millisecondsSinceEpoch}_$rand';
      await prefs.setString(_keyDeviceId, deviceId);
      return deviceId;
    } catch (_) {
      return 'dev_fallback_${defaultTargetPlatform.name}';
    }
  }

  /// Checks whether THIS device has already created a different account.
  /// Returns a human-readable error message if blocked, or null if allowed.
  static Future<String?> checkDeviceRegistrationAllowed({
    required String candidateUserId,
    String? candidateIdentifier,
  }) async {
    if (candidateUserId == 'developer_demo_user') return null;

    final deviceId = await getOrCreateDeviceId();
    try {
      final prefs = await SharedPreferences.getInstance();
      final localUid = prefs.getString(_keyDeviceRegisteredUserId);
      final localHint = prefs.getString(_keyDeviceRegisteredHint) ?? 'existing account';

      if (localUid != null && localUid.isNotEmpty && localUid != candidateUserId) {
        return 'Only 1 account can be created per device. Please sign in to your existing account ($localHint).';
      }

      // Cross-check remote Supabase audit log for this device_id
      final remote = await SupabaseConfig.client
          .from('system_messages')
          .select('content')
          .eq('type', 'device_registration')
          .eq('title', deviceId)
          .limit(1)
          .maybeSingle();

      if (remote != null && remote['content'] != null) {
        final data = jsonDecode(remote['content'].toString()) as Map<String, dynamic>;
        final registeredUid = data['userId']?.toString() ?? '';
        final registeredHint = data['hint']?.toString() ?? localHint;
        if (registeredUid.isNotEmpty && registeredUid != candidateUserId) {
          await prefs.setString(_keyDeviceRegisteredUserId, registeredUid);
          await prefs.setString(_keyDeviceRegisteredHint, registeredHint);
          return 'This device already registered an account ($registeredHint). Only 1 account per device is allowed.';
        }
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] Device lock check note: $e');
    }
    return null;
  }

  /// Records that this device has registered [userId] (never resets on signOut).
  static Future<void> markDeviceRegistered({
    required String userId,
    required String authMethod,
    String hint = '',
  }) async {
    if (userId == 'developer_demo_user') return;
    final deviceId = await getOrCreateDeviceId();

    try {
      final prefs = await SharedPreferences.getInstance();
      final existingUid = prefs.getString(_keyDeviceRegisteredUserId);
      if (existingUid == null || existingUid.isEmpty) {
        _cachedDeviceRegisteredUserId = userId;
        await prefs.setString(_keyDeviceRegisteredUserId, userId);
        if (hint.isNotEmpty) {
          await prefs.setString(_keyDeviceRegisteredHint, hint);
        }
      }

      final remote = await SupabaseConfig.client
          .from('system_messages')
          .select('id')
          .eq('type', 'device_registration')
          .eq('title', deviceId)
          .maybeSingle();

      if (remote == null) {
        final fp = await SecurityGuardService.getDeviceFingerprint(deviceId);
        await SupabaseConfig.client.from('system_messages').insert({
          'title': deviceId,
          'type': 'device_registration',
          'content': jsonEncode({
            'device_id': deviceId,
            'user_id': userId,
            'userId': userId,
            'method': authMethod,
            'hint': hint,
            'android_id': fp.androidId,
            'device_model': fp.model,
            'manufacturer': fp.manufacturer,
            'os_version': fp.osVersion,
            'is_emulator': fp.isEmulator,
            'is_rooted': fp.isRooted,
            'registeredAt': DateTime.now().toIso8601String(),
          }),
          'is_read': true,
        });
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] markDeviceRegistered note: $e');
    }
  }

  /// Claims the 2,000-coin welcome bonus ONCE per lifetime per account.
  /// Returns `true` ONLY on the very first claim for [userId].
  static Future<bool> claimOneTimeSignupBonus(String userId) async {
    if (userId.isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final localClaimed = (prefs.getStringList(_keyClaimedBonusUids) ?? []).toSet();
      if (localClaimed.contains(userId)) {
        return false;
      }

      // Check Supabase ledger so uninstalling or switching browsers can't double-claim
      final remoteClaim = await SupabaseConfig.client
          .from('system_messages')
          .select('id')
          .eq('type', 'signup_bonus')
          .eq('title', userId)
          .maybeSingle();

      if (remoteClaim != null) {
        localClaimed.add(userId);
        await prefs.setStringList(_keyClaimedBonusUids, localClaimed.toList());
        return false;
      }

      final existingTx = await SupabaseConfig.client
          .from('coin_transactions')
          .select('id')
          .eq('user_id', userId)
          .eq('type', 'signup_bonus')
          .maybeSingle();

      if (existingTx != null) {
        localClaimed.add(userId);
        await prefs.setStringList(_keyClaimedBonusUids, localClaimed.toList());
        return false;
      }

      // Mark claimed permanently
      localClaimed.add(userId);
      await prefs.setStringList(_keyClaimedBonusUids, localClaimed.toList());

      try {
        await SupabaseConfig.client.from('system_messages').insert({
          'title': userId,
          'type': 'signup_bonus',
          'content': '2000',
          'is_read': true,
        });
      } catch (_) {}

      return true;
    } catch (e) {
      debugPrint('[AuthSessionManager] claimOneTimeSignupBonus note: $e');
      return false;
    }
  }

  /// Returns the active authenticated user ID
  static String? get currentUserId {
    final supabaseUser = SupabaseConfig.client.auth.currentUser;
    if (supabaseUser != null) {
      return supabaseUser.id;
    }
    return _cachedUserId;
  }

  static String? get currentUserName => _cachedUserName;
  static String? get currentUserEmail => _cachedUserEmail;
  static String? get currentUserAvatar => _cachedUserAvatar;
  static String? get currentUserLanguage => _cachedUserLanguage ?? 'English';
  static String? get currentUserCountry => _cachedUserCountry ?? 'Global';
  static String? get currentUserCountryFlag => _cachedUserCountryFlag ?? '🌍';
  static bool get hasSavedCountry => _hasSavedCountry;
  static bool get hasSavedLanguage => _hasSavedLanguage;
  static bool get hasRecentlySavedCountry =>
      _lastLocalCountrySaveMs > 0 &&
      (DateTime.now().millisecondsSinceEpoch - _lastLocalCountrySaveMs) < 60000;
  static bool get hasRecentlySavedLanguage =>
      _lastLocalLanguageSaveMs > 0 &&
      (DateTime.now().millisecondsSinceEpoch - _lastLocalLanguageSaveMs) < 60000;

  /// Normalizes country aliases such as 'UAE' <-> 'United Arab Emirates'.
  static String normalizeCountryName(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return '';
    switch (trimmed.toLowerCase()) {
      case 'uae':
      case 'united arab emirates':
        return 'United Arab Emirates';
      case 'usa':
      case 'united states':
      case 'us':
        return 'United States';
      case 'uk':
      case 'united kingdom':
      case 'gb':
        return 'United Kingdom';
      default:
        return trimmed;
    }
  }

  /// Resolves a flag emoji from a country name, supporting aliases & all supported countries.
  static String flagForCountryName(String? country) {
    final normalized = normalizeCountryName(country);
    if (normalized.isEmpty) return '🌍';
    for (final entry in _countryNamesByCode.entries) {
      if (entry.value.toLowerCase() == normalized.toLowerCase()) {
        return flagEmojiFromCode(entry.key);
      }
    }
    switch (normalized.toLowerCase()) {
      case 'qatar':
        return '🇶🇦';
      case 'kuwait':
        return '🇰🇼';
      case 'oman':
        return '🇴🇲';
      case 'global':
        return '🌍';
      default:
        return '🌍';
    }
  }

  /// Converts an ISO 3166-1 alpha-2 country code (e.g. "US", "BD", "IN")
  /// into its regional indicator flag emoji.
  static String flagEmojiFromCode(String? code) {
    final c = (code ?? '').trim().toUpperCase();
    if (c.length != 2) return '🌍';
    final a = c.codeUnitAt(0);
    final b = c.codeUnitAt(1);
    if (a < 65 || a > 90 || b < 65 || b > 90) return '🌍';
    return String.fromCharCodes([0x1F1E6 + (a - 65), 0x1F1E6 + (b - 65)]);
  }

  static const Map<String, String> _countryNamesByCode = {
    'US': 'United States',
    'GB': 'United Kingdom',
    'CA': 'Canada',
    'AU': 'Australia',
    'IN': 'India',
    'PK': 'Pakistan',
    'BD': 'Bangladesh',
    'AE': 'United Arab Emirates',
    'SA': 'Saudi Arabia',
    'MY': 'Malaysia',
    'ID': 'Indonesia',
    'SG': 'Singapore',
    'PH': 'Philippines',
    'NP': 'Nepal',
    'LK': 'Sri Lanka',
    'TR': 'Turkey',
    'EG': 'Egypt',
    'DE': 'Germany',
    'FR': 'France',
    'IT': 'Italy',
    'ES': 'Spain',
    'BR': 'Brazil',
    'JP': 'Japan',
    'KR': 'South Korea',
    'NG': 'Nigeria',
    'ZA': 'South Africa',
  };

  static Map<String, String> _detectRegionFromLocaleAndTimezone() {
    try {
      final locale = PlatformDispatcher.instance.locale;
      final cc = (locale.countryCode ?? '').toUpperCase();
      if (cc.length == 2 && _countryNamesByCode.containsKey(cc)) {
        return {
          'country': _countryNamesByCode[cc]!,
          'flag': flagEmojiFromCode(cc),
        };
      }
      final offsetMins = DateTime.now().timeZoneOffset.inMinutes;
      switch (offsetMins) {
        case 360:
          return {'country': 'Bangladesh', 'flag': '🇧🇩'};
        case 330:
          return {'country': 'India', 'flag': '🇮🇳'};
        case 300:
          return {'country': 'Pakistan', 'flag': '🇵🇰'};
        case 240:
          return {'country': 'United Arab Emirates', 'flag': '🇦🇪'};
        case 180:
          return {'country': 'Saudi Arabia', 'flag': '🇸🇦'};
        case 420:
          return {'country': 'Indonesia', 'flag': '🇮🇩'};
        case 480:
          return {'country': 'Malaysia', 'flag': '🇲🇾'};
        case 540:
          return {'country': 'Japan', 'flag': '🇯🇵'};
        case 0:
          return {'country': 'United Kingdom', 'flag': '🇬🇧'};
        case -300:
        case -360:
        case -420:
        case -480:
          return {'country': 'United States', 'flag': '🇺🇸'};
      }
    } catch (_) {}
    return {'country': 'Global', 'flag': '🌍'};
  }

  /// Dynamically detects the user's current country & regional flag using
  /// IP geolocation (with device locale/timezone fallback) and saves it.
  static Future<Map<String, String>> detectAndSaveDeviceRegion() async {
    if (_hasSavedCountry &&
        _cachedUserCountry != null &&
        _cachedUserCountry!.isNotEmpty &&
        _cachedUserCountry != 'Global') {
      return {
        'country': _cachedUserCountry!,
        'flag': _cachedUserCountryFlag ?? flagForCountryName(_cachedUserCountry),
      };
    }

    Map<String, String> resolved = _detectRegionFromLocaleAndTimezone();
    try {
      final resp = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(milliseconds: 2500));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        if (json['success'] != false) {
          final country = normalizeCountryName(json['country']?.toString());
          final code = json['country_code']?.toString().trim() ?? '';
          if (country.isNotEmpty) {
            resolved = {
              'country': country,
              'flag': flagEmojiFromCode(code),
            };
          }
        }
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] IP geo fallback to locale/tz: $e');
    }

    _cachedUserCountry = resolved['country'];
    _cachedUserCountryFlag = resolved['flag'];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserCountry, resolved['country']!);
      await prefs.setString(_keyUserCountryFlag, resolved['flag']!);
    } catch (_) {}

    return resolved;
  }
  static String? get currentUserBio => _cachedUserBio ?? '';
  static String? get currentUserGender => _cachedUserGender ?? '♂ 20';
  static int? get currentUserAge => _cachedUserAge ?? 20;
  static String? get currentUserBirthday => _cachedUserBirthday ?? '2004-01-01';
  static bool get isProfileSetupCompleted => _cachedProfileSetupCompleted;
  static String? get registeredDeviceUserId => _cachedDeviceRegisteredUserId;
  static bool get hasLatestDeviceAccount =>
      _cachedDeviceRegisteredUserId != null &&
      _cachedDeviceRegisteredUserId!.isNotEmpty;
  static bool get isAccountVerified => _cachedAccountVerified;
  static String get verifiedMethod => _cachedVerifiedMethod;
  static String get verifiedContact => _cachedVerifiedContact;

  /// Returns an existing device-bound userId (if previously started) or generates a new instant guest userId.
  static Future<String> getOrCreateQuickStartUserId() async {
    final deviceId = await getOrCreateDeviceId();
    try {
      final prefs = await SharedPreferences.getInstance();
      final localUid = prefs.getString(_keyDeviceRegisteredUserId);
      if (localUid != null && localUid.isNotEmpty) {
        _cachedDeviceRegisteredUserId = localUid;
        return localUid;
      }

      final remote = await SupabaseConfig.client
          .from('system_messages')
          .select('content')
          .eq('type', 'device_registration')
          .eq('title', deviceId)
          .limit(1)
          .maybeSingle();

      if (remote != null && remote['content'] != null) {
        final data = jsonDecode(remote['content'].toString()) as Map<String, dynamic>;
        final registeredUid =
            (data['user_id'] ?? data['userId'])?.toString() ?? '';
        if (registeredUid.isNotEmpty) {
          _cachedDeviceRegisteredUserId = registeredUid;
          await prefs.setString(_keyDeviceRegisteredUserId, registeredUid);
          return registeredUid;
        }
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] getOrCreateQuickStartUserId note: $e');
    }
    return 'quick_$deviceId';
  }

  /// Marks this account as verified via Google, Email, or Phone and persists remotely.
  static Future<void> setAccountVerified({
    required String method,
    required String contact,
    String? userId,
  }) async {
    final uid = userId ?? currentUserId ?? '';
    _cachedAccountVerified = true;
    _cachedVerifiedMethod = method;
    _cachedVerifiedContact = contact;
    if (contact.contains('@')) {
      _cachedUserEmail = contact;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyAccountVerified, true);
      await prefs.setString(_keyVerifiedMethod, method);
      await prefs.setString(_keyVerifiedContact, contact);
      if (contact.contains('@')) {
        await prefs.setString(_keyUserEmail, contact);
      }

      if (uid.isNotEmpty) {
        await SupabaseConfig.client.from('system_messages').insert({
          'title': uid,
          'type': 'account_verification',
          'content': jsonEncode({
            'user_id': uid,
            'method': method,
            'contact': contact,
            'verifiedAt': DateTime.now().toIso8601String(),
          }),
          'is_read': true,
        });
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] setAccountVerified note: $e');
    }
  }

  /// Restores account verification status locally or from Supabase for [userId].
  static Future<void> restoreVerificationStatus(String userId) async {
    if (userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final remote = await SupabaseConfig.client
          .from('system_messages')
          .select('content')
          .eq('type', 'account_verification')
          .eq('title', userId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (remote != null && remote['content'] != null) {
        final data = jsonDecode(remote['content'].toString()) as Map<String, dynamic>;
        final method = data['method']?.toString() ?? '';
        final contact = data['contact']?.toString() ?? '';
        if (method.isNotEmpty) {
          _cachedAccountVerified = true;
          _cachedVerifiedMethod = method;
          _cachedVerifiedContact = contact;
          await prefs.setBool(_keyAccountVerified, true);
          await prefs.setString(_keyVerifiedMethod, method);
          await prefs.setString(_keyVerifiedContact, contact);
          return;
        }
      }
    } catch (e) {
      debugPrint('[AuthSessionManager] restoreVerificationStatus note: $e');
    }
  }

  /// Returns true only if an authenticated Google/Supabase session is active
  static bool get hasActiveSession {
    final supabaseSession = SupabaseConfig.client.auth.currentSession;
    if (supabaseSession != null) return true;
    return _cachedUserId != null && _cachedUserId!.isNotEmpty;
  }

  /// Persists authentic user session credentials
  static Future<void> saveSession({
    required String userId,
    required String name,
    required String email,
    required String avatarUrl,
  }) async {
    _cachedUserId = userId;
    _cachedUserName = name;
    _cachedUserEmail = email;
    _cachedUserAvatar = avatarUrl;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserId, userId);
      await prefs.setString(_keyUserName, name);
      await prefs.setString(_keyUserEmail, email);
      await prefs.setString(_keyUserAvatar, avatarUrl);
    } catch (e) {
      debugPrint('[AuthSessionManager] Save session error: $e');
    }
  }

  /// Persists full personal profile attributes (country, language, bio, gender, age, birthday)
  static Future<void> saveProfileDetails({
    String? name,
    String? avatarUrl,
    String? country,
    String? countryFlag,
    String? language,
    String? bio,
    String? gender,
    int? age,
    String? birthday,
    bool fromRemoteSync = false,
  }) async {
    final normalizedCountry =
        country != null ? normalizeCountryName(country) : null;
    final cleanFlag = countryFlag?.trim();
    final effectiveFlag = (cleanFlag != null && cleanFlag.isNotEmpty)
        ? cleanFlag
        : (normalizedCountry != null && normalizedCountry.isNotEmpty
            ? flagForCountryName(normalizedCountry)
            : null);
    final cleanLanguage = language?.trim();

    if (name != null) _cachedUserName = name;
    if (avatarUrl != null) _cachedUserAvatar = avatarUrl;
    if (normalizedCountry != null && normalizedCountry.isNotEmpty) {
      _cachedUserCountry = normalizedCountry;
      _hasSavedCountry = normalizedCountry != 'Global';
      if (!fromRemoteSync) {
        _lastLocalCountrySaveMs = DateTime.now().millisecondsSinceEpoch;
      }
    }
    if (effectiveFlag != null && effectiveFlag.isNotEmpty) {
      _cachedUserCountryFlag = effectiveFlag;
    }
    if (cleanLanguage != null && cleanLanguage.isNotEmpty) {
      _cachedUserLanguage = cleanLanguage;
      _hasSavedLanguage = true;
      if (!fromRemoteSync) {
        _lastLocalLanguageSaveMs = DateTime.now().millisecondsSinceEpoch;
      }
    }
    if (bio != null) _cachedUserBio = bio;
    if (gender != null) _cachedUserGender = gender;
    if (age != null) _cachedUserAge = age;
    if (birthday != null) _cachedUserBirthday = birthday;
    _cachedProfileSetupCompleted = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (name != null) await prefs.setString(_keyUserName, name);
      if (avatarUrl != null) await prefs.setString(_keyUserAvatar, avatarUrl);
      if (normalizedCountry != null && normalizedCountry.isNotEmpty) {
        await prefs.setString(_keyUserCountry, normalizedCountry);
      }
      if (effectiveFlag != null && effectiveFlag.isNotEmpty) {
        await prefs.setString(_keyUserCountryFlag, effectiveFlag);
      }
      if (cleanLanguage != null && cleanLanguage.isNotEmpty) {
        await prefs.setString(_keyUserLanguage, cleanLanguage);
      }
      if (bio != null) await prefs.setString(_keyUserBio, bio);
      if (gender != null) await prefs.setString(_keyUserGender, gender);
      if (age != null) await prefs.setInt(_keyUserAge, age);
      if (birthday != null) await prefs.setString(_keyUserBirthday, birthday);
      await prefs.setBool(_keyProfileSetupCompleted, true);
    } catch (e) {
      debugPrint('[AuthSessionManager] Save profile details error: $e');
    }
  }

  /// Sets whether the initial profile setup wizard was finished
  static Future<void> markProfileSetupCompleted(bool completed) async {
    _cachedProfileSetupCompleted = completed;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyProfileSetupCompleted, completed);
    } catch (e) {
      debugPrint('[AuthSessionManager] Mark profile setup error: $e');
    }
  }

  /// Clears active session and signs out from Google & Supabase
  /// Note: Preserves device registration & 2k bonus lock across sign-outs!
  static Future<void> signOut() async {
    try {
      await SupabaseConfig.client.auth.signOut();
    } catch (e) {
      debugPrint('[AuthSessionManager] Supabase signOut error: $e');
    }

    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();
      await googleSignIn.signOut();
    } catch (e) {
      debugPrint('[AuthSessionManager] Google signOut error: $e');
    }

    _cachedUserId = null;
    _cachedUserName = null;
    _cachedUserEmail = null;
    _cachedUserAvatar = null;
    _cachedUserCountry = null;
    _cachedUserCountryFlag = null;
    _cachedUserLanguage = null;
    _cachedUserBio = null;
    _cachedUserGender = null;
    _cachedUserAge = null;
    _cachedUserBirthday = null;
    _cachedProfileSetupCompleted = false;
    _hasSavedCountry = false;
    _hasSavedLanguage = false;
    _lastLocalCountrySaveMs = 0;
    _lastLocalLanguageSaveMs = 0;
    _cachedAccountVerified = false;
    _cachedVerifiedMethod = '';
    _cachedVerifiedContact = '';

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyUserId);
      await prefs.remove(_keyUserName);
      await prefs.remove(_keyUserEmail);
      await prefs.remove(_keyUserAvatar);
      await prefs.remove(_keyUserCountry);
      await prefs.remove(_keyUserCountryFlag);
      await prefs.remove(_keyUserLanguage);
      await prefs.remove(_keyUserBio);
      await prefs.remove(_keyUserGender);
      await prefs.remove(_keyUserAge);
      await prefs.remove(_keyUserBirthday);
      await prefs.remove(_keyProfileSetupCompleted);
      await prefs.remove(_keyAccountVerified);
      await prefs.remove(_keyVerifiedMethod);
      await prefs.remove(_keyVerifiedContact);
    } catch (e) {
      debugPrint('[AuthSessionManager] Remove session error: $e');
    }
  }
}
