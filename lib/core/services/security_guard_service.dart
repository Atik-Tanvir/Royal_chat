import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../config/auth_session_manager.dart';
import '../config/supabase_config.dart';

/// Native device hardware & security posture snapshot.
class DeviceFingerprint {
  final String deviceId;
  final String androidId;
  final String model;
  final String manufacturer;
  final String brand;
  final String hardware;
  final String product;
  final String tags;
  final String fingerprint;
  final String osVersion;
  final int sdkInt;
  final bool isEmulator;
  final bool isRooted;
  final String platform;

  const DeviceFingerprint({
    required this.deviceId,
    this.androidId = '',
    this.model = '',
    this.manufacturer = '',
    this.brand = '',
    this.hardware = '',
    this.product = '',
    this.tags = '',
    this.fingerprint = '',
    this.osVersion = '',
    this.sdkInt = 0,
    this.isEmulator = false,
    this.isRooted = false,
    this.platform = 'unknown',
  });

  Map<String, dynamic> toJson() => {
        'device_id': deviceId,
        'android_id': androidId,
        'device_model': model,
        'manufacturer': manufacturer,
        'brand': brand,
        'hardware': hardware,
        'product': product,
        'tags': tags,
        'fingerprint': fingerprint,
        'os_version': osVersion,
        'sdk_int': sdkInt,
        'is_emulator': isEmulator,
        'is_rooted': isRooted,
        'platform': platform,
      };
}

/// Result returned by [SecurityGuardService.precheckAction].
class SecurityCheckResult {
  final bool allowed;
  final String? reason;
  final String? code;
  final DeviceFingerprint? fingerprint;

  const SecurityCheckResult({
    required this.allowed,
    this.reason,
    this.code,
    this.fingerprint,
  });
}

/// Result returned by [SecurityGuardService.claimRewardServerVerified].
class RewardClaimResult {
  final bool ok;
  final String? blockedReason;
  final String? code;
  final bool verifiedByServer;

  const RewardClaimResult({
    required this.ok,
    this.blockedReason,
    this.code,
    this.verifiedByServer = false,
  });
}

/// Client-side + server-verified security guard for:
/// - Disposable / temporary email domain blocking
/// - Native Android emulator & root detection
/// - Server IP/VPN/Proxy/Datacenter pre-checks
/// - Rate-limited, server-verified reward claims
class SecurityGuardService {
  SecurityGuardService._();

  static const MethodChannel _deviceChannel =
      MethodChannel('com.royalchat.security/device');

  static const Duration _apiTimeout = Duration(seconds: 4);
  static const String _prefsClaimTimestampsKey =
      'royal_security_reward_claim_timestamps';
  static const String _prefsActionLastClaimKey =
      'royal_security_reward_action_last';

  // Local client burst & cooldown thresholds
  static const Duration _minBetweenAnyClaims = Duration(milliseconds: 1200);
  static const Duration _minBetweenSameAction = Duration(seconds: 8);
  static const int _maxClaimsPerMinute = 10;

  static DateTime? _lastAnyClaimMemory;
  static final Map<String, DateTime> _lastActionClaimMemory = {};

