import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/services/meta_tracking_service.dart';
import '../../../../core/services/wallet_transaction_service.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/entities/wallet_transaction.dart';
import 'profile_event.dart';
import 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  RealtimeChannel? _profileChannel;
  RealtimeChannel? _withdrawalsChannel;

  ProfileBloc() : super(_createInitialState()) {
    on<LoadUserProfileEvent>(_onLoadUserProfile);
    on<LoadTransactionsEvent>(_onLoadTransactions);
    on<RechargeCoinsEvent>(_onRechargeCoins);
    on<WithdrawGemsEvent>(_onWithdrawGems);
    on<ConvertGemsToCoinsEvent>(_onConvertGemsToCoins);
    on<ConvertCoinsToGemsEvent>(_onConvertCoinsToGems);
    on<ClaimDailyRewardEvent>(_onClaimDailyReward);
    on<ProfileBalancesUpdatedFromRealtimeEvent>(_onProfileBalancesUpdatedFromRealtime);
    on<UpdateProfileDetailsEvent>(_onUpdateProfileDetails);
    on<SignOutEvent>(_onSignOut);
    on<DeductCoinsEvent>(_onDeductCoins);
    on<CreditGemsEvent>(_onCreditGems);

    // Initial dynamic fetch from Supabase
    add(LoadUserProfileEvent());
  }

  @override
  Future<void> close() {
    _profileChannel?.unsubscribe();
    _withdrawalsChannel?.unsubscribe();
    return super.close();
  }

  Future<void> _onLoadUserProfile(
    LoadUserProfileEvent event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      final currentUserId = AuthSessionManager.currentUserId;
      if (currentUserId == null || currentUserId.isEmpty) {
        return;
      }

      final user = SupabaseConfig.client.auth.currentUser;
      final defaultName = AuthSessionManager.currentUserName ??
          user?.userMetadata?['full_name'] as String? ??
          user?.userMetadata?['name'] as String? ??
          user?.email?.split('@').first ??
          'RoyalUser';
      final defaultAvatar = AuthSessionManager.currentUserAvatar ??
          user?.userMetadata?['avatar_url'] as String? ?? '';

      // 1. Fetch Profile from Supabase
      var profileRes = await SupabaseConfig.client
          .from('profiles')
          .select()
          .eq('id', currentUserId)
          .maybeSingle();

      // If profile doesn't exist yet, insert a dynamic new profile with 1-time 2,000-coin bonus
      if (profileRes == null) {
        final bonusClaimed = await AuthSessionManager.claimOneTimeSignupBonus(currentUserId);
        final double welcomeCoins = bonusClaimed ? 2000.0 : 0.0;

        await SupabaseConfig.client.from('profiles').insert({
          'id': currentUserId,
          'nickname': defaultName,
          'avatar_url': defaultAvatar,
          'country': AuthSessionManager.currentUserCountry ?? 'Bangladesh',
          'country_flag': AuthSessionManager.currentUserCountryFlag ?? '🇧🇩',
          'gender': AuthSessionManager.currentUserGender ?? '♂ 20',
          'age': AuthSessionManager.currentUserAge ?? 20,
          'bio': AuthSessionManager.currentUserBio ?? '',
          'level': 1,
          'is_vip': false,
          'coin_balance': welcomeCoins,
          'gem_balance': 0,
          'friends_count': 0,
          'following_count': 0,
          'fans_count': 0,
          'visitors_count': 0,
          'is_online': true,
        });

        await AuthSessionManager.markDeviceRegistered(
          userId: currentUserId,
          authMethod: 'auto_profile',
          hint: defaultName,
        );

        profileRes = await SupabaseConfig.client
            .from('profiles')
            .select()
            .eq('id', currentUserId)
            .maybeSingle();
      }

      UserProfile currentProfile = state.profile;
      if (profileRes != null) {
        final country = profileRes['country'] as String? ?? AuthSessionManager.currentUserCountry ?? 'Bangladesh';
        final countryFlag = profileRes['country_flag'] as String? ?? _flagForCountry(country);
        final bio = profileRes['bio'] as String? ?? AuthSessionManager.currentUserBio ?? '';
        String language = AuthSessionManager.currentUserLanguage ?? 'English';
        try {
          final langRes = await SupabaseConfig.client
              .from('system_messages')
              .select('content')
              .eq('type', 'user_language')
              .eq('title', currentUserId)
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle();
          final remoteLang = langRes?['content']?.toString().trim();
          if (remoteLang != null && remoteLang.isNotEmpty) {
            language = remoteLang;
            if (AuthSessionManager.currentUserLanguage != language) {
              await AuthSessionManager.saveProfileDetails(language: language);
            }
          }
        } catch (e) {
          debugPrint('[ProfileBloc] Fetch user_language note: $e');
        }

        currentProfile = UserProfile(
          userId: profileRes['id'] as String? ?? currentUserId,
          nickname: profileRes['nickname'] as String? ?? defaultName,
          avatarUrl: profileRes['avatar_url'] as String? ?? defaultAvatar,
          country: country,
          countryFlag: countryFlag,
          language: language,
          bio: bio,
          gender: profileRes['gender'] as String? ?? AuthSessionManager.currentUserGender ?? '♂ 20',
          age: (profileRes['age'] as num?)?.toInt() ?? AuthSessionManager.currentUserAge ?? 20,
          level: (profileRes['level'] as num?)?.toInt() ?? 1,
          isVip: profileRes['is_vip'] as bool? ?? false,
          friendsCount: (profileRes['friends_count'] as num?)?.toInt() ?? 0,
          followingCount: (profileRes['following_count'] as num?)?.toInt() ?? 0,
          fansCount: (profileRes['fans_count'] as num?)?.toInt() ?? 0,
          visitorsCount: (profileRes['visitors_count'] as num?)?.toInt() ?? 0,
          gemBalance: (profileRes['gem_balance'] as num?)?.toDouble() ?? 0.0,
          coinBalance: (profileRes['coin_balance'] as num?)?.toDouble() ?? 0.0,
        );
      }

      // 2. Fetch latest withdrawal ticker text from Supabase withdrawals table
      String ticker = 'Welcome to Royal Chat Live';
      final withdrawalRes = await SupabaseConfig.client
          .from('withdrawals')
          .select()
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (withdrawalRes != null) {
        final u = withdrawalRes['user_name'] ?? 'User';
        final amt = withdrawalRes['amount'] ?? '10.0';
        ticker = '$u withdrew \$$amt';
      }

      emit(state.copyWith(profile: currentProfile, recentWithdrawalText: ticker));

      // 3. Subscribe to Realtime Supabase updates on user's profile
      _subscribeToRealtime(currentUserId);

      // 4. Load wallet transactions
      add(LoadTransactionsEvent());
    } catch (e) {
      debugPrint('[ProfileBloc] Supabase fetch error: $e');
    }
  }

  void _subscribeToRealtime(String userId) {
    if (_profileChannel != null) return;

    try {
      _profileChannel = SupabaseConfig.client
          .channel('public:profiles:$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'profiles',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: userId,
            ),
            callback: (payload) {
              final newRecord = payload.newRecord;
              if (newRecord.isNotEmpty) {
                final coins = (newRecord['coin_balance'] as num?)?.toDouble();
                final gems = (newRecord['gem_balance'] as num?)?.toDouble();
                add(ProfileBalancesUpdatedFromRealtimeEvent(
                  coinBalance: coins,
                  gemBalance: gems,
                ));
              }
            },
          )
          .subscribe();

      _withdrawalsChannel = SupabaseConfig.client
          .channel('public:withdrawals:$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'withdrawals',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) {
              add(LoadTransactionsEvent());
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[ProfileBloc] Realtime subscription error: $e');
    }
  }

  Future<void> _onLoadTransactions(
    LoadTransactionsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final userId = state.profile.userId;
    if (userId.isEmpty) return;

    try {
      final txList = await WalletTransactionService.getTransactions(userId);
      emit(state.copyWith(transactions: txList));
    } catch (e) {
      debugPrint('[ProfileBloc] Load transactions error: $e');
    }
  }

  Future<void> _onRechargeCoins(
    RechargeCoinsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final newBalance = state.profile.coinBalance + event.amount;
    final updatedProfile = _cloneProfileWith(coinBalance: newBalance);
    emit(state.copyWith(profile: updatedProfile));

    try {
      await SupabaseConfig.client.from('profiles').update({
        'coin_balance': newBalance,
      }).eq('id', state.profile.userId);

      // Record transaction
      final tx = WalletTransaction(
        id: 'TX-${DateTime.now().millisecondsSinceEpoch}',
        userId: state.profile.userId,
        type: 'recharge',
        title: event.packageTitle,
        amount: event.amount,
        currency: 'coin',
        status: 'Completed',
        gateway: event.gateway,
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);
      await WalletTransactionService.recordSupabaseCoinTransaction(
        userId: state.profile.userId,
        type: 'recharge',
        amount: event.amount,
        balanceAfter: newBalance,
        description: '${event.packageTitle} (${event.gateway})',
      );
      // Fire deduplicated Meta Conversions API Purchase event
      MetaTrackingService.trackPurchase(
        userId: state.profile.userId,
        packageTitle: event.packageTitle,
        coinsAmount: event.amount,
        gateway: event.gateway,
      );
      add(LoadTransactionsEvent());
    } catch (e) {
      debugPrint('[ProfileBloc] Recharge error: $e');
    }
  }

  Future<void> _onWithdrawGems(
    WithdrawGemsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    if (!AuthSessionManager.isAccountVerified) {
      debugPrint('[ProfileBloc] Withdrawal rejected: Account verification is required');
      return;
    }

    // Minimum threshold: 50,000 Diamonds ($5.00 USD)
    if (event.gems < CurrencyConstants.minWithdrawalDiamonds) {
      debugPrint('[ProfileBloc] Withdrawal rejected: Minimum is 50,000 Diamonds (\$5.00 USD)');
      return;
    }

    if (state.profile.gemBalance >= event.gems) {
      final newGems = state.profile.gemBalance - event.gems;
      final updatedProfile = _cloneProfileWith(gemBalance: newGems);
      emit(state.copyWith(profile: updatedProfile));

      try {
        await SupabaseConfig.client.from('profiles').update({
          'gem_balance': newGems,
        }).eq('id', state.profile.userId);

        final withdrawalId = 'WD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
        final nameInfo = event.accountName.trim().isNotEmpty ? ' [Name: ${event.accountName.trim()}]' : '';
        final fullAccount = '${event.accountNumber.trim()}$nameInfo';
        final gatewayInfo = event.gateway.trim();

        await SupabaseConfig.client.from('withdrawals').insert({
          'id': withdrawalId,
          'user_id': state.profile.userId,
          'user_name': state.profile.nickname,
          'user_avatar': state.profile.avatarUrl,
          'gateway': gatewayInfo,
          'account_number': fullAccount,
          'amount': CurrencyConstants.diamondsToUsd(event.gems),
          'gems': event.gems.toInt(),
          'status': 'Pending',
        });

        final tx = WalletTransaction(
          id: withdrawalId,
          userId: state.profile.userId,
          type: 'withdrawal',
          title: 'Withdrawal to $gatewayInfo ($fullAccount)',
          amount: event.gems,
          currency: 'gem',
          status: 'Pending',
          gateway: event.gateway,
          createdAt: DateTime.now(),
        );
        await WalletTransactionService.recordTransaction(tx);
        add(LoadTransactionsEvent());
      } catch (e) {
        debugPrint('[ProfileBloc] Withdrawal error: $e');
      }
    }
  }

  Future<void> _onConvertGemsToCoins(
    ConvertGemsToCoinsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.profile.gemBalance >= event.gems) {
      final newGems = state.profile.gemBalance - event.gems;
      final newCoins = state.profile.coinBalance + event.coins;
      final updatedProfile = _cloneProfileWith(
        gemBalance: newGems,
        coinBalance: newCoins,
      );
      emit(state.copyWith(profile: updatedProfile));

      try {
        await SupabaseConfig.client.from('profiles').update({
          'gem_balance': newGems,
          'coin_balance': newCoins,
        }).eq('id', state.profile.userId);

        final tx = WalletTransaction(
          id: 'EX-${DateTime.now().millisecondsSinceEpoch}',
          userId: state.profile.userId,
          type: 'conversion',
          title: 'Exchange ${event.gems.toInt()} 💎 to Coins',
          amount: event.coins,
          currency: 'coin',
          status: 'Completed',
          gateway: 'Diamond Converter',
          createdAt: DateTime.now(),
        );
        await WalletTransactionService.recordTransaction(tx);
        await WalletTransactionService.recordSupabaseCoinTransaction(
          userId: state.profile.userId,
          type: 'conversion',
          amount: event.coins,
          balanceAfter: newCoins,
          description: 'Converted ${event.gems.toInt()} Diamonds to Coins',
        );
        add(LoadTransactionsEvent());
      } catch (e) {
        debugPrint('[ProfileBloc] Conversion error: $e');
      }
    }
  }

  Future<void> _onConvertCoinsToGems(
    ConvertCoinsToGemsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.profile.coinBalance >= event.coins && event.coins > 0) {
      final newCoins = state.profile.coinBalance - event.coins;
      final newGems = state.profile.gemBalance + event.gems;
      final updatedProfile = _cloneProfileWith(
        coinBalance: newCoins,
        gemBalance: newGems,
      );
      emit(state.copyWith(profile: updatedProfile));

      try {
        await SupabaseConfig.client.from('profiles').update({
          'coin_balance': newCoins,
          'gem_balance': newGems,
        }).eq('id', state.profile.userId);

        final tx = WalletTransaction(
          id: 'EX-${DateTime.now().millisecondsSinceEpoch}',
          userId: state.profile.userId,
          type: 'conversion',
          title: 'Exchange ${event.coins.toInt()} Coins to ${event.gems.toInt()} Diamonds',
          amount: event.gems,
          currency: 'gem',
          status: 'Completed',
          gateway: 'Coin Converter',
          createdAt: DateTime.now(),
        );
        await WalletTransactionService.recordTransaction(tx);
        await WalletTransactionService.recordSupabaseCoinTransaction(
          userId: state.profile.userId,
          type: 'conversion',
          amount: -event.coins,
          balanceAfter: newCoins,
          description: 'Converted ${event.coins.toInt()} Coins to ${event.gems.toInt()} Diamonds',
        );
        add(LoadTransactionsEvent());
      } catch (e) {
        debugPrint('[ProfileBloc] Coin-to-Diamond conversion error: $e');
      }
    }
  }

  Future<void> _onClaimDailyReward(
    ClaimDailyRewardEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final newCoins = state.profile.coinBalance + event.rewardCoins;
    final updatedProfile = _cloneProfileWith(coinBalance: newCoins);
    emit(state.copyWith(profile: updatedProfile));

    try {
      if (!event.alreadyCreditedOnServer) {
        await SupabaseConfig.client.from('profiles').update({
          'coin_balance': newCoins,
        }).eq('id', state.profile.userId);

        await WalletTransactionService.recordSupabaseCoinTransaction(
          userId: state.profile.userId,
          type: 'daily_reward',
          amount: event.rewardCoins,
          balanceAfter: newCoins,
          description: 'Day ${event.dayNumber} Reward',
        );
      } else {
        add(LoadUserProfileEvent());
      }

      final tx = WalletTransaction(
        id: 'RW-${DateTime.now().millisecondsSinceEpoch}',
        userId: state.profile.userId,
        type: 'daily_reward',
        title: 'Day ${event.dayNumber} Sign-in Reward',
        amount: event.rewardCoins,
        currency: 'coin',
        status: 'Completed',
        gateway: 'Daily Task',
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);
      add(LoadTransactionsEvent());
    } catch (e) {
      debugPrint('[ProfileBloc] Daily reward error: $e');
    }
  }

  void _onProfileBalancesUpdatedFromRealtime(
    ProfileBalancesUpdatedFromRealtimeEvent event,
    Emitter<ProfileState> emit,
  ) {
    if (event.coinBalance == null && event.gemBalance == null) return;
    final updatedProfile = _cloneProfileWith(
      coinBalance: event.coinBalance ?? state.profile.coinBalance,
      gemBalance: event.gemBalance ?? state.profile.gemBalance,
    );
    emit(state.copyWith(profile: updatedProfile));
  }

  Future<void> _onUpdateProfileDetails(
    UpdateProfileDetailsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final newCountry = event.country ?? state.profile.country;
    final newFlag = event.countryFlag ?? (event.country != null ? _flagForCountry(newCountry) : state.profile.countryFlag);
    final newLanguage = event.language ?? state.profile.language;
    final newBio = event.bio ?? state.profile.bio;
    final newNickname = event.nickname ?? state.profile.nickname;
    final newAvatar = event.avatarUrl ?? state.profile.avatarUrl;
    final newGender = event.gender ?? state.profile.gender;
    final newAge = event.age ?? state.profile.age;

    final updatedProfile = UserProfile(
      userId: state.profile.userId,
      nickname: newNickname,
      avatarUrl: newAvatar,
      country: newCountry,
      countryFlag: newFlag,
      language: newLanguage,
      bio: newBio,
      gender: newGender,
      age: newAge,
      level: state.profile.level,
      isVip: state.profile.isVip,
      friendsCount: state.profile.friendsCount,
      followingCount: state.profile.followingCount,
      fansCount: state.profile.fansCount,
      visitorsCount: state.profile.visitorsCount,
      gemBalance: state.profile.gemBalance,
      coinBalance: state.profile.coinBalance,
    );

    emit(state.copyWith(profile: updatedProfile));

    // Save locally to session
    await AuthSessionManager.saveProfileDetails(
      name: newNickname,
      avatarUrl: newAvatar,
      country: newCountry,
      countryFlag: newFlag,
      language: newLanguage,
      bio: newBio,
      gender: newGender,
      age: newAge,
    );

    // Save to remote Supabase
    try {
      final updates = <String, dynamic>{};
      if (event.nickname != null) updates['nickname'] = event.nickname;
      if (event.avatarUrl != null) updates['avatar_url'] = event.avatarUrl;
      if (event.country != null) updates['country'] = event.country;
      if (newFlag.isNotEmpty) updates['country_flag'] = newFlag;
      if (event.gender != null) updates['gender'] = event.gender;
      if (event.age != null) updates['age'] = event.age;
      if (event.bio != null) updates['bio'] = event.bio;

      if (updates.isNotEmpty) {
        await SupabaseConfig.client
            .from('profiles')
            .update(updates)
            .eq('id', state.profile.userId);
      }
    } catch (e) {
      debugPrint('[ProfileBloc] Supabase update profile error: $e');
    }

    if (event.language != null && event.language!.isNotEmpty) {
      final uid = state.profile.userId.isNotEmpty
          ? state.profile.userId
          : (AuthSessionManager.currentUserId ?? '');
      if (uid.isNotEmpty) {
        try {
          await SupabaseConfig.client.from('system_messages').insert({
            'type': 'user_language',
            'title': uid,
            'content': newLanguage,
            'is_read': true,
          });
        } catch (e) {
          debugPrint('[ProfileBloc] Supabase save user_language error: $e');
        }
      }
    }
  }

  Future<void> _onSignOut(
    SignOutEvent event,
    Emitter<ProfileState> emit,
  ) async {
    _profileChannel?.unsubscribe();
    _withdrawalsChannel?.unsubscribe();
    _profileChannel = null;
    _withdrawalsChannel = null;
    await AuthSessionManager.signOut();
    emit(_createInitialState());
  }

  Future<void> _onDeductCoins(
    DeductCoinsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    if (event.amount <= 0 || state.profile.coinBalance < event.amount) return;
    final newCoins = (state.profile.coinBalance - event.amount).clamp(0.0, double.infinity);
    emit(state.copyWith(profile: _cloneProfileWith(coinBalance: newCoins)));

    final uid = state.profile.userId;
    if (uid.isNotEmpty) {
      try {
        await SupabaseConfig.client
            .from('profiles')
            .update({'coin_balance': newCoins})
            .eq('id', uid);
      } catch (e) {
        debugPrint('[ProfileBloc] Deduct coins Supabase error: $e');
      }

      await WalletTransactionService.recordAdminCoinCharge(
        payerUserId: uid,
        sourceType: event.sourceType,
        coinsCharged: event.amount,
        callerBalanceAfter: newCoins,
        description: event.description,
        referenceId: event.referenceId,
      );
      add(LoadTransactionsEvent());
    }
  }

  Future<void> _onCreditGems(
    CreditGemsEvent event,
    Emitter<ProfileState> emit,
  ) async {
    if (event.amount <= 0) return;
    final newGems = state.profile.gemBalance + event.amount;
    emit(state.copyWith(profile: _cloneProfileWith(gemBalance: newGems)));

    final uid = state.profile.userId;
    if (uid.isNotEmpty) {
      if (!event.alreadyCreditedOnServer) {
        try {
          await SupabaseConfig.client
              .from('profiles')
              .update({'gem_balance': newGems})
              .eq('id', uid);
        } catch (e) {
          debugPrint('[ProfileBloc] Credit gems Supabase error: $e');
        }
      } else {
        add(LoadUserProfileEvent());
      }
      await WalletTransactionService.recordTransaction(
        WalletTransaction(
          id: 'GEM-${DateTime.now().millisecondsSinceEpoch}',
          userId: uid,
          type: 'daily_reward',
          title: event.description,
          amount: event.amount,
          currency: 'gem',
          status: 'Completed',
          gateway: 'Task Chest Reward',
          createdAt: DateTime.now(),
        ),
      );
      add(LoadTransactionsEvent());
    }
  }

  UserProfile _cloneProfileWith({
    double? coinBalance,
    double? gemBalance,
  }) {
    return UserProfile(
      userId: state.profile.userId,
      nickname: state.profile.nickname,
      avatarUrl: state.profile.avatarUrl,
      country: state.profile.country,
      countryFlag: state.profile.countryFlag,
      language: state.profile.language,
      bio: state.profile.bio,
      gender: state.profile.gender,
      age: state.profile.age,
      level: state.profile.level,
      isVip: state.profile.isVip,
      friendsCount: state.profile.friendsCount,
      followingCount: state.profile.followingCount,
      fansCount: state.profile.fansCount,
      visitorsCount: state.profile.visitorsCount,
      gemBalance: gemBalance ?? state.profile.gemBalance,
      coinBalance: coinBalance ?? state.profile.coinBalance,
    );
  }

  static ProfileState _createInitialState() {
    final activeId = AuthSessionManager.currentUserId ?? '';
    final activeName = AuthSessionManager.currentUserName;
    final activeAvatar = AuthSessionManager.currentUserAvatar ?? '';
    final country = AuthSessionManager.currentUserCountry ?? 'Bangladesh';
    final flag = AuthSessionManager.currentUserCountryFlag ?? _flagForCountry(country);
    final lang = AuthSessionManager.currentUserLanguage ?? 'English';
    final bio = AuthSessionManager.currentUserBio ?? '';
    final gender = AuthSessionManager.currentUserGender ?? '♂ 20';
    final age = AuthSessionManager.currentUserAge ?? 20;

    final profile = UserProfile(
      userId: activeId,
      nickname: (activeName != null && activeName.isNotEmpty)
          ? activeName
          : (activeId.isNotEmpty ? activeId : 'Royal User'),
      avatarUrl: activeAvatar,
      country: country,
      countryFlag: flag,
      language: lang,
      bio: bio,
      gender: gender,
      age: age,
      level: 1,
      isVip: false,
      friendsCount: 0,
      followingCount: 0,
      fansCount: 0,
      visitorsCount: 0,
      gemBalance: 0.0,
      coinBalance: 2000.0,
    );
    return ProfileState(profile: profile);
  }

  static String _flagForCountry(String country) {
    switch (country.toLowerCase().trim()) {
      case 'bangladesh':
        return '🇧🇩';
      case 'india':
        return '🇮🇳';
      case 'pakistan':
        return '🇵🇰';
      case 'saudi arabia':
        return '🇸🇦';
      case 'united arab emirates':
      case 'uae':
        return '🇦🇪';
      case 'united states':
      case 'usa':
        return '🇺🇸';
      case 'united kingdom':
      case 'uk':
        return '🇬🇧';
      case 'canada':
        return '🇨🇦';
      case 'malaysia':
        return '🇲🇾';
      case 'indonesia':
        return '🇮🇩';
      case 'nepal':
        return '🇳🇵';
      case 'qatar':
        return '🇶🇦';
      case 'kuwait':
        return '🇰🇼';
      case 'oman':
        return '🇴🇲';
      case 'turkey':
        return '🇹🇷';
      case 'germany':
        return '🇩🇪';
      case 'france':
        return '🇫🇷';
      case 'italy':
        return '🇮🇹';
      case 'japan':
        return '🇯🇵';
      case 'brazil':
        return '🇧🇷';
      default:
        return '🌐';
    }
  }
}
