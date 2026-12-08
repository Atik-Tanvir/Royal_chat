import 'dart:async';
import 'package:equatable/equatable.dart';

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

class LoadUserProfileEvent extends ProfileEvent {}

class LoadTransactionsEvent extends ProfileEvent {}

class RechargeCoinsEvent extends ProfileEvent {
  final double amount;
  final String gateway;
  final String packageTitle;

  const RechargeCoinsEvent(
    this.amount, {
    this.gateway = 'Google Play',
    this.packageTitle = 'Coin Top-up',
  });

  @override
  List<Object?> get props => [amount, gateway, packageTitle];
}

class WithdrawGemsEvent extends ProfileEvent {
  final double gems;
  final String gateway;
  final String accountNumber;
  final String accountName;
  final String country;

  const WithdrawGemsEvent(
    this.gems, {
    this.gateway = 'bKash',
    this.accountNumber = '',
    this.accountName = '',
    this.country = 'BD',
  });

  @override
  List<Object?> get props => [gems, gateway, accountNumber, accountName, country];
}

class ConvertGemsToCoinsEvent extends ProfileEvent {
  final double gems;
  final double coins;

  const ConvertGemsToCoinsEvent({
    required this.gems,
    required this.coins,
  });

  @override
  List<Object?> get props => [gems, coins];
}

class ConvertCoinsToGemsEvent extends ProfileEvent {
  final double coins;
  final double gems;

  const ConvertCoinsToGemsEvent({
    required this.coins,
    required this.gems,
  });

  @override
  List<Object?> get props => [coins, gems];
}

class ClaimDailyRewardEvent extends ProfileEvent {
  final int dayNumber;
  final double rewardCoins;
  final bool alreadyCreditedOnServer;

  const ClaimDailyRewardEvent({
    required this.dayNumber,
    required this.rewardCoins,
    this.alreadyCreditedOnServer = false,
  });

  @override
  List<Object?> get props => [dayNumber, rewardCoins, alreadyCreditedOnServer];
}

class ProfileBalancesUpdatedFromRealtimeEvent extends ProfileEvent {
  final double? coinBalance;
  final double? gemBalance;

  const ProfileBalancesUpdatedFromRealtimeEvent({
    this.coinBalance,
    this.gemBalance,
  });

  @override
  List<Object?> get props => [coinBalance, gemBalance];
}

class UpdateProfileDetailsEvent extends ProfileEvent {
  final String? nickname;
  final String? avatarUrl;
  final String? country;
  final String? countryFlag;
  final String? language;
  final String? bio;
  final String? gender;
  final int? age;
  final Completer<void>? completer;

  const UpdateProfileDetailsEvent({
    this.nickname,
    this.avatarUrl,
    this.country,
    this.countryFlag,
    this.language,
    this.bio,
    this.gender,
    this.age,
    this.completer,
  });

  @override
  List<Object?> get props => [
        nickname,
        avatarUrl,
        country,
        countryFlag,
        language,
        bio,
        gender,
        age,
      ];
}

class SignOutEvent extends ProfileEvent {}

class DeductCoinsEvent extends ProfileEvent {
  final double amount;
  final String sourceType;
  final String description;
  final String referenceId;

  const DeductCoinsEvent({
    required this.amount,
    required this.sourceType,
    required this.description,
    this.referenceId = '',
  });

  @override
  List<Object?> get props => [amount, sourceType, description, referenceId];
}

class CreditGemsEvent extends ProfileEvent {
  final double amount;
  final String description;
  final bool alreadyCreditedOnServer;

  const CreditGemsEvent({
    required this.amount,
    required this.description,
    this.alreadyCreditedOnServer = false,
  });

  @override
  List<Object?> get props => [amount, description, alreadyCreditedOnServer];
}