  /// 90+ known disposable / temporary email domains (exact + subdomain checked).
  static const Set<String> _disposableEmailDomains = {
    'mailinator.com',
    'mailinator.net',
    'mailinator.org',
    '10minutemail.com',
    '10minutemail.net',
    '10minutemail.org',
    '10minmail.com',
    'tempmail.com',
    'tempmail.net',
    'tempmail.org',
    'temp-mail.org',
    'temp-mail.io',
    'temp-mail.ru',
    'guerrillamail.com',
    'guerrillamail.net',
    'guerrillamail.org',
    'guerrillamail.biz',
    'guerrillamail.de',
    'guerrillamailblock.com',
    'sharklasers.com',
    'grr.la',
    'pokemail.net',
    'spam4.me',
    'yopmail.com',
    'yopmail.fr',
    'yopmail.net',
    'cool.fr.nf',
    'jetable.fr.nf',
    'nospam.ze.tc',
    'nomail.xl.cx',
    'mega.zik.dj',
    'speed.1s.fr',
    'courriel.fr.nf',
    'moncourrier.fr.nf',
    'monemail.fr.nf',
    'monmail.fr.nf',
    'trashmail.com',
    'trashmail.net',
    'trashmail.org',
    'trashmail.me',
    'trashmail.ws',
    'trash-mail.com',
    'throwawaymail.com',
    'throwawayemailaddress.com',
    'dispostable.com',
    'fakeinbox.com',
    'fakemailgenerator.com',
    'getnada.com',
    'nada.email',
    'nada.ltd',
    'maildrop.cc',
    'mohmal.com',
    'burnermail.io',
    'mailnesia.com',
    'mintemail.com',
    'mytemp.email',
    'emailondeck.com',
    'dropmail.me',
    'inboxkitten.com',
    'tempr.email',
    'discard.email',
    'discardmail.com',
    'discardmail.de',
    'spamgourmet.com',
    'spamex.com',
    'spambox.us',
    'mailcatch.com',
    'mailexpire.com',
    'mailmoat.com',
    'mailscrap.com',
    'mailshell.com',
    'mailsiphon.com',
    'mailtemp.info',
    'meltmail.com',
    'incognitomail.org',
    'incognitomail.com',
    'instant-mail.de',
    'tempinbox.com',
    'tempemail.net',
    'tempemail.com',
    'tempail.com',
    'tempmailaddress.com',
    'tmpmail.org',
    'tmpmail.net',
    'moakt.com',
    'tmail.ws',
    'linshi-email.com',
    'crazymailing.com',
    'emailfake.com',
    'generator.email',
    'harakirimail.com',
    'mail7.io',
    'inboxbear.com',
    'eyepaste.com',
    'spamdecoy.net',
    'trbvm.com',
    'wegwerfmail.de',
    'wegwerfmail.net',
    'wegwerfmail.org',
    'anonbox.net',
    'binkmail.com',
    'bobmail.info',
    'chammy.info',
    'devnullmail.com',
    'dodgit.com',
    'e4ward.com',
    'filzmail.com',
    'getairmail.com',
    'gishpuppy.com',
    'haltospam.com',
    'kasmail.com',
    'klzlk.com',
    'kurzepost.de',
    'objectmail.com',
    'oneoffemail.com',
    'pookmail.com',
    'proxymail.eu',
    'rcpt.at',
    'rppkn.com',
    'safetymail.info',
    'sendspamhere.com',
    'sneakemail.com',
    'soodonims.com',
    'spambog.com',
    'spambog.de',
    'spambog.ru',
    'spamfree24.org',
    'spamherelots.com',
    'spamhereplease.com',
    'spamthisplease.com',
    'supergreatmail.com',
    'suremail.info',
    'teleworm.us',
    'thankyou2010.com',
    'trash2009.com',
    'tyldd.com',
    'uggsrock.com',
    'zoemail.org',
  };

  /// Returns `true` if [email] belongs to a disposable / temporary domain
  /// (either exact match or subdomain match).
  static bool isDisposableEmail(String email) {
    final trimmed = email.trim().toLowerCase();
    final atIdx = trimmed.lastIndexOf('@');
    if (atIdx < 0 || atIdx >= trimmed.length - 1) return false;
    final domain = trimmed.substring(atIdx + 1).trim();
    if (domain.isEmpty) return false;

    if (_disposableEmailDomains.contains(domain)) {
      return true;
    }
    for (final blocked in _disposableEmailDomains) {
      if (domain.endsWith('.$blocked')) {
        return true;
      }
    }
    return false;
  }

