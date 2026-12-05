import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/supabase_config.dart';
import '../constants/currency_constants.dart';
import '../../features/profile/domain/entities/wallet_transaction.dart';

class WalletTransactionService {
  static const String _storagePrefix = 'royal_wallet_tx_';

  /// Save a new transaction locally
  static Future<void> recordTransaction(WalletTransaction tx) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_storagePrefix${tx.userId}';
      final existingRaw = prefs.getStringList(key) ?? [];

      existingRaw.insert(0, jsonEncode(tx.toJson()));
      // Cap at 100 recent transactions
      if (existingRaw.length > 100) {
        existingRaw.removeRange(100, existingRaw.length);
      }
      await prefs.setStringList(key, existingRaw);
    } catch (e) {
      debugPrint('[WalletTransactionService] Error recording transaction: $e');
    }
  }

  /// Inserts a coin transaction row into live Supabase `coin_transactions`
  /// using the verified live column set (`user_id, type, amount, balance_after, description`).
  static Future<void> recordSupabaseCoinTransaction({
    required String userId,
    required String type,
    required double amount,
    required double balanceAfter,
    required String description,
  }) async {
    if (userId.isEmpty) return;
    try {
      await SupabaseConfig.client.from('coin_transactions').insert({
        'user_id': userId,
        'type': type,
        'amount': amount.round(),
        'balance_after': balanceAfter.round(),
        'description': description,
      });
    } catch (e) {
      debugPrint('[WalletTransactionService] coin_transactions insert note ($type): $e');
    }
  }

  /// Records a coin charge (e.g., 1v1 Call, Paid Text Message, Gift Platform Fee)
  /// directly into Supabase `coin_transactions` and `system_messages` (`admin_revenue`)
  /// so the Admin Dashboard reflects real-time revenue collected from users.
  static Future<void> recordAdminCoinCharge({
    required String payerUserId,
    required String sourceType, // 'call_charge' | 'chat_charge' | 'gift_fee'
    required double coinsCharged,
    required double callerBalanceAfter,
    required String description,
    String referenceId = '',
  }) async {
    if (coinsCharged <= 0) return;

    await recordTransaction(
      WalletTransaction(
        id: 'ADM-${DateTime.now().millisecondsSinceEpoch}',
        userId: payerUserId,
        type: sourceType,
        title: description,
        amount: coinsCharged,
        currency: 'coin',
        status: 'Completed',
        gateway: 'Platform Fee -> Admin',
        createdAt: DateTime.now(),
      ),
    );

    await recordSupabaseCoinTransaction(
      userId: payerUserId,
      type: sourceType,
      amount: coinsCharged,
      balanceAfter: callerBalanceAfter,
      description: 'Admin Revenue: $description${referenceId.isNotEmpty ? " [$referenceId]" : ""}',
    );

    try {
      await SupabaseConfig.client.from('system_messages').insert({
        'title': sourceType,
        'type': 'admin_revenue',
        'content': jsonEncode({
          'payer_user_id': payerUserId,
          'coins_earned': coinsCharged,
          'source': sourceType,
          'reference_id': referenceId,
          'description': description,
          'recorded_at': DateTime.now().toIso8601String(),
        }),
        'is_read': true,
      });
    } catch (e) {
      debugPrint('[AdminRevenue] system_messages insert note: $e');
    }
  }

  /// Retrieve all transactions, combining local records with live Supabase withdrawals
  static Future<List<WalletTransaction>> getTransactions(String userId) async {
    final List<WalletTransaction> allTx = [];

    // 1. Fetch live withdrawals from Supabase for this user
    try {
      final res = await SupabaseConfig.client
          .from('withdrawals')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      for (final item in res) {
        final amt = (item['amount'] as num?)?.toDouble() ?? 0.0;
        final gems = (item['gems'] as num?)?.toDouble() ?? (amt * CurrencyConstants.diamondsPerUsd);
        final status = item['status']?.toString() ?? 'Pending';
        final gateway = item['gateway']?.toString() ?? 'bKash';
        final createdAt = item['created_at'] != null
            ? DateTime.tryParse(item['created_at'].toString()) ?? DateTime.now()
            : DateTime.now();

        allTx.add(
          WalletTransaction(
            id: item['id']?.toString() ?? 'WD-${DateTime.now().millisecondsSinceEpoch}',
            userId: userId,
            type: 'withdrawal',
            title: 'Withdrawal to $gateway',
            amount: gems,
            currency: 'gem',
            status: status,
            gateway: gateway,
            createdAt: createdAt,
          ),
        );
      }
    } catch (e) {
      debugPrint('[WalletTransactionService] Supabase withdrawals fetch error: $e');
    }

    // 1b. Fetch live coin_transactions from Supabase for this user
    try {
      final coinRows = await SupabaseConfig.client
          .from('coin_transactions')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(50);

      for (final row in coinRows) {
        final rawType = row['type']?.toString() ?? 'recharge';
        final amt = (row['amount'] as num?)?.toDouble() ?? 0.0;
        final desc = row['description']?.toString() ?? '';
        final createdAt = row['created_at'] != null
            ? DateTime.tryParse(row['created_at'].toString()) ?? DateTime.now()
            : DateTime.now();

        allTx.add(
          WalletTransaction(
            id: row['id']?.toString() ?? 'CT-${createdAt.millisecondsSinceEpoch}',
            userId: userId,
            type: rawType,
            title: desc.isNotEmpty ? desc : 'Coin Activity ($rawType)',
            amount: amt.abs(),
            currency: 'coin',
            status: 'Completed',
            gateway: 'Supabase Ledger',
            createdAt: createdAt,
          ),
        );
      }
    } catch (e) {
      debugPrint('[WalletTransactionService] Supabase coin_transactions fetch error: $e');
    }

    // 2. Fetch local records (recharges, conversions, gifts, daily rewards)
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_storagePrefix$userId';
      final rawList = prefs.getStringList(key) ?? [];

      for (final raw in rawList) {
        try {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final tx = WalletTransaction.fromJson(map);
          final duplicateRemote = allTx.any((e) =>
              e.id == tx.id ||
              (e.type == tx.type &&
                  (e.amount - tx.amount).abs() < 0.01 &&
                  e.createdAt.difference(tx.createdAt).inSeconds.abs() < 15));
          if (!duplicateRemote) {
            allTx.add(tx);
          }
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('[WalletTransactionService] Local transactions fetch error: $e');
    }

    // 3. Sort chronologically descending
    allTx.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return allTx;
  }
}
