import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/api_config.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/r2_config.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/services/wallet_transaction_service.dart';
import '../../../profile/domain/entities/wallet_transaction.dart';
import '../../domain/entities/bucket_game_item.dart';
import '../../domain/entities/games_control_config.dart';
import '../../domain/entities/rewarded_ad_item.dart';
import '../../domain/repositories/bucket_game_repository.dart';

/// Supabase + Admin Ads API + WalletTransactionService implementation of [BucketGameRepository].
class BucketGameRepositoryImpl implements BucketGameRepository {
  RealtimeChannel? _groupChannel;

  static const RewardedAdsConfig _fallbackConfig = RewardedAdsConfig(
    adsEnabled: true,
    activeAds: [
      RewardedAdItem(
        id: 'ad_admob_1',
        title: 'Google AdMob Rewarded Video',
        network: 'Google AdMob',
        description: 'Watch this short sponsored video to earn free game coins.',
        imageUrl: '${R2Config.publicDevUrl}/games/bucket_spin_cauldron_8.jpg',
        targetUrl: 'https://admob.google.com',
        rewardCoins: 500,
        durationSeconds: 5,
        isEnabled: true,
      ),
    ],
  );

  @override
  Future<void> updateUserCoinBalance({
    required String userId,
    required double newBalance,
  }) async {
    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'coin_balance': newBalance})
          .eq('id', userId);
    } catch (e) {
      debugPrint('[BucketGameRepo] updateUserCoinBalance error: $e');
    }
  }

  @override
  Future<void> recordGameWinTransaction({
    required String userId,
    required String title,
    required int winCoins,
    required String gateway,
  }) async {
    try {
      final tx = WalletTransaction(
        id: 'BGW-${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        type: 'conversion',
        title: title,
        amount: winCoins.toDouble(),
        currency: 'coin',
        status: 'Completed',
        gateway: gateway,
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);
      await SupabaseConfig.client.from('game_bets').insert({
        'user_id': userId,
        'game_id': gateway.toLowerCase().contains('color')
            ? 'game_color_3'
            : (gateway.toLowerCase().contains('7') ? 'game_7up_7down' : 'game_bucket_8'),
        'user_name': AuthSessionManager.currentUserName ?? 'Player',
        'bet_choice': title,
        'bet_amount': winCoins,
        'win_amount': winCoins,
        'is_winner': true,
        'is_settled': true,
      });
      final latestProfile = await SupabaseConfig.client
          .from('profiles')
          .select('coin_balance')
          .eq('id', userId)
          .maybeSingle();
      final balAfter = (latestProfile?['coin_balance'] as num?)?.toDouble() ?? winCoins.toDouble();
      await WalletTransactionService.recordSupabaseCoinTransaction(
        userId: userId,
        type: 'game_win',
        amount: winCoins.toDouble(),
        balanceAfter: balAfter,
        description: title,
      );
    } catch (e) {
      debugPrint('[BucketGameRepo] recordGameWinTransaction error: $e');
    }
  }

  Future<dynamic> _fetchFirstAvailableJson(String apiPath) async {
    final cacheBust = DateTime.now().millisecondsSinceEpoch;
    final endpoints = ApiConfig.resolveApiEndpoints(apiPath, query: 't=$cacheBust');

    for (final uri in endpoints) {
      try {
        final response = await http
            .get(uri, headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 3));

        if (response.statusCode == 200) {
          return jsonDecode(response.body);
        }
      } catch (_) {
        // Try next endpoint
      }
    }
    return null;
  }

  @override
  Future<RewardedAdsConfig> fetchActiveRewardedAds() async {
    final json = await _fetchFirstAvailableJson('/api/ads-config');
    final parsed = _parseConfigJson(json);
    if (parsed != null) return parsed;

    try {
      final tableAds = await SupabaseConfig.client
          .from('ads_configs')
          .select();
      if (tableAds.isNotEmpty) {
        final enabledRows = (tableAds as List<dynamic>)
            .where((row) => row is Map && row['is_enabled'] == true)
            .toList();
        if (enabledRows.isEmpty) {
          return const RewardedAdsConfig(adsEnabled: false, activeAds: []);
        }
        final items = enabledRows.map((row) {
          final m = Map<String, dynamic>.from(row as Map);
          return RewardedAdItem(
            id: m['id']?.toString() ?? 'ad_${m.hashCode}',
            title: m['title']?.toString() ?? 'Sponsored Ad',
            network: m['network']?.toString() ?? 'AdMob',
            description: m['description']?.toString() ?? '',
            imageUrl: (m['image_url']?.toString().isNotEmpty ?? false)
                ? m['image_url'].toString()
                : '${R2Config.publicDevUrl}/games/bucket_spin_cauldron_8.jpg',
            targetUrl: m['target_url']?.toString() ?? 'https://admob.google.com',
            rewardCoins: (m['reward_coins'] as num?)?.toInt() ?? 500,
            durationSeconds: (m['duration_seconds'] as num?)?.toInt() ?? 5,
            isEnabled: m['is_enabled'] as bool? ?? true,
          );
        }).toList();
        return RewardedAdsConfig(adsEnabled: true, activeAds: items);
      }
    } catch (e) {
      debugPrint('[BucketGameRepo] Supabase ads_configs query note: $e');
    }

    try {
      final row = await SupabaseConfig.client
          .from('system_messages')
          .select('content')
          .eq('type', 'rewarded_ad_config')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (row != null && row['content'] != null) {
        final remoteParsed = _parseConfigJson(jsonDecode(row['content'].toString()));
        if (remoteParsed != null) return remoteParsed;
      }
    } catch (e) {
      debugPrint('[BucketGameRepo] Supabase ads config fallback error: $e');
    }

    return _fallbackConfig;
  }

  @override
  Future<GamesControlConfig> fetchGamesControlConfig() async {
    final json = await _fetchFirstAvailableJson('/api/games-config');
    if (json is Map<String, dynamic>) {
      return GamesControlConfig.fromJson(json);
    }

    try {
      final tableRows = await SupabaseConfig.client.from('game_configs').select();
      if ((tableRows as List).isNotEmpty) {
        final gamesList = tableRows.map((row) {
          final r = Map<String, dynamic>.from(row);
          return {
            'id': r['id'],
            'name': r['name'],
            'description': r['description'],
            'isActive': r['is_active'] ?? true,
            'minBet': r['min_bet'] ?? 100,
            'maxBet': r['max_bet'] ?? 10000,
            'rtp': (r['rtp'] as num?)?.toDouble() ?? 95.0,
            'roundSeconds': r['round_seconds'] ?? 35,
            'betLockSeconds': r['bet_lock_seconds'] ?? 30,
            'multipliers': r['multipliers'] ?? const {},
          };
        }).toList();
        return GamesControlConfig.fromJson({
          'emergencyLockdown': false,
          'games': gamesList,
        });
      }
    } catch (e) {
      debugPrint('[BucketGameRepo] Supabase game_configs query note: $e');
    }

    try {
      final row = await SupabaseConfig.client
          .from('system_messages')
          .select('content')
          .eq('type', 'games_control_config')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (row != null && row['content'] != null) {
        final decoded = jsonDecode(row['content'].toString());
        if (decoded is Map<String, dynamic>) {
          return GamesControlConfig.fromJson(decoded);
        }
      }
    } catch (e) {
      debugPrint('[BucketGameRepo] Supabase games config fallback error: $e');
    }

    return GamesControlConfig.defaults;
  }

  RewardedAdsConfig? _parseConfigJson(dynamic data) {
    if (data is! Map<String, dynamic>) return null;
    final adsEnabled = data['adsEnabled'] as bool? ?? true;
    final rawList = data['rewardedAds'];
    if (rawList is! List) return null;

    final allAds = rawList
        .whereType<Map<String, dynamic>>()
        .map(RewardedAdItem.fromJson)
        .toList();

    final enabledAds = adsEnabled
        ? allAds.where((ad) => ad.isEnabled).toList()
        : <RewardedAdItem>[];

    return RewardedAdsConfig(
      adsEnabled: adsEnabled,
      activeAds: enabledAds,
    );
  }

  @override
  Future<void> recordAdRewardTransaction({
    required String userId,
    required RewardedAdItem ad,
  }) async {
    try {
      final tx = WalletTransaction(
        id: 'ADR-${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        type: 'conversion',
        title: 'Watched Ad Reward (${ad.network})',
        amount: ad.rewardCoins.toDouble(),
        currency: 'coin',
        status: 'Completed',
        gateway: 'Rewarded Ad',
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);
    } catch (e) {
      debugPrint('[BucketGameRepo] recordAdRewardTransaction error: $e');
    }
  }

  @override
  void subscribeToGroupRoom({
    required String channelName,
    required void Function(GroupBetRecord record, int round) onRemoteBetReceived,
  }) {
    unsubscribeGroupRoom();
    try {
      _groupChannel = SupabaseConfig.client
          .channel(channelName)
          .onBroadcast(
            event: 'group_bet',
            callback: (payload) {
              final senderId = payload['userId']?.toString() ?? '';
              final myId = AuthSessionManager.currentUserId ?? 'local_guest';
              if (senderId == myId) return;

              final round = (payload['round'] as num?)?.toInt() ?? 0;
              final itemId = payload['itemId']?.toString() ?? '';
              final amount = (payload['amount'] as num?)?.toInt() ?? 0;
              final userName = payload['userName']?.toString() ?? 'Player';
              if (itemId.isEmpty || amount <= 0) return;

              onRemoteBetReceived(
                GroupBetRecord(
                  userId: senderId,
                  userName: userName,
                  itemId: itemId,
                  amount: amount,
                  isSelf: false,
                ),
                round,
              );
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[BucketGameRepo] subscribeToGroupRoom error: $e');
    }
  }

  @override
  Future<void> broadcastGroupBet({
    required String channelName,
    required GroupBetRecord bet,
    required int round,
  }) async {
    if (_groupChannel == null) return;
    try {
      await _groupChannel!.sendBroadcastMessage(
        event: 'group_bet',
        payload: {
          'userId': bet.userId,
          'userName': bet.userName,
          'itemId': bet.itemId,
          'amount': bet.amount,
          'round': round,
        },
      );
    } catch (e) {
      debugPrint('[BucketGameRepo] broadcastGroupBet error: $e');
    }
  }

  @override
  Future<void> unsubscribeGroupRoom() async {
    try {
      await _groupChannel?.unsubscribe();
      _groupChannel = null;
    } catch (e) {
      debugPrint('[BucketGameRepo] unsubscribeGroupRoom error: $e');
    }
  }
}