  /// Collects device hardware/OS fingerprint via native Android `MethodChannel`
  /// on mobile, or returns clean Web/browser metadata on `kIsWeb`.
  static Future<DeviceFingerprint> getDeviceFingerprint(String deviceId) async {
    if (kIsWeb) {
      return DeviceFingerprint(
        deviceId: deviceId,
        androidId: '',
        model: 'Web Browser',
        manufacturer: 'Browser',
        brand: 'Web',
        hardware: 'web',
        product: 'web',
        tags: 'web',
        fingerprint: 'web',
        osVersion: 'Web',
        sdkInt: 0,
        isEmulator: false,
        isRooted: false,
        platform: 'web',
      );
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw = await _deviceChannel
            .invokeMapMethod<String, dynamic>('getDeviceFingerprint');
        if (raw != null) {
          return DeviceFingerprint(
            deviceId: deviceId,
            androidId: raw['androidId']?.toString() ?? '',
            model: raw['model']?.toString() ?? '',
            manufacturer: raw['manufacturer']?.toString() ?? '',
            brand: raw['brand']?.toString() ?? '',
            hardware: raw['hardware']?.toString() ?? '',
            product: raw['product']?.toString() ?? '',
            tags: raw['tags']?.toString() ?? '',
            fingerprint: raw['fingerprint']?.toString() ?? '',
            osVersion: raw['osVersion']?.toString() ?? '',
            sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
            isEmulator: raw['isEmulator'] == true,
            isRooted: raw['isRooted'] == true,
            platform: 'android',
          );
        }
      } catch (e) {
        debugPrint('[SecurityGuard] MethodChannel error: $e');
      }
    }

