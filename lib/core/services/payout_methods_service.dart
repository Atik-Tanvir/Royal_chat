import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/auth_session_manager.dart';
import '../config/supabase_config.dart';

class PayoutMethodSpec {
  final String name;
  final String feeLabel;
  final String arrivalLabel;
  final String currencyCode;
  final String currencySymbol;
  final double usdExchangeRate;
  final String accountLabel;
  final String accountHint;
  final bool requiresBankName;
  final String adminReceivingDetails;
  final String topUpDesc;

  const PayoutMethodSpec({
    required this.name,
    required this.feeLabel,
    required this.arrivalLabel,
    required this.currencyCode,
    required this.currencySymbol,
    required this.usdExchangeRate,
    required this.accountLabel,
    required this.accountHint,
    this.requiresBankName = false,
    required this.adminReceivingDetails,
    required this.topUpDesc,
  });
}

class BoundPayoutAccount {
  final String methodName;
  final String accountNumber;
  final String holderName;
  final String bankName;
  final bool isDefault;
  final DateTime updatedAt;

  const BoundPayoutAccount({
    required this.methodName,
    required this.accountNumber,
    required this.holderName,
    this.bankName = '',
    this.isDefault = false,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'methodName': methodName,
        'accountNumber': accountNumber,
        'holderName': holderName,
        'bankName': bankName,
        'isDefault': isDefault,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory BoundPayoutAccount.fromJson(Map<String, dynamic> json) =>
      BoundPayoutAccount(
        methodName: json['methodName']?.toString() ?? 'bKash',
        accountNumber: json['accountNumber']?.toString() ?? '',
        holderName: json['holderName']?.toString() ?? '',
        bankName: json['bankName']?.toString() ?? '',
        isDefault: json['isDefault'] == true,
        updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  BoundPayoutAccount copyWith({
    String? accountNumber,
    String? holderName,
    String? bankName,
    bool? isDefault,
  }) =>
      BoundPayoutAccount(
        methodName: methodName,
        accountNumber: accountNumber ?? this.accountNumber,
        holderName: holderName ?? this.holderName,
        bankName: bankName ?? this.bankName,
        isDefault: isDefault ?? this.isDefault,
        updatedAt: DateTime.now(),
      );
}

/// Manages all 10 unified manual payment methods, user-bound payout accounts,
/// default account selection, validation, and Supabase sync.
class PayoutMethodsService {
  PayoutMethodsService._();

  static const List<PayoutMethodSpec> allMethods = [
    PayoutMethodSpec(
      name: 'bKash',
      feeLabel: 'Fee: 3%',
      arrivalLabel: 'Arrival: 24 hours',
      currencyCode: 'BDT',
      currencySymbol: '৳',
      usdExchangeRate: 120.0,
      accountLabel: 'bKash Personal Number (11 Digits)',
      accountHint: 'e.g. 01712345678',
      adminReceivingDetails: '01812345678',
      topUpDesc: 'Send Money to Admin Personal bKash',
    ),
    PayoutMethodSpec(
      name: 'Nagad',
      feeLabel: 'Fee: 3%',
      arrivalLabel: 'Arrival: 24 hours',
      currencyCode: 'BDT',
      currencySymbol: '৳',
      usdExchangeRate: 120.0,
      accountLabel: 'Nagad Account Number (11 Digits)',
      accountHint: 'e.g. 01812345678',
      adminReceivingDetails: '01912345678',
      topUpDesc: 'Send Money to Admin Personal Nagad',
    ),
    PayoutMethodSpec(
      name: 'Binance (BEP20)',
      feeLabel: 'Fee: 1.5%',
      arrivalLabel: 'Arrival: 1 hour',
      currencyCode: 'USDT',
      currencySymbol: '\$',
      usdExchangeRate: 1.0,
      accountLabel: 'Binance BEP20 Wallet Address / Pay ID',
      accountHint: '0x71C...89A (BEP20) or Binance Pay ID',
      adminReceivingDetails: '0x8F4e21A9c30B55dE91a4A72091bE0012C4f9b210',
      topUpDesc: 'USDT (BSC / BEP20 Network)',
    ),
    PayoutMethodSpec(
      name: 'Rocket',
      feeLabel: 'Fee: 3%',
      arrivalLabel: 'Arrival: 24 hours',
      currencyCode: 'BDT',
      currencySymbol: '৳',
      usdExchangeRate: 120.0,
      accountLabel: 'Rocket Account Number (11-12 Digits)',
      accountHint: 'e.g. 017123456789',
      adminReceivingDetails: '017123456789',
      topUpDesc: 'DBBL Rocket Send Money',
    ),
    PayoutMethodSpec(
      name: 'Epay',
      feeLabel: 'Fee: 1.5%',
      arrivalLabel: 'Arrival: 1 hour',
      currencyCode: 'USD',
      currencySymbol: '\$',
      usdExchangeRate: 1.0,
      accountLabel: 'Epay Account Email / Wallet ID',
      accountHint: 'e.g. yourname@epay.com',
      adminReceivingDetails: 'pay@royalchatlive.com',
      topUpDesc: 'Epay Global USD Transfer',
    ),
    PayoutMethodSpec(
      name: 'Google Pay',
      feeLabel: 'Fee: 2%',
      arrivalLabel: 'Arrival: 1-2 hours',
      currencyCode: 'INR',
      currencySymbol: '₹',
      usdExchangeRate: 86.0,
      accountLabel: 'Google Pay Phone / UPI ID',
      accountHint: 'e.g. 9876543210 or name@oksbi',
      adminReceivingDetails: 'royalchat.pay@oksbi',
      topUpDesc: 'Instant Google Pay / UPI Transfer',
    ),
    PayoutMethodSpec(
      name: 'PhonePe',
      feeLabel: 'Fee: 2%',
      arrivalLabel: 'Arrival: 1-2 hours',
      currencyCode: 'INR',
      currencySymbol: '₹',
      usdExchangeRate: 86.0,
      accountLabel: 'PhonePe Phone / UPI ID',
      accountHint: 'e.g. 9876543210 or name@ybl',
      adminReceivingDetails: 'royalchat.pay@ybl',
      topUpDesc: 'PhonePe UPI Direct Transfer',
    ),
    PayoutMethodSpec(
      name: 'Paytm',
      feeLabel: 'Fee: 2%',
      arrivalLabel: 'Arrival: 1-2 hours',
      currencyCode: 'INR',
      currencySymbol: '₹',
      usdExchangeRate: 86.0,
      accountLabel: 'Paytm Wallet / UPI ID',
      accountHint: 'e.g. 9876543210 or name@paytm',
      adminReceivingDetails: 'royalchat.pay@paytm',
      topUpDesc: 'Paytm Wallet or UPI Transfer',
    ),
    PayoutMethodSpec(
      name: 'PKR Bank Transfer',
      feeLabel: 'Fee: 3%',
      arrivalLabel: 'Arrival: T+1',
      currencyCode: 'PKR',
      currencySymbol: 'Rs ',
      usdExchangeRate: 278.0,
      accountLabel: 'PKR Bank Account / IBAN',
      accountHint: 'e.g. PK36MEZN0001234567890123',
      requiresBankName: true,
      adminReceivingDetails: 'Meezan Bank • PK42MEZN0001122334455667',
      topUpDesc: 'Direct IBAN / Interbank Transfer',
    ),
    PayoutMethodSpec(
      name: 'Easypaisa',
      feeLabel: 'Fee: 2.5%',
      arrivalLabel: 'Arrival: 24 hours',
      currencyCode: 'PKR',
      currencySymbol: 'Rs ',
      usdExchangeRate: 278.0,
      accountLabel: 'Easypaisa Mobile Number (11 Digits)',
      accountHint: 'e.g. 03451234567',
      adminReceivingDetails: '03451234567',
      topUpDesc: 'Easypaisa Mobile Wallet Transfer',
    ),
  ];

  static PayoutMethodSpec specFor(String name) {
    return allMethods.firstWhere(
      (m) => m.name.toLowerCase() == name.toLowerCase(),
      orElse: () => allMethods.first,
    );
  }

  static String? validateAccount({
    required String methodName,
    required String accountNumber,
    required String holderName,
    String bankName = '',
  }) {
    final acc = accountNumber.trim();
    if (acc.isEmpty) {
      return 'Please enter your $methodName account details';
    }
    if (holderName.trim().isEmpty) {
      return 'Please enter the account holder full name';
    }

    final lower = methodName.toLowerCase();
    if (lower == 'bkash' || lower == 'nagad') {
      if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(acc)) {
        return 'Invalid $methodName number! Must be 11 digits starting with 01 (e.g. 01712345678)';
      }
    } else if (lower == 'rocket') {
      if (!RegExp(r'^01[3-9]\d{8,9}$').hasMatch(acc)) {
        return 'Invalid Rocket number! Must be 11 or 12 digits starting with 01';
      }
    } else if (lower == 'easypaisa') {
      final clean = acc.replaceAll(RegExp(r'[\s-]'), '');
      if (!RegExp(r'^(?:03|\+?923)\d{9}$').hasMatch(clean)) {
        return 'Invalid Easypaisa number! Must be 11 digits starting with 03 (e.g. 03451234567)';
      }
    } else if (lower.contains('binance')) {
      final isBep20 = RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(acc);
      final isPayId = RegExp(r'^\d{6,16}$').hasMatch(acc);
      if (!isBep20 && !isPayId) {
        return 'Enter a valid BEP20 address (0x... 42 chars) or numeric Binance Pay ID';
      }
    } else if (lower == 'epay') {
      final isEmail = acc.contains('@') && acc.contains('.') && acc.length >= 6;
      final isId = RegExp(r'^[a-zA-Z0-9._-]{5,}$').hasMatch(acc);
      if (!isEmail && !isId) {
        return 'Enter a valid Epay email or account ID';
      }
    } else if (lower.contains('bank')) {
      if (bankName.trim().isEmpty) {
        return 'Please enter your Bank Name (e.g. Meezan Bank, HBL, UBL)';
      }
      if (acc.replaceAll(RegExp(r'\s+'), '').length < 8) {
        return 'Enter a valid Bank Account Number or IBAN (min 8 chars)';
      }
    } else {
      // Google Pay, PhonePe, Paytm
      final isUpi = acc.contains('@') && acc.length >= 5;
      final isPhone = RegExp(r'^\d{10}$').hasMatch(acc);
      if (!isUpi && !isPhone) {
        return 'Invalid $methodName details! Enter a 10-digit phone or UPI ID (e.g. name@bank)';
      }
    }
    return null;
  }

  static String _storageKey(String userId) => 'gamegala_bound_payouts_v1_$userId';

  static Future<List<BoundPayoutAccount>> loadBoundAccounts() async {
    final userId = AuthSessionManager.currentUserId ?? 'guest';
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey(userId));
    List<BoundPayoutAccount> local = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        local = decoded
            .map((e) => BoundPayoutAccount.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {}
    }

    // Best-effort sync from Supabase system_messages so multi-device retains saved payout methods
    try {
      final rows = await SupabaseConfig.client
          .from('system_messages')
          .select('content, created_at')
          .eq('type', 'user_payout_methods')
          .ilike('content', '%$userId%')
          .order('created_at', ascending: false)
          .limit(1);
      if ((rows as List).isNotEmpty) {
        final content = rows.first['content']?.toString() ?? '';
        final parsed = jsonDecode(content) as Map<String, dynamic>;
        if (parsed['user_id'] == userId && parsed['accounts'] is List) {
          final remote = (parsed['accounts'] as List)
              .map((e) => BoundPayoutAccount.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          if (remote.length >= local.length && remote.isNotEmpty) {
            await prefs.setString(
              _storageKey(userId),
              jsonEncode(remote.map((a) => a.toJson()).toList()),
            );
            return remote;
          }
        }
      }
    } catch (e) {
      debugPrint('[PayoutMethodsService] Remote load note: $e');
    }

    return local;
  }

  static Future<List<BoundPayoutAccount>> saveBoundAccount(
    BoundPayoutAccount account,
  ) async {
    final userId = AuthSessionManager.currentUserId ?? 'guest';
    final existing = await loadBoundAccounts();

    // If setting this as default OR no default exists yet, ensure exactly one default
    final hasAnyDefault = existing.any((a) => a.isDefault);
    final shouldBeDefault = account.isDefault || !hasAnyDefault;

    final updated = <BoundPayoutAccount>[];
    bool replaced = false;
    for (final item in existing) {
      if (item.methodName.toLowerCase() == account.methodName.toLowerCase()) {
        updated.add(account.copyWith(isDefault: shouldBeDefault));
        replaced = true;
      } else {
        updated.add(
          shouldBeDefault ? item.copyWith(isDefault: false) : item,
        );
      }
    }
    if (!replaced) {
      updated.add(account.copyWith(isDefault: shouldBeDefault));
    }

    await _persistAll(userId, updated);
    return updated;
  }

  static Future<List<BoundPayoutAccount>> setDefaultMethod(String methodName) async {
    final userId = AuthSessionManager.currentUserId ?? 'guest';
    final existing = await loadBoundAccounts();
    final updated = existing
        .map(
          (a) => a.copyWith(
            isDefault: a.methodName.toLowerCase() == methodName.toLowerCase(),
          ),
        )
        .toList();
    await _persistAll(userId, updated);
    return updated;
  }

  static Future<void> _persistAll(
    String userId,
    List<BoundPayoutAccount> accounts,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey(userId),
      jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );

    try {
      await SupabaseConfig.client.from('system_messages').insert({
        'title': 'Saved Payout Method Updated',
        'content': jsonEncode({
          'user_id': userId,
          'accounts': accounts.map((a) => a.toJson()).toList(),
        }),
        'type': 'user_payout_methods',
        'is_read': true,
      });
    } catch (e) {
      debugPrint('[PayoutMethodsService] Remote sync error: $e');
    }
  }
}
