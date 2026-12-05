import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants/currency_constants.dart';

/// Dispatches deduplicated Meta Conversions API (CAPI) events through the
/// secure server-side `/api/tracking/capi` endpoint (keeping the Meta CAPI
/// Access Token strictly off-device).
class MetaTrackingService {
  MetaTrackingService._();

  static final Random _rand = Random();

  static String _generateEventId(String eventName) {
    final suffix = _rand.nextInt(999999).toString().padLeft(6, '0');
    return 'rc_${eventName.toLowerCase()}_${DateTime.now().millisecondsSinceEpoch}_$suffix';
  }

  static List<String> _resolveEndpoints() {
    return <String>[
      if (kIsWeb) '${Uri.base.origin}/api/tracking/capi',
      'http://localhost:4000/api/tracking/capi',
      if (!kIsWeb) 'http://10.0.2.2:4000/api/tracking/capi',
    ];
  }

  static Future<void> trackEvent({
    required String eventName,
    String? userId,
    String? email,
    String? phone,
    String? country,
    double? value,
    String currency = 'USD',
    String? contentName,
    List<String>? contentIds,
    int? numItems,
  }) async {
    final eventId = _generateEventId(eventName);
    final payload = <String, dynamic>{
      'eventName': eventName,
      'eventId': eventId,
      'actionSource': kIsWeb ? 'website' : 'app',
      'channel': kIsWeb ? 'Flutter Web -> CAPI' : 'Flutter Mobile -> CAPI',
      'eventSourceUrl': kIsWeb ? Uri.base.toString() : 'app://royalchatlive',
      'userData': {
        if (userId != null && userId.isNotEmpty) 'externalId': userId,
        if (email != null && email.isNotEmpty) 'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (country != null && country.isNotEmpty) 'country': country,
      },
      'customData': {
        if (value != null) 'value': value,
        'currency': currency,
        if (contentName != null && contentName.isNotEmpty) 'contentName': contentName,
        if (contentIds != null && contentIds.isNotEmpty) 'contentIds': contentIds,
        if (numItems != null) 'numItems': numItems,
      },
    };

    for (final url in _resolveEndpoints()) {
      try {
        final res = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 4));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          debugPrint('[MetaTrackingService] $eventName ($eventId) dispatched via $url');
          return;
        }
      } catch (_) {
        // Try next endpoint quietly
      }
    }
  }

  static Future<void> trackRegistration({
    required String userId,
    String? email,
    String? phone,
    String authMethod = 'email',
  }) {
    return trackEvent(
      eventName: 'CompleteRegistration',
      userId: userId,
      email: email,
      phone: phone,
      contentName: 'New Account ($authMethod • 2,000 Coins Bonus)',
      value: 0.0,
    );
  }

  static Future<void> trackInitiateCheckout({
    required String userId,
    required String packageName,
    required double priceUsd,
  }) {
    return trackEvent(
      eventName: 'InitiateCheckout',
      userId: userId,
      value: priceUsd,
      currency: 'USD',
      contentName: packageName,
      numItems: 1,
    );
  }

  static Future<void> trackPurchase({
    required String userId,
    required String packageTitle,
    required double coinsAmount,
    required String gateway,
  }) {
    // Approximate USD value (900,000 Red Coins = $1.00 USD)
    final estimatedUsd = double.parse(CurrencyConstants.redCoinsToUsd(coinsAmount).toStringAsFixed(2));
    return trackEvent(
      eventName: 'Purchase',
      userId: userId,
      value: estimatedUsd,
      currency: 'USD',
      contentName: '$packageTitle ($gateway)',
      contentIds: ['coins_${coinsAmount.toInt()}'],
      numItems: 1,
    );
  }
}