    return DeviceFingerprint(
      deviceId: deviceId,
      platform: defaultTargetPlatform.name,
      isEmulator: false,
      isRooted: false,
    );
  }

  /// Pre-flight security check for `register`, `reward_claim`, `withdrawal`, etc.
  /// Checks:
  /// 1. Disposable email rejection
  /// 2. Native emulator/root detection (with Supabase `security_flag` audit log)
  /// 3. Server `/api/security/check` IP/VPN/Proxy/Datacenter audit (4s timeout)
  static Future<SecurityCheckResult> precheckAction({
    required String action,
    String? userId,
    String? email,
  }) async {
    if (email != null && email.trim().isNotEmpty && isDisposableEmail(email)) {
      return const SecurityCheckResult(
        allowed: false,
        reason:
            'Temporary or disposable email addresses are not allowed. Please use a permanent email.',
        code: 'disposable_email',
      );
    }

    final deviceId = await AuthSessionManager.getOrCreateDeviceId();
    final fp = await getDeviceFingerprint(deviceId);

    if (!kIsWeb && (fp.isEmulator || fp.isRooted)) {
      const reason =
          'Rooted devices and Emulators are blocked for rewards and withdrawals.';
      await _logSecurityFlag(
        action: action,
        userId: userId,
        deviceId: deviceId,
        reason: reason,
        fp: fp,
      );
      return SecurityCheckResult(
        allowed: false,
        reason: reason,
        code: fp.isRooted ? 'rooted_device' : 'emulator_detected',
        fingerprint: fp,
      );
    }

    // Server IP / VPN / Proxy / Datacenter check
    final endpoints = ApiConfig.resolveApiEndpoints('/api/security/check');
    final payload = jsonEncode({
      'action': action,
      'userId': userId ?? '',
      'user_id': userId ?? '',
      'email': email ?? '',
      'deviceId': deviceId,
      'device_id': deviceId,
      'androidId': fp.androidId,
      'deviceModel': fp.model,
      'manufacturer': fp.manufacturer,
      'osVersion': fp.osVersion,
      'isEmulator': fp.isEmulator,
      'isRooted': fp.isRooted,
      'platform': fp.platform,
      'fingerprint': fp.toJson(),
    });

    for (final uri in endpoints) {
      try {
        final resp = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(_apiTimeout);

        Map<String, dynamic> body = {};
        try {
          final decoded = jsonDecode(resp.body);
          if (decoded is Map<String, dynamic>) {
            body = decoded;
          }
        } catch (_) {}

        if (resp.statusCode == 403 || body['allowed'] == false) {
          final serverReason = (body['reason'] ??
                  body['error'] ??
                  body['message'] ??
                  'Blocked by security policy (VPN/Proxy or restricted network detected).')
              .toString();
          return SecurityCheckResult(
            allowed: false,
            reason: serverReason,
            code: body['code']?.toString() ?? 'server_blocked',
            fingerprint: fp,
          );
        }

        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          return SecurityCheckResult(
            allowed: true,
            fingerprint: fp,
          );
        }
      } catch (e) {
        debugPrint('[SecurityGuard] /api/security/check note ($uri): $e');
      }
    }

    // Offline / standalone APK fallback after local checks passed
    return SecurityCheckResult(
      allowed: true,
      fingerprint: fp,
    );
  }

  /// Server-verified & rate-limited reward claim gate.
  /// Runs [precheckAction], local cooldown/burst guard, and posts to `/api/rewards/claim`.
  static Future<RewardClaimResult> claimRewardServerVerified({
    required String actionType,
    required String userId,
    required double amount,
    required String currency,
    required String description,
  }) async {
    final precheck = await precheckAction(
      action: 'reward_claim',
      userId: userId,
    );
    if (!precheck.allowed) {
      return RewardClaimResult(
        ok: false,
        blockedReason:
            precheck.reason ?? 'Reward claim blocked by security policy.',
        code: precheck.code,
      );
    }

    // Local client cooldown & burst guard
    final actionKey = '${actionType}_$description';
    final localLimitMsg = await _checkLocalRateLimit(actionKey);
    if (localLimitMsg != null) {
      return RewardClaimResult(
        ok: false,
        blockedReason: localLimitMsg,
        code: 'rate_limited',
      );
    }

    final deviceId = precheck.fingerprint?.deviceId ??
        await AuthSessionManager.getOrCreateDeviceId();
    final endpoints = ApiConfig.resolveApiEndpoints('/api/rewards/claim');
    final fp = precheck.fingerprint;
    final payload = jsonEncode({
      'actionType': actionType,
      'action_type': actionType,
      'userId': userId,
      'user_id': userId,
      'amount': amount,
      'currency': currency,
      'description': description,
      'deviceId': deviceId,
      'device_id': deviceId,
      'androidId': fp?.androidId ?? '',
      'deviceModel': fp?.model ?? '',
      'manufacturer': fp?.manufacturer ?? '',
      'osVersion': fp?.osVersion ?? '',
      'isEmulator': fp?.isEmulator ?? false,
      'isRooted': fp?.isRooted ?? false,
      'platform': fp?.platform ?? (kIsWeb ? 'web' : defaultTargetPlatform.name),
      'fingerprint': fp?.toJson(),
    });

    for (final uri in endpoints) {
      try {
        final resp = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(_apiTimeout);

        Map<String, dynamic> body = {};
        try {
          final decoded = jsonDecode(resp.body);
          if (decoded is Map<String, dynamic>) {
            body = decoded;
          }
        } catch (_) {}

        if (resp.statusCode == 403 ||
            resp.statusCode == 429 ||
            body['ok'] == false ||
            body['allowed'] == false) {
          final reason = (body['blockedReason'] ??
                  body['reason'] ??
                  body['error'] ??
                  body['message'] ??
                  (resp.statusCode == 429
                      ? 'Too many reward claims. Please wait before claiming again.'
                      : 'Reward claim blocked by security policy.'))
              .toString();
          return RewardClaimResult(
            ok: false,
            blockedReason: reason,
            code: resp.statusCode == 429
                ? 'rate_limited'
                : (body['code']?.toString() ?? 'blocked'),
          );
        }

        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          await _recordLocalClaim(actionKey);
          return const RewardClaimResult(ok: true, verifiedByServer: true);
        }
      } catch (e) {
        debugPrint('[SecurityGuard] /api/rewards/claim note ($uri): $e');
      }
    }

    // Standalone/offline fallback after passing device/VPN/local-rate-limit checks
    await _recordLocalClaim(actionKey);
    return const RewardClaimResult(ok: true, verifiedByServer: false);
  }

  static Future<String?> _checkLocalRateLimit(String actionKey) async {
    final now = DateTime.now();

    if (_lastAnyClaimMemory != null &&
        now.difference(_lastAnyClaimMemory!) < _minBetweenAnyClaims) {
      return 'Please wait a moment before claiming another reward.';
    }

    final lastSameMem = _lastActionClaimMemory[actionKey];
    if (lastSameMem != null &&
        now.difference(lastSameMem) < _minBetweenSameAction) {
      final remaining =
          (_minBetweenSameAction - now.difference(lastSameMem)).inSeconds + 1;
      return 'Please wait ${remaining}s before claiming this reward again.';
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final nowMs = now.millisecondsSinceEpoch;
      final oneMinAgoMs = nowMs - 60000;

      final rawTimestamps =
          prefs.getStringList(_prefsClaimTimestampsKey) ?? const [];
      final recent = rawTimestamps
          .map((e) => int.tryParse(e) ?? 0)
          .where((ts) => ts >= oneMinAgoMs)
          .toList();

      if (recent.length >= _maxClaimsPerMinute) {
        return 'Reward rate limit reached. Please wait a minute before claiming again.';
      }

      final rawMapStr = prefs.getString(_prefsActionLastClaimKey);
      if (rawMapStr != null && rawMapStr.isNotEmpty) {
        final decoded = jsonDecode(rawMapStr);
        if (decoded is Map<String, dynamic>) {
          final lastMs = (decoded[actionKey] as num?)?.toInt();
          if (lastMs != null &&
              nowMs - lastMs < _minBetweenSameAction.inMilliseconds) {
            final remaining = ((_minBetweenSameAction.inMilliseconds -
                        (nowMs - lastMs)) /
                    1000)
                .ceil();
            return 'Please wait ${remaining}s before claiming this reward again.';
          }
        }
      }
    } catch (e) {
      debugPrint('[SecurityGuard] Rate-limit read note: $e');
    }

    return null;
  }

  static Future<void> _recordLocalClaim(String actionKey) async {
    final now = DateTime.now();
    _lastAnyClaimMemory = now;
    _lastActionClaimMemory[actionKey] = now;

    try {
      final prefs = await SharedPreferences.getInstance();
      final nowMs = now.millisecondsSinceEpoch;
      final oneMinAgoMs = nowMs - 60000;

      final rawTimestamps =
          prefs.getStringList(_prefsClaimTimestampsKey) ?? const [];
      final updated = rawTimestamps
          .map((e) => int.tryParse(e) ?? 0)
          .where((ts) => ts >= oneMinAgoMs)
          .toList()
        ..add(nowMs);
      await prefs.setStringList(
        _prefsClaimTimestampsKey,
        updated.map((e) => e.toString()).toList(),
      );

      final rawMapStr = prefs.getString(_prefsActionLastClaimKey);
      final Map<String, dynamic> actionMap = {};
      if (rawMapStr != null && rawMapStr.isNotEmpty) {
        final decoded = jsonDecode(rawMapStr);
        if (decoded is Map<String, dynamic>) {
          actionMap.addAll(decoded);
        }
      }
      actionMap[actionKey] = nowMs;
      await prefs.setString(_prefsActionLastClaimKey, jsonEncode(actionMap));
    } catch (e) {
      debugPrint('[SecurityGuard] Rate-limit write note: $e');
    }
  }

  static Future<void> _logSecurityFlag({
    required String action,
    required String? userId,
    required String deviceId,
    required String reason,
    required DeviceFingerprint fp,
  }) async {
    try {
      await SupabaseConfig.client.from('system_messages').insert({
        'title': (userId != null && userId.isNotEmpty) ? userId : deviceId,
        'type': 'security_flag',
        'content': jsonEncode({
          'action': action,
          'user_id': userId ?? '',
          'device_id': deviceId,
          'reason': reason,
          'is_emulator': fp.isEmulator,
          'is_rooted': fp.isRooted,
          'device_model': fp.model,
          'manufacturer': fp.manufacturer,
          'android_id': fp.androidId,
          'os_version': fp.osVersion,
          'fingerprint': fp.fingerprint,
          'flagged_at': DateTime.now().toIso8601String(),
        }),
        'is_read': true,
      });
    } catch (e) {
      debugPrint('[SecurityGuard] Failed to log security_flag: $e');
    }
  }
}
