import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/services/livekit_audio_service.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../../../core/widgets/royal_coin_icon.dart';
import '../../domain/entities/party_room.dart';
import '../widgets/ludo_game_drawer.dart';
import '../widgets/lucky_race_game_drawer.dart';
import '../../../games/presentation/pages/bucket_prediction_game_page.dart';
import '../widgets/user_profile_popover.dart';
import '../../../leaderboard/presentation/pages/leaderboard_page.dart';
import '../../../profile/presentation/pages/coins_wallet_page.dart';
import '../../../chat/presentation/pages/conversation_page.dart';
import '../../../chat/domain/entities/chat_item.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/r2_config.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_event.dart';
import '../../../profile/presentation/bloc/profile_state.dart';
import '../../../profile/domain/entities/wallet_transaction.dart';
import '../../../../core/services/wallet_transaction_service.dart';

class LiveAudioRoomPage extends StatefulWidget {
  final PartyRoom room;
  final bool initialVideoMode;
  final String? initialGameKey;

  const LiveAudioRoomPage({
    super.key,
    required this.room,
    this.initialVideoMode = false,
    this.initialGameKey,
  });

  @override
  State<LiveAudioRoomPage> createState() => _LiveAudioRoomPageState();
}

class _LiveAudioRoomPageState extends State<LiveAudioRoomPage> with TickerProviderStateMixin {
  late AnimationController _waveController;
  late AnimationController _pulseController;
  bool _isVideoLiveMode = false;
  int _videoLiveSeconds = 0;
  Timer? _videoLiveTimer;
  int? _pendingSeatRequestIndex;
  Timer? _seatRequestTimer;
  final LiveKitAudioService _audioService = LiveKitAudioService();
  bool _isConnectingAudio = false;
  bool _isAudioConnected = false;
  int? _mySeatIndex;

  bool _isMicMuted = true;
  bool _isFollowing = false;
  bool _isSeatLocked = false;
  String? _activeGiftBanner;
  Timer? _giftBannerTimer;

  // PK Battle State
  bool _isPkBattleActive = false;
  int _pkSecondsLeft = 300;
  Timer? _pkTimer;
  int _blueScore = 450;
  int _redScore = 720;

  // Host Stage Request Approval State
  Map<String, dynamic>? _incomingSeatRequest;

  // 8 seats: Index 0 is Host, Indices 1-7 are Guests
  late List<Map<String, dynamic>> _seats;
  RealtimeChannel? _roomChannel;

  final List<Map<String, String>> _messages = [];
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();

  // Gemgala Room Gift Pot & Per-Seat Coin Counters
  late double _roomGiftPot;
  final Map<int, double> _seatGiftTotals = {};

  // Lower Split Overlay State
  int _chatTabIndex = 0; // 0 = All, 1 = Chat
  int _unreadMessagesCount = 0;
  bool _showWelcomeNotice = true;
  int _bettingCountdown = 26;
  Timer? _bettingTimer;

  String get _hostUserId {
    if (_seats.isNotEmpty) {
      final uid = _seats[0]['userId']?.toString() ?? '';
      if (uid.isNotEmpty) return uid;
    }
    return '';
  }

  bool get _isHost {
    final profile = context.read<ProfileBloc>().state.profile;
    if (_mySeatIndex == 0) return true;
    if (widget.room.hostName.toLowerCase() == profile.nickname.toLowerCase()) return true;
    if (_hostUserId.isNotEmpty && AuthSessionManager.currentUserId == _hostUserId) return true;
    return false;
  }

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _seats = [
      {
        'index': 0,
        'userId': null,
        'name': widget.room.hostName,
        'avatar': widget.room.hostAvatar,
        'isHost': true,
        'isMuted': false,
        'isSpeaking': true,
      },
      for (int i = 1; i < 8; i++)
        {
          'index': i,
          'userId': null,
          'name': null,
          'avatar': null,
          'isHost': false,
          'isMuted': false,
          'isSpeaking': false,
        },
    ];

    if (widget.room.category == 'PK') {
      _isPkBattleActive = true;
      _startPkTimer();
    }

    _messages.add({
      'sender': 'System',
      'text': 'Welcome to ${widget.room.title}! Live WebRTC audio connected.',
    });

    _roomGiftPot = (widget.room.onlineCount * 100).toDouble();
    for (int i = 0; i < 8; i++) {
      _seatGiftTotals[i] =
          i == 0 ? (widget.room.onlineCount * 100).toDouble() : 0.0;
    }

    _chatScrollController.addListener(_onChatScroll);
    _bettingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _bettingCountdown = _bettingCountdown > 1 ? _bettingCountdown - 1 : 30;
      });
    });

    if (widget.initialVideoMode) {
      _isVideoLiveMode = true;
      _startVideoLiveTimer();
    }

    _initLiveKit();
    _loadSeatsFromSupabase();
    _initRealtimeSubscription();

    if (widget.initialGameKey != null && widget.initialGameKey!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted) {
            _openGameByKey(widget.initialGameKey!);
          }
        });
      });
    }
  }

  void _openCoinsWallet() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CoinsWalletPage()),
    );
  }

  void _openGameByKey(String key) {
    switch (key) {
      case 'Ludo':
        LudoGameDrawer.show(
          context,
          roomTitle: widget.room.title,
          playerCount: widget.room.onlineCount,
          onRechargeTap: _openCoinsWallet,
        );
        break;
      case 'Lucky Race':
        LuckyRaceGameDrawer.show(
          context,
          playerCount: widget.room.onlineCount,
          onRechargeTap: _openCoinsWallet,
        );
        break;
      case 'Bucket Spin':
        BucketPredictionGamePage.showGroupDrawer(
          context,
          roomId: widget.room.id,
          roomName: widget.room.title,
          initialGameIndex: 0,
          roomPlayerCount: widget.room.onlineCount,
        );
        break;
      case 'Color Spin':
        BucketPredictionGamePage.showGroupDrawer(
          context,
          roomId: widget.room.id,
          roomName: widget.room.title,
          initialGameIndex: 1,
          roomPlayerCount: widget.room.onlineCount,
        );
        break;
      case '7 Up 7 Down':
        BucketPredictionGamePage.showGroupDrawer(
          context,
          roomId: widget.room.id,
          roomName: widget.room.title,
          initialGameIndex: 2,
          roomPlayerCount: widget.room.onlineCount,
        );
        break;
      case 'Balloon Sky':
        BucketPredictionGamePage.showGroupDrawer(
          context,
          roomId: widget.room.id,
          roomName: widget.room.title,
          initialGameIndex: 3,
          roomPlayerCount: widget.room.onlineCount,
        );
        break;
    }
  }

  void _togglePkBattle() {
    setState(() {
      _isPkBattleActive = !_isPkBattleActive;
      if (_isPkBattleActive) {
        _pkSecondsLeft = 300;
        _startPkTimer();
        _sendMessage('⚔️ Host started a 5-minute 1v1 PK Duel Battle! Send gifts to support!');
        _displayGiftBanner('⚔️ 1v1 PK Duel Started! 05:00 Time War!');
      } else {
        _pkTimer?.cancel();
        _sendMessage('🏁 PK Battle concluded!');
        _displayGiftBanner('🏁 PK Battle concluded!');
      }
    });
  }

  void _startPkTimer() {
    _pkTimer?.cancel();
    _pkTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_pkSecondsLeft > 0) {
        if (mounted) setState(() => _pkSecondsLeft--);
      } else {
        t.cancel();
        if (mounted) {
          setState(() => _isPkBattleActive = false);
          _sendMessage('🏁 PK Battle Time is UP! Winner: ${_redScore >= _blueScore ? "RED Team" : "BLUE Team"}! 🏆');
        }
      }
    });
  }

  Future<void> _loadSeatsFromSupabase() async {
    try {
      final response = await SupabaseConfig.client
          .from('room_seats')
          .select()
          .eq('room_id', widget.room.id)
          .order('seat_index', ascending: true);

      if (response.isNotEmpty && mounted) {
        setState(() {
          final currentUserId = AuthSessionManager.currentUserId;
          for (var row in response as List) {
            final idx = (row['seat_index'] as num?)?.toInt() ?? 0;
            if (idx >= 0 && idx < _seats.length) {
              final uid = row['user_id']?.toString() ?? '';
              final uName = row['user_name']?.toString() ?? '';
              final uAvatar = row['avatar_url']?.toString() ?? '';
              final isMuted = row['is_muted'] as bool? ?? false;

              if (uid.isNotEmpty) {
                _seats[idx]['userId'] = uid;
                _seats[idx]['name'] = uName.isNotEmpty ? uName : (idx == 0 ? widget.room.hostName : 'Guest');
                _seats[idx]['avatar'] = uAvatar.isNotEmpty ? uAvatar : (idx == 0 ? widget.room.hostAvatar : null);
                _seats[idx]['isMuted'] = isMuted;

                if (currentUserId != null && uid == currentUserId) {
                  _mySeatIndex = idx;
                  _isMicMuted = isMuted;
                }
              }
              if (row['is_locked'] == true) {
                _isSeatLocked = true;
              }
            }
          }
        });
      }
    } catch (e) {
      debugPrint('[LiveAudioRoom] Error loading room seats: $e');
    }
  }

  void _initRealtimeSubscription() {
    try {
      _roomChannel = SupabaseConfig.client
          .channel('room_${widget.room.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'room_seats',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: widget.room.id,
            ),
            callback: (payload) {
              _handleSeatChange(payload);
            },
          )
          .onBroadcast(
            event: 'chat',
            callback: (payload) {
              if (!mounted) return;
              final sender = payload['sender']?.toString() ?? 'User';
              final text = payload['text']?.toString() ?? '';
              if (text.isNotEmpty) {
                setState(() {
                  _appendMessage(sender, text);
                });
              }
            },
          )
          .onBroadcast(
            event: 'gift',
            callback: (payload) {
              if (!mounted) return;
              final senderId = payload['senderId']?.toString() ?? '';
              if (senderId.isNotEmpty &&
                  senderId == AuthSessionManager.currentUserId) {
                return;
              }
              final sender = payload['sender']?.toString() ?? 'User';
              final giftName = payload['giftName']?.toString() ?? 'Gift';
              final giftIcon = payload['giftIcon']?.toString() ?? '🎁';
              final cost = (payload['cost'] as num?)?.toInt() ?? 0;
              final recipientSummary =
                  payload['recipientSummary']?.toString() ?? 'to Host';
              final recipientIds = (payload['recipientIds'] as List?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  const <String>[];
              _displayGiftBanner(
                '✨ $sender gifted $giftIcon $giftName $recipientSummary! (+$cost Charm)',
              );
              setState(() {
                _appendMessage(
                  '👑 $sender',
                  'sent $giftIcon $giftName $recipientSummary',
                );
                _creditGiftTotals(cost, recipientIds);
              });

              // Refresh profile if current user is host or one of the recipients
              final uid = AuthSessionManager.currentUserId;
              if (uid != null &&
                  ((_hostUserId.isNotEmpty && uid == _hostUserId) ||
                      recipientIds.contains(uid))) {
                context.read<ProfileBloc>().add(LoadUserProfileEvent());
              }
            },
          )
          .onBroadcast(
            event: 'seat_request',
            callback: (payload) {
              if (!mounted) return;
              final user = payload['userName']?.toString() ?? 'User';
              final sIdx = (payload['seatIndex'] as num?)?.toInt() ?? 0;
              final uid = payload['userId']?.toString() ?? '';
              final avatar = payload['avatar']?.toString() ?? '';
              _displayGiftBanner('🙋 $user requested Mic Seat ${sIdx + 1}');
              setState(() {
                _incomingSeatRequest = {
                  'user': user,
                  'seatIndex': sIdx,
                  'userId': uid,
                  'avatar': avatar,
                };
                _appendMessage(
                  '📢 Request',
                  '$user requested Mic Seat ${sIdx + 1}',
                );
              });
            },
          )
          .onBroadcast(
            event: 'seat_approved',
            callback: (payload) {
              if (!mounted) return;
              final sIdx = (payload['seatIndex'] as num?)?.toInt() ?? 0;
              final uid = payload['userId']?.toString() ?? '';
              final uName = payload['userName']?.toString() ?? 'User';
              if (uid == AuthSessionManager.currentUserId) {
                _takeSeat(sIdx);
              } else {
                setState(() {
                  if (sIdx >= 0 && sIdx < _seats.length) {
                    _seats[sIdx]['userId'] = uid;
                    _seats[sIdx]['name'] = uName;
                    _seats[sIdx]['isSpeaking'] = true;
                  }
                });
              }
            },
          )
          .onBroadcast(
            event: 'live_request',
            callback: (payload) {
              if (!mounted) return;
              final user = payload['userName']?.toString() ?? 'User';
              final type = payload['type']?.toString() ?? 'Co-Host';
              _displayGiftBanner('📡 $user requested $type from Host!');
              setState(() {
                _appendMessage('📡 Live Request', '$user requested $type');
              });
            },
          )
          .onBroadcast(
            event: 'game_invite',
            callback: (payload) {
              if (!mounted) return;
              final sender = payload['sender']?.toString() ?? 'Someone';
              final game = payload['game']?.toString() ?? 'Game';
              _displayGiftBanner('🎮 $sender invited everyone to $game!');
              setState(() {
                _appendMessage(
                  '🎮 Challenge',
                  '$sender invites all to $game! Tap Game icon to play!',
                );
              });
            },
          )
          .onBroadcast(
            event: 'video_mode',
            callback: (payload) {
              if (!mounted) return;
              final enabled = payload['enabled'] as bool? ?? false;
              setState(() => _isVideoLiveMode = enabled);
            },
          )
          .onBroadcast(
            event: 'pk_score',
            callback: (payload) {
              if (!mounted) return;
              final b = (payload['blue'] as num?)?.toInt();
              final r = (payload['red'] as num?)?.toInt();
              if (b != null && r != null) {
                setState(() {
                  _blueScore = b;
                  _redScore = r;
                });
              }
            },
          )
          .onBroadcast(
            event: 'seat_lock',
            callback: (payload) {
              if (!mounted) return;
              setState(() => _isSeatLocked = payload['locked'] as bool? ?? false);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[LiveAudioRoom] Realtime subscription error: $e');
    }
  }

  void _handleSeatChange(PostgresChangePayload payload) {
    if (!mounted) return;
    final newRecord = payload.newRecord;
    if (newRecord.isEmpty) return;

    final idx = (newRecord['seat_index'] as num?)?.toInt();
    if (idx == null || idx < 0 || idx >= _seats.length) return;

    final uid = newRecord['user_id']?.toString() ?? '';
    final uName = newRecord['user_name']?.toString() ?? '';
    final uAvatar = newRecord['avatar_url']?.toString() ?? '';
    final isMuted = newRecord['is_muted'] as bool? ?? false;
    final currentUserId = AuthSessionManager.currentUserId;

    setState(() {
      if (uid.isNotEmpty) {
        _seats[idx]['userId'] = uid;
        _seats[idx]['name'] = uName;
        _seats[idx]['avatar'] = uAvatar.isNotEmpty ? uAvatar : null;
        _seats[idx]['isMuted'] = isMuted;

        if (currentUserId != null && uid == currentUserId) {
          _mySeatIndex = idx;
          _isMicMuted = isMuted;
        }
      } else {
        _seats[idx]['userId'] = null;
        _seats[idx]['name'] = null;
        _seats[idx]['avatar'] = null;
        _seats[idx]['isMuted'] = false;
        _seats[idx]['isSpeaking'] = false;

        if (_mySeatIndex == idx) {
          _mySeatIndex = null;
          _isMicMuted = true;
        }
      }
    });
  }

  Future<void> _initLiveKit() async {
    setState(() => _isConnectingAudio = true);

    final currentUserId = AuthSessionManager.currentUserId ??
        'guest_${DateTime.now().millisecondsSinceEpoch}';
    final profile = context.read<ProfileBloc>().state.profile;
    final myName = profile.nickname.isNotEmpty ? profile.nickname : 'User';

    _audioService.onActiveSpeakersChanged = (speakers) {
      if (!mounted) return;
      setState(() {
        for (var seat in _seats) {
          final sUid = seat['userId']?.toString();
          final sName = seat['name']?.toString();
          if (seat['avatar'] != null && (sUid != null || sName != null)) {
            final isSpeaking = speakers.any((s) =>
                (sUid != null && s.identity == sUid) ||
                (sName != null && s.name == sName) ||
                (s.identity == currentUserId && seat['index'] == _mySeatIndex));
            seat['isSpeaking'] = isSpeaking && !(seat['isMuted'] as bool);
          } else {
            seat['isSpeaking'] = false;
          }
        }
      });
    };

    _audioService.onRoomDisconnected = () {
      if (!mounted) return;
      setState(() {
        _isAudioConnected = false;
        _isMicMuted = true;
        if (_mySeatIndex != null) {
          _seats[_mySeatIndex!]['isSpeaking'] = false;
        }
      });
    };

    _audioService.onTracksChanged = () {
      if (!mounted) return;
      setState(() {});
    };

    final success = await _audioService.connect(
      roomId: 'room_${widget.room.id}',
      userId: currentUserId,
      userName: myName,
      enableVideoOnJoin: _isVideoLiveMode,
    );

    if (_isVideoLiveMode && success) {
      await _audioService.setCameraEnabled(true);
    }

    if (mounted) {
      setState(() {
        _isConnectingAudio = false;
        _isAudioConnected = success;
      });
    }
  }

  void _startVideoLiveTimer() {
    _videoLiveTimer?.cancel();
    _videoLiveSeconds = 0;
    _videoLiveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isVideoLiveMode) return;
      setState(() => _videoLiveSeconds++);
    });
  }

  Future<void> _setVideoLiveMode(bool nextMode) async {
    setState(() => _isVideoLiveMode = nextMode);
    if (nextMode) {
      _startVideoLiveTimer();
    } else {
      _videoLiveTimer?.cancel();
      _videoLiveSeconds = 0;
    }

    await _audioService.setCameraEnabled(nextMode);
    _roomChannel?.sendBroadcastMessage(
      event: 'video_mode',
      payload: {'enabled': nextMode},
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(nextMode
            ? '📹 Camera Live Mode Active! Streaming audio + HD video feed.'
            : '🎙️ Switched to Audio Party Room stage.'),
        backgroundColor: const Color(0xFF0F382A),
        duration: const Duration(seconds: 2),
      ),
    );
    _sendMessage(nextMode
        ? '📹 Host switched stream to Live HD Video mode!'
        : '🎙️ Host switched stream to Audio Room mode!');
  }

  String _formatVideoDuration(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _waveController.dispose();
    _pulseController.dispose();
    _seatRequestTimer?.cancel();
    _videoLiveTimer?.cancel();
    _audioService.disconnect();
    if (_roomChannel != null) {
      SupabaseConfig.client.removeChannel(_roomChannel!);
      _roomChannel = null;
    }
    _msgController.dispose();
    _chatScrollController.removeListener(_onChatScroll);
    _chatScrollController.dispose();
    _bettingTimer?.cancel();
    _giftBannerTimer?.cancel();
    _pkTimer?.cancel();
    super.dispose();
  }

  void _onChatScroll() {
    if (_chatScrollController.hasClients &&
        _chatScrollController.offset <= 12 &&
        _unreadMessagesCount > 0) {
      setState(() => _unreadMessagesCount = 0);
    }
  }

  void _appendMessage(String sender, String text) {
    final isScrolledUp =
        _chatScrollController.hasClients && _chatScrollController.offset > 24;
    _messages.add({'sender': sender, 'text': text});
    if (isScrolledUp) {
      _unreadMessagesCount++;
    }
  }

  void _creditGiftTotals(int cost, List<String> recipientIds) {
    if (cost <= 0) return;
    _roomGiftPot += cost;
    if (recipientIds.isEmpty) {
      _seatGiftTotals[0] = (_seatGiftTotals[0] ?? 0) + cost;
      return;
    }
    final perRecipient = cost / recipientIds.length;
    for (final rid in recipientIds) {
      int matchedIdx = -1;
      for (int i = 0; i < _seats.length; i++) {
        if (_seats[i]['userId']?.toString() == rid) {
          matchedIdx = i;
          break;
        }
      }
      if (matchedIdx == -1 &&
          (rid == _hostUserId || rid.startsWith('host_'))) {
        matchedIdx = 0;
      }
      if (matchedIdx != -1) {
        _seatGiftTotals[matchedIdx] =
            (_seatGiftTotals[matchedIdx] ?? 0) + perRecipient;
      }
    }
  }

  String _formatCompactCount(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(2)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value >= 10000 ? 1 : 2)}K';
    }
    return value.round().toString();
  }

  Future<void> _takeSeat(int index) async {
    final currentUserId = AuthSessionManager.currentUserId;
    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to take a mic seat!')),
      );
      return;
    }

    final profile = context.read<ProfileBloc>().state.profile;
    final myName = profile.nickname.isNotEmpty ? profile.nickname : 'User';
    final myAvatar = profile.avatarUrl.isNotEmpty
        ? profile.avatarUrl
        : R2Config.getPublicUrl('avatars/host_tania_royal.jpg');

    // Request microphone permission & enable mic via LiveKit WebRTC
    final micSuccess = await _audioService.enableMicrophone();

    final prevSeatIndex = _mySeatIndex;

    if (mounted) {
      setState(() {
        // Clear previous seat if seated elsewhere
        if (prevSeatIndex != null && prevSeatIndex != index) {
          _seats[prevSeatIndex]['userId'] = null;
          _seats[prevSeatIndex]['avatar'] = null;
          _seats[prevSeatIndex]['name'] = null;
          _seats[prevSeatIndex]['isSpeaking'] = false;
          _seats[prevSeatIndex]['isMuted'] = false;
        }

        _mySeatIndex = index;
        _isMicMuted = !micSuccess;
        _seats[index]['userId'] = currentUserId;
        _seats[index]['avatar'] = myAvatar;
        _seats[index]['name'] = myName;
        _seats[index]['isSpeaking'] = micSuccess;
        _seats[index]['isMuted'] = !micSuccess;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(micSuccess ? Icons.mic : Icons.mic_off, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                micSuccess
                    ? 'Joined Mic Seat ${index + 1}! Live voice streaming 🎙️'
                    : 'Joined Mic Seat ${index + 1}! (Mic permission required)',
              ),
            ],
          ),
          backgroundColor: micSuccess ? AppColors.gemEmerald : Colors.redAccent,
          duration: const Duration(seconds: 2),
        ),
      );
    }

    try {
      if (prevSeatIndex != null && prevSeatIndex != index) {
        // Clear old seat in Supabase
        await SupabaseConfig.client.from('room_seats').update({
          'user_id': null,
          'user_name': null,
          'avatar_url': null,
          'is_muted': false,
        }).match({'room_id': widget.room.id, 'seat_index': prevSeatIndex});
      }

      // Update seat in Supabase
      final updated = await SupabaseConfig.client.from('room_seats').update({
        'user_id': currentUserId,
        'user_name': myName,
        'avatar_url': myAvatar,
        'is_muted': !micSuccess,
      }).match({'room_id': widget.room.id, 'seat_index': index}).select();

      if (updated.isEmpty) {
        await SupabaseConfig.client.from('room_seats').insert({
          'room_id': widget.room.id,
          'seat_index': index,
          'user_id': currentUserId,
          'user_name': myName,
          'avatar_url': myAvatar,
          'is_muted': !micSuccess,
        });
      }
    } catch (e) {
      debugPrint('[LiveAudioRoom] Error updating seat in Supabase: $e');
    }
  }

  Future<void> _leaveSeat(int seatIndex) async {
    await _audioService.disableMicrophone();
    if (mounted) {
      setState(() {
        _mySeatIndex = null;
        _isMicMuted = true;
        _seats[seatIndex]['userId'] = null;
        _seats[seatIndex]['avatar'] = null;
        _seats[seatIndex]['name'] = null;
        _seats[seatIndex]['isSpeaking'] = false;
        _seats[seatIndex]['isMuted'] = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You left the mic seat.'),
          duration: Duration(seconds: 1),
        ),
      );
    }

    try {
      await SupabaseConfig.client.from('room_seats').update({
        'user_id': null,
        'user_name': null,
        'avatar_url': null,
        'is_muted': false,
      }).match({'room_id': widget.room.id, 'seat_index': seatIndex});
    } catch (e) {
      debugPrint('[LiveAudioRoom] Error clearing seat in Supabase: $e');
    }
  }

  Future<void> _toggleMic() async {
    if (_mySeatIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please tap an empty seat to activate your microphone! 🎤'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final newMuted = !_isMicMuted;
    await _audioService.setMicrophoneMuted(newMuted);

    if (mounted) {
      setState(() {
        _isMicMuted = newMuted;
        _seats[_mySeatIndex!]['isMuted'] = newMuted;
        if (newMuted) {
          _seats[_mySeatIndex!]['isSpeaking'] = false;
        }
      });
    }

    try {
      await SupabaseConfig.client.from('room_seats').update({
        'is_muted': newMuted,
      }).match({'room_id': widget.room.id, 'seat_index': _mySeatIndex!});
    } catch (e) {
      debugPrint('[LiveAudioRoom] Error toggling seat mic in Supabase: $e');
    }
  }

  void _displayGiftBanner(String text) {
    setState(() => _activeGiftBanner = text);
    _giftBannerTimer?.cancel();
    _giftBannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _activeGiftBanner = null);
    });
  }

  void _sendMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final profile = context.read<ProfileBloc>().state.profile;
    final myName = profile.nickname.isNotEmpty ? profile.nickname : 'Me';

    setState(() {
      _appendMessage(myName, trimmed);
      _msgController.clear();
    });

    try {
      _roomChannel?.sendBroadcastMessage(
        event: 'chat',
        payload: {
          'sender': myName,
          'text': trimmed,
          'timestamp': DateTime.now().toIso8601String(),
        },
      );
    } catch (e) {
      debugPrint('[LiveAudioRoom] Chat broadcast error: $e');
    }
  }

  List<Map<String, String>> _collectGiftRecipients() {
    final currentUserId = AuthSessionManager.currentUserId;
    final recipients = <Map<String, String>>[];
    final seenIds = <String>{};

    final seat0Uid =
        _seats.isNotEmpty ? (_seats[0]['userId']?.toString() ?? '') : '';
    final hostUid = seat0Uid.isNotEmpty
        ? seat0Uid
        : (_hostUserId.isNotEmpty ? _hostUserId : 'host_${widget.room.id}');
    final hostName =
        _seats.isNotEmpty && (_seats[0]['name']?.toString() ?? '').isNotEmpty
            ? _seats[0]['name'].toString()
            : widget.room.hostName;

    if (currentUserId == null || hostUid != currentUserId) {
      recipients.add({
        'id': hostUid,
        'name': hostName,
        'role': 'Host',
      });
      seenIds.add(hostUid);
    }

    for (int i = 1; i < _seats.length; i++) {
      final uid = _seats[i]['userId']?.toString() ?? '';
      final uname = _seats[i]['name']?.toString() ?? '';
      if (uid.isNotEmpty &&
          uname.isNotEmpty &&
          uid != currentUserId &&
          !seenIds.contains(uid)) {
        recipients.add({
          'id': uid,
          'name': uname,
          'role': 'Seat ${i + 1}',
        });
        seenIds.add(uid);
      }
    }

    if (recipients.isEmpty) {
      recipients.add({
        'id': hostUid,
        'name': hostName,
        'role': 'Host',
      });
    }

    return recipients;
  }

  void _triggerGift(
    String giftName,
    String icon,
    int cost,
    List<Map<String, String>> recipients,
  ) async {
    final currentUserId = AuthSessionManager.currentUserId;
    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to send gifts!')),
      );
      return;
    }
    if (recipients.isEmpty) return;

    final profile = context.read<ProfileBloc>().state.profile;
    if (profile.coinBalance < cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Insufficient Red Coins! You need $cost Red Coins. Top up in wallet. 🪙'),
          backgroundColor: Colors.redAccent,
          action: SnackBarAction(
            label: 'Top Up',
            textColor: Colors.white,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CoinsWalletPage()),
              );
            },
          ),
        ),
      );
      return;
    }

    final senderName = profile.nickname.isNotEmpty ? profile.nickname : 'Me';
    final perRecipientCoins = cost / recipients.length;
    final recipientSummary = recipients.length == 1
        ? 'to ${recipients.first['name']}'
        : 'divided across ${recipients.length} people (${perRecipientCoins.round()} 🪙 each)';

    _displayGiftBanner('✨ You gifted $icon $giftName $recipientSummary! (+$cost Charm)');
    setState(() {
      _appendMessage('👑 $senderName', 'sent $icon $giftName $recipientSummary');
      _creditGiftTotals(
        cost,
        recipients.map((r) => r['id'] ?? '').toList(),
      );
    });

    try {
      final newBalance = profile.coinBalance - cost;
      await SupabaseConfig.client
          .from('profiles')
          .update({'coin_balance': newBalance})
          .eq('id', currentUserId);

      // Record gift sent transaction ONCE
      final tx = WalletTransaction(
        id: 'GF-${DateTime.now().millisecondsSinceEpoch}',
        userId: currentUserId,
        type: 'gift_sent',
        title: 'Sent $icon $giftName $recipientSummary',
        amount: cost.toDouble(),
        currency: 'coin',
        status: 'Completed',
        gateway: 'Voice Room Gift',
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);

      // Credit every recipient with their equal share of Withdrawable Diamonds (70% share at 90 Red Coins = 1 Diamond)
      final earnedGems = CurrencyConstants.redCoinsToHostDiamonds(perRecipientCoins);
      for (final recipient in recipients) {
        final recipientId = recipient['id'] ?? '';
        if (recipientId.isEmpty ||
            recipientId == currentUserId ||
            recipientId.startsWith('host_')) {
          continue;
        }
        final recipientRow = await SupabaseConfig.client
            .from('profiles')
            .select('gem_balance')
            .eq('id', recipientId)
            .maybeSingle();
        if (recipientRow != null) {
          final currentGems =
              (recipientRow['gem_balance'] as num?)?.toDouble() ?? 0.0;
          await SupabaseConfig.client
              .from('profiles')
              .update({'gem_balance': currentGems + earnedGems})
              .eq('id', recipientId);
        }
      }

      // Record 30% platform gift fee ONCE as Admin Revenue
      await WalletTransactionService.recordAdminCoinCharge(
        payerUserId: currentUserId,
        sourceType: 'gift_fee',
        coinsCharged: cost * 0.30,
        callerBalanceAfter: newBalance,
        description:
            '30% platform gift fee ($giftName $recipientSummary in ${widget.room.title})',
        referenceId: widget.room.id,
      );

      if (mounted) {
        if (_isPkBattleActive) {
          setState(() => _blueScore += cost);
          _roomChannel?.sendBroadcastMessage(
            event: 'pk_score',
            payload: {'blue': _blueScore, 'red': _redScore},
          );
        }
        context.read<ProfileBloc>().add(LoadUserProfileEvent());
      }

      _roomChannel?.sendBroadcastMessage(
        event: 'gift',
        payload: {
          'senderId': currentUserId,
          'sender': senderName,
          'giftName': giftName,
          'giftIcon': icon,
          'cost': cost,
          'recipientSummary': recipientSummary,
          'recipientIds': recipients.map((r) => r['id']).toList(),
        },
      );
    } catch (e) {
      debugPrint('[LiveAudioRoom] Gift balance sync error: $e');
    }
  }

  void _showMySeatOptions(int seatIndex) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Color(0xFF063025),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Mic Seat ${seatIndex + 1} Settings',
              style: AppTextStyles.titleBold.copyWith(color: AppColors.goldCoin),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(
                _isMicMuted ? Icons.mic : Icons.mic_off,
                color: _isMicMuted ? AppColors.gemEmerald : Colors.redAccent,
              ),
              title: Text(
                _isMicMuted ? 'Unmute Live Microphone' : 'Mute Live Microphone',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _toggleMic();
              },
            ),
            ListTile(
              leading: const Icon(Icons.exit_to_app_rounded, color: Colors.amber),
              title: const Text(
                'Leave Mic Seat',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _leaveSeat(seatIndex);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }


  void _promptSeatOptions(int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: const BoxDecoration(
          color: Color(0xFF07241C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.mic, color: AppColors.gemEmerald, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Join Mic Seat ${index + 1}',
                  style: AppTextStyles.titleBold.copyWith(color: AppColors.goldCoin),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Choose whether to request approval from Host or take seat directly:',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentOrange,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text(
                'Request Seat from Host',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _sendSeatRequest(index);
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.gemCyan,
                side: const BorderSide(color: AppColors.gemCyan, width: 1.2),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.flash_on_rounded, size: 18),
              label: const Text(
                'Join Seat Directly',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _takeSeat(index);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _sendSeatRequest(int index) {
    final currentUserId = AuthSessionManager.currentUserId;
    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to request a mic seat!')),
      );
      return;
    }

    final profile = context.read<ProfileBloc>().state.profile;
    final myName = profile.nickname.isNotEmpty ? profile.nickname : 'User';

    setState(() => _pendingSeatRequestIndex = index);
    _sendMessage('🙋 requested to join Mic Seat ${index + 1}');
    _displayGiftBanner('⏳ Seat ${index + 1} request sent to ${widget.room.hostName}!');

    _roomChannel?.sendBroadcastMessage(
      event: 'seat_request',
      payload: {
        'seatIndex': index,
        'userName': myName,
        'userId': currentUserId,
      },
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.hourglass_top_rounded, color: Colors.amber, size: 20),
            const SizedBox(width: 8),
            Text('Mic Seat ${index + 1} request sent! Waiting for Host approval ⏳'),
          ],
        ),
        backgroundColor: const Color(0xFF0F382A),
        duration: const Duration(seconds: 2),
      ),
    );

    // Simulated host approval after 2.2 seconds for fluid localhost demonstration
    _seatRequestTimer?.cancel();
    _seatRequestTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted && _pendingSeatRequestIndex == index) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text('🎉 ${widget.room.hostName} approved your Mic Seat ${index + 1} request!'),
              ],
            ),
            backgroundColor: AppColors.gemEmerald,
            duration: const Duration(seconds: 3),
          ),
        );
        _takeSeat(index);
        setState(() => _pendingSeatRequestIndex = null);
      }
    });
  }

  void _showLiveCoHostRequestModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: const BoxDecoration(
          color: Color(0xFF07241C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sensors_rounded, color: Color(0xFF00F5D4), size: 24),
                const SizedBox(width: 10),
                Text(
                  'Live Stage & Co-Host Requests',
                  style: AppTextStyles.titleBold.copyWith(color: Colors.white),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Request ${widget.room.hostName} to join the live broadcast stage or PK battle:',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Colors.white12),
              ),
              tileColor: Colors.black26,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF8B5CF6),
                child: Icon(Icons.videocam_rounded, color: Colors.white, size: 20),
              ),
              title: const Text(
                'Request Video Co-Host',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: const Text(
                'Broadcast live camera stream alongside Host',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
              onTap: () {
                Navigator.pop(ctx);
                _sendLiveCoHostRequest('Video Co-Host');
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Colors.white12),
              ),
              tileColor: Colors.black26,
              leading: const CircleAvatar(
                backgroundColor: AppColors.gemEmerald,
                child: Icon(Icons.mic_rounded, color: Colors.white, size: 20),
              ),
              title: const Text(
                'Request Audio Stage Co-Host',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: const Text(
                'Speak live with HD audio on stage',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
              onTap: () {
                Navigator.pop(ctx);
                _sendLiveCoHostRequest('Audio Stage Co-Host');
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Colors.white12),
              ),
              tileColor: Colors.black26,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFEF4444),
                child: Icon(Icons.sports_kabaddi_rounded, color: Colors.white, size: 20),
              ),
              title: const Text(
                'Challenge to 1v1 PK Duel',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: const Text(
                'Compete in live gift war duel with Host',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
              onTap: () {
                Navigator.pop(ctx);
                _sendLiveCoHostRequest('1v1 PK Battle Challenge');
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _sendLiveCoHostRequest(String type) {
    final profile = context.read<ProfileBloc>().state.profile;
    final myName = profile.nickname.isNotEmpty ? profile.nickname : 'User';

    _sendMessage('📡 sent a $type request to Host!');
    _displayGiftBanner('📡 $type request sent to ${widget.room.hostName}!');

    _roomChannel?.sendBroadcastMessage(
      event: 'live_request',
      payload: {
        'userName': myName,
        'type': type,
      },
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.sensors_rounded, color: Color(0xFF00E5FF), size: 20),
            const SizedBox(width: 8),
            Text('$type request sent to ${widget.room.hostName}! Waiting for acceptance.'),
          ],
        ),
        backgroundColor: const Color(0xFF0F382A),
        duration: const Duration(seconds: 3),
      ),
    );

    // If video co-host, simulate approval and switch to video live stage after 2.5s
    if (type.contains('Video')) {
      Timer(const Duration(milliseconds: 2500), () {
        if (mounted) {
          setState(() => _isVideoLiveMode = true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.videocam_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text('🎉 ${widget.room.hostName} approved your Video Co-Host request! Streaming live 📹'),
                ],
              ),
              backgroundColor: AppColors.gemEmerald,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      });
    } else if (type.contains('Audio')) {
      Timer(const Duration(milliseconds: 2000), () {
        if (mounted) {
          // Take next empty guest seat (seats 1-7)
          int emptyIndex = 1;
          for (int i = 1; i < _seats.length; i++) {
            if (_seats[i]['avatar'] == null) {
              emptyIndex = i;
              break;
            }
          }
          _takeSeat(emptyIndex);
        }
      });
    }
  }

  void _showGameOptionsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: const BoxDecoration(
          color: Color(0xFF07241C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.gamepad_rounded, color: Color(0xFF8B5CF6), size: 24),
                  const SizedBox(width: 10),
                  Text(
                    'Party Room Games & Challenges',
                    style: AppTextStyles.titleBold.copyWith(color: Colors.white),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: Colors.black26,
                leading: const Text('🎲', style: TextStyle(fontSize: 26)),
                title: const Text('Ludo Rush (4 Houses)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Pick Red, Green, Yellow, or Blue & race 12 steps for 3.5x!', style: TextStyle(color: Colors.white60, fontSize: 11)),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF34D399), size: 24),
                onTap: () {
                  Navigator.pop(ctx);
                  _openGameByKey('Ludo');
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: Colors.black26,
                leading: const Text('🪣', style: TextStyle(fontSize: 26)),
                title: const Text('Bucket Spin (8 Items)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Predict the winning item cycling from the magic bucket cauldron!', style: TextStyle(color: Colors.white60, fontSize: 11)),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: AppColors.gemEmerald, size: 24),
                onTap: () {
                  Navigator.pop(ctx);
                  BucketPredictionGamePage.showGroupDrawer(
                    context,
                    roomId: widget.room.id,
                    roomName: widget.room.title,
                    initialGameIndex: 0,
                    roomPlayerCount: widget.room.onlineCount,
                  );
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: Colors.black26,
                leading: const Text('🎨', style: TextStyle(fontSize: 26)),
                title: const Text('Color Spin (3 Colors)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Fast 3-color arena draw with live group multipliers', style: TextStyle(color: Colors.white60, fontSize: 11)),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFEC4899), size: 24),
                onTap: () {
                  Navigator.pop(ctx);
                  BucketPredictionGamePage.showGroupDrawer(
                    context,
                    roomId: widget.room.id,
                    roomName: widget.room.title,
                    initialGameIndex: 1,
                    roomPlayerCount: widget.room.onlineCount,
                  );
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: Colors.black26,
                leading: const Text('🎲', style: TextStyle(fontSize: 26)),
                title: const Text('7 Up 7 Down', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Classic twin-dice prediction with lucky 7 jackpot', style: TextStyle(color: Colors.white60, fontSize: 11)),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: AppColors.goldCoin, size: 24),
                onTap: () {
                  Navigator.pop(ctx);
                  BucketPredictionGamePage.showGroupDrawer(
                    context,
                    roomId: widget.room.id,
                    roomName: widget.room.title,
                    initialGameIndex: 2,
                    roomPlayerCount: widget.room.onlineCount,
                  );
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: Colors.black26,
                leading: const Text('🎈', style: TextStyle(fontSize: 26)),
                title: const Text('Balloon Sky Challenge', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Soar through the sky, dodge spikes, and win coin stakes', style: TextStyle(color: Colors.white60, fontSize: 11)),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF38BDF8), size: 24),
                onTap: () {
                  Navigator.pop(ctx);
                  BucketPredictionGamePage.showGroupDrawer(
                    context,
                    roomId: widget.room.id,
                    roomName: widget.room.title,
                    initialGameIndex: 3,
                    roomPlayerCount: widget.room.onlineCount,
                  );
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: Colors.black26,
                leading: const Text('🏎️', style: TextStyle(fontSize: 26)),
                title: const Text('Lucky Race Speed Challenge', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('High-speed racing game with live multiplayer odds', style: TextStyle(color: Colors.white60, fontSize: 11)),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFFF5252), size: 24),
                onTap: () {
                  Navigator.pop(ctx);
                  LuckyRaceGameDrawer.show(
                    context,
                    playerCount: widget.room.onlineCount,
                    onRechargeTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CoinsWalletPage()),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.goldCoin),
                ),
                tileColor: AppColors.goldCoin.withValues(alpha: 0.12),
                leading: const Text('📣', style: TextStyle(fontSize: 26)),
                title: const Text('Invite Room to Play Game', style: TextStyle(color: AppColors.goldCoin, fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Broadcast game invitation to everyone in the room', style: TextStyle(color: Colors.white70, fontSize: 11)),
                trailing: const Icon(Icons.send_rounded, color: AppColors.goldCoin, size: 20),
                onTap: () {
                  Navigator.pop(ctx);
                  _broadcastGameChallenge('Royal Party Games');
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _broadcastGameChallenge(String gameName) {
    final profile = context.read<ProfileBloc>().state.profile;
    final myName = profile.nickname.isNotEmpty ? profile.nickname : 'User';

    _sendMessage('🎮 challenged everyone to play $gameName! Tap Game icon to play together!');
    _displayGiftBanner('🎮 $myName invited everyone to $gameName!');

    _roomChannel?.sendBroadcastMessage(
      event: 'game_invite',
      payload: {
        'sender': myName,
        'game': gameName,
      },
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.sports_esports_rounded, color: AppColors.goldCoin, size: 20),
            const SizedBox(width: 8),
            Text('Game challenge broadcasted to room! Starting $gameName...'),
          ],
        ),
        backgroundColor: const Color(0xFF0F382A),
        duration: const Duration(seconds: 2),
      ),
    );

    BucketPredictionGamePage.showGroupDrawer(
      context,
      roomId: widget.room.id,
      roomName: widget.room.title,
      roomPlayerCount: widget.room.onlineCount,
    );
  }

  Widget _buildLiveStage() {
    if (_isVideoLiveMode) {
      return _buildVideoLiveStage();
    }
    return const SizedBox.shrink();
  }

  Widget _buildVideoLiveStage() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      height: 145,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const RadialGradient(
          center: Alignment(0, -0.2),
          radius: 1.2,
          colors: [
            Color(0xFF1E3A8A),
            Color(0xFF0F172A),
            Color(0xFF020617),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF60A5FA).withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blueAccent.withValues(alpha: 0.25),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Stack(
        children: [
          Builder(
            builder: (context) {
              final remoteVideos = _audioService.remoteVideoTracks;
              final activeTrack = remoteVideos.isNotEmpty
                  ? remoteVideos.first
                  : _audioService.localVideoTrack;
              if (activeTrack != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox.expand(
                    child: VideoTrackRenderer(
                      activeTrack,
                    ),
                  ),
                );
              }
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        return Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.cyanAccent.withValues(
                                alpha: 0.4 + 0.6 * _pulseController.value,
                              ),
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.cyanAccent.withValues(alpha: 0.3),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                          child: CustomAvatar(
                            imageUrl: widget.room.hostAvatar,
                            radius: 34,
                            hasVipFrame: true,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.room.hostName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const RoyalBrandLogo(size: 16),
                      ],
                    ),
                    const SizedBox(height: 4),
                    AnimatedBuilder(
                      animation: _waveController,
                      builder: (context, child) {
                        final val = _waveController.value;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildEqBar(8 + val * 10, Colors.cyanAccent),
                            const SizedBox(width: 3),
                            _buildEqBar(12 + (1 - val) * 8, Colors.greenAccent),
                            const SizedBox(width: 3),
                            _buildEqBar(9 + val * 12, Colors.amberAccent),
                            const SizedBox(width: 3),
                            _buildEqBar(15 + (1 - val) * 6, Colors.pinkAccent),
                            const SizedBox(width: 3),
                            _buildEqBar(8 + val * 8, Colors.cyanAccent),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          Positioned(
            top: 10,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.videocam, color: Colors.white, size: 12),
                  const SizedBox(width: 4),
                  Text(
                    'LIVE ${_formatVideoDuration(_videoLiveSeconds)} / 05:00',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 12,
            child: GestureDetector(
              onTap: () => _setVideoLiveMode(false),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white30, width: 0.8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.mic, color: Colors.white70, size: 12),
                    SizedBox(width: 4),
                    Text(
                      'Audio Mode',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEqBar(double height, Color color) {
    return Container(
      width: 2.5,
      height: height.clamp(4.0, 22.0),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF041A16),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF073128),
              Color(0xFF05211C),
              Color(0xFF031411),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Atmospheric moonlight & emerald balcony glow
            Positioned(
              top: -90,
              left: -60,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.gemEmerald.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              top: 120,
              right: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.gemCyan.withValues(alpha: 0.08),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  _buildHeader(),
                  if (_isPkBattleActive || widget.room.category == 'PK')
                    _buildPkBattleBar(),
                  _buildLiveStage(),
                  _buildSeatsGrid(),
                  if (_incomingSeatRequest != null && _isHost)
                    _buildIncomingRequestBanner(),
                  if (_activeGiftBanner != null) _buildGiftBanner(),
                  Expanded(child: _buildLowerSplitOverlay()),
                  _buildBottomControls(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPkBattleBar() {
    final mins = _pkSecondsLeft ~/ 60;
    final secs = _pkSecondsLeft % 60;
    final timeStr = '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF881337)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        children: [
          // Blue team
          const Icon(Icons.shield, color: Color(0xFF60A5FA), size: 16),
          const SizedBox(width: 4),
          Text(
            'BLUE $_blueScore',
            style: const TextStyle(
              color: Color(0xFF93C5FD),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          // Center PK Timer
          GestureDetector(
            onTap: _isHost ? _togglePkBattle : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD700),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '⚔️ PK ',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    timeStr,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          // Red team
          Text(
            '$_redScore RED',
            style: const TextStyle(
              color: Color(0xFFFCA5A5),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.shield, color: Color(0xFFF87171), size: 16),
        ],
      ),
    );
  }

  void _toggleFollowHost() {
    if (!_isFollowing) {
      setState(() => _isFollowing = true);
      _sendMessage('❤️ followed Host ${widget.room.hostName}!');
      _displayGiftBanner('❤️ You are now following ${widget.room.hostName}!');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.favorite, color: Colors.pinkAccent, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text('You followed ${widget.room.hostName}! 💖')),
            ],
          ),
          backgroundColor: AppColors.primaryGreen,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      setState(() => _isFollowing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You unfollowed ${widget.room.hostName}.'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _shareRoomAction() {
    _sendMessage('🔗 shared "${widget.room.title}" room invite!');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('🔗 Room invite link ready for "${widget.room.title}"!'),
        backgroundColor: const Color(0xFF0F382A),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _toggleSeatsLock() async {
    final nextLocked = !_isSeatLocked;
    setState(() => _isSeatLocked = nextLocked);
    try {
      await SupabaseConfig.client
          .from('room_seats')
          .update({'is_locked': nextLocked})
          .eq('room_id', widget.room.id);
    } catch (_) {}
    _roomChannel?.sendBroadcastMessage(
      event: 'seat_lock',
      payload: {'locked': nextLocked},
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextLocked
              ? '🔒 Seat Lock Active: Listeners must request Host permission to mic!'
              : '🔓 Seats Unlocked: Listeners can now hop onto free mic seats!',
        ),
        backgroundColor: const Color(0xFF0F382A),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildHeader() {
    final categoryLabel =
        widget.room.category.isNotEmpty ? widget.room.category : 'Party';
    final contributorAvatars = <String?>[
      widget.room.hostAvatar,
      ..._seats.skip(1).map((s) => s['avatar'] as String?).where((a) => a != null),
    ].take(3).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Header Row
          Row(
            children: [
              GestureDetector(
                onTap: () => _onTapSeat(0),
                child: CustomAvatar(
                  imageUrl: widget.room.hostAvatar,
                  radius: 17,
                  hasVipFrame: true,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.room.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.sports_esports_rounded,
                                color: AppColors.goldCoin,
                                size: 10,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                categoryLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (_isHost)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.goldCoin, Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '👑 Host',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                    ),
                  ),
                )
              else
                GestureDetector(
                  onTap: _toggleFollowHost,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: _isFollowing
                          ? AppColors.gemEmerald.withValues(alpha: 0.3)
                          : const Color(0xFF00E676),
                      shape: BoxShape.circle,
                      border: _isFollowing
                          ? Border.all(color: AppColors.gemEmerald, width: 1.2)
                          : null,
                    ),
                    child: Icon(
                      _isFollowing ? Icons.check_rounded : Icons.add_rounded,
                      color: _isFollowing ? Colors.white : Colors.black,
                      size: 16,
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              // Mini top-contributor avatars
              SizedBox(
                width: (contributorAvatars.length * 13.0 + 10).clamp(24.0, 46.0),
                height: 22,
                child: Stack(
                  children: [
                    for (int i = 0; i < contributorAvatars.length; i++)
                      Positioned(
                        left: i * 12.0,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: i == 0
                                  ? AppColors.goldCoin
                                  : Colors.white70,
                              width: 1,
                            ),
                          ),
                          child: ClipOval(
                            child: CustomAvatar(
                              imageUrl: contributorAvatars[i],
                              radius: 9,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              // Viewer count badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.people_alt_rounded,
                      color: Colors.white70,
                      size: 11,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${widget.room.onlineCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              // Share / Expand button
              GestureDetector(
                onTap: _shareRoomAction,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.ios_share_rounded,
                    color: Colors.white70,
                    size: 15,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // Close button
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          // Second Header Row: Sound status + Welcome pill + Room Gift Pot pill + Host PK/Video indicator
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // Sound / WebRTC Live status pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (_isAudioConnected
                              ? AppColors.gemEmerald
                              : (_isConnectingAudio
                                  ? Colors.amber
                                  : Colors.white24))
                          .withValues(alpha: 0.5),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.volume_up_rounded,
                        size: 12,
                        color: _isAudioConnected
                            ? AppColors.gemEmerald
                            : (_isConnectingAudio ? Colors.amber : Colors.white60),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isAudioConnected
                            ? 'WebRTC Live'
                            : (_isConnectingAudio ? 'Connecting...' : 'LiveKit'),
                        style: TextStyle(
                          color: _isAudioConnected
                              ? AppColors.gemEmerald
                              : (_isConnectingAudio
                                  ? Colors.amber
                                  : Colors.white70),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // Welcome pill
                GestureDetector(
                  onTap: () =>
                      setState(() => _showWelcomeNotice = !_showWelcomeNotice),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Welcome',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white70,
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Room Gift Pot pill
                GestureDetector(
                  onTap: () => _showGiftModal(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.goldCoin.withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🎁', style: TextStyle(fontSize: 10)),
                        const SizedBox(width: 4),
                        Text(
                          _formatCompactCount(_roomGiftPot),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.gemEmerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isVideoLiveMode || _isPkBattleActive) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: _isHost ? _showRoomToolsModal : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: (_isPkBattleActive
                                ? Colors.redAccent
                                : const Color(0xFF3B82F6))
                            .withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isPkBattleActive
                              ? Colors.redAccent
                              : const Color(0xFF60A5FA),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        _isPkBattleActive
                            ? '⚔️ PK ${_formatVideoDuration(_pkSecondsLeft)}'
                            : '📹 LIVE ${_formatVideoDuration(_videoLiveSeconds)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onTapSeat(int index) {
    final seat = _seats[index];
    final bool isOccupied = seat['avatar'] != null;
    final currentUserId = AuthSessionManager.currentUserId;
    final isMySeat = index == _mySeatIndex ||
        (currentUserId != null &&
            seat['userId'] != null &&
            seat['userId'] == currentUserId);

    if (isMySeat) {
      _showMySeatOptions(index);
    } else if (isOccupied) {
      final targetUid = seat['userId']?.toString() ?? '';
      UserProfilePopover.show(
        context,
        targetUserId: targetUid,
        username: seat['name'] ?? 'User',
        avatarUrl: seat['avatar'] as String?,
        countryFlag: '🇧🇩',
        countryName: 'Bangladesh',
        gender: index % 2 == 0 ? '♀' : '♂',
        age: 19 + index,
        wealthLevel: (seat['isHost'] as bool) ? 5 : 2,
        charmLevel: (seat['isHost'] as bool) ? 6 : 3,
        onSendGift: () {
          Navigator.pop(context);
          _showGiftModal(
            preselectedRecipientId: targetUid.isNotEmpty ? targetUid : null,
          );
        },
        onMention: () {
          Navigator.pop(context);
          setState(() {
            _msgController.text = '@${seat['name']} ';
          });
        },
        onChat: () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ConversationPage(
                chat: ChatItem(
                  id: targetUid.isNotEmpty ? 'dm_$targetUid' : 'dm_user_sadia',
                  title: seat['name'] ?? 'User',
                  subtitle: 'Hey! Nice meeting you in ${widget.room.title}',
                  timestamp: 'Just now',
                  unreadCount: 0,
                  type: ChatType.direct,
                  avatarUrl: seat['avatar'] as String?,
                ),
              ),
            ),
          );
        },
      );
    } else {
      if (_isSeatLocked && !_isHost) {
        _sendSeatRequest(index);
      } else if (_pendingSeatRequestIndex == index) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your seat request is pending host approval ⏳'),
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        _promptSeatOptions(index);
      }
    }
  }

  Widget _buildSeatsGrid() {
    int firstEmptySeat = 1;
    for (int i = 1; i < _seats.length; i++) {
      if (_seats[i]['avatar'] == null) {
        firstEmptySeat = i;
        break;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Featured Row: Large Host Seat (left) + Seats 1 & 2 / Join (right)
          SizedBox(
            height: 152,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Host Seat (seat[0])
                Expanded(
                  flex: 5,
                  child: _buildHostFeaturedCard(),
                ),
                const SizedBox(width: 8),
                // Featured Seats 1 & 2 + Join Stage card
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: _buildFeaturedSideSeatCard(1)),
                            const SizedBox(width: 6),
                            Expanded(child: _buildFeaturedSideSeatCard(2)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildQuickJoinStageCard(firstEmptySeat),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Compact 5-column lower row for seats[3..7]
          Row(
            children: [
              for (int i = 3; i < 8; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _buildCompactSeatTile(i),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHostFeaturedCard() {
    final seat = _seats[0];
    final bool isSpeaking = seat['isSpeaking'] as bool;
    final bool isMuted = seat['isMuted'] as bool;
    final double score = _seatGiftTotals[0] ?? 0;

    return GestureDetector(
      onTap: () => _onTapSeat(0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.goldCoin.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '🎁 ${_formatCompactCount(score)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.goldCoin,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.home_rounded, color: Colors.black, size: 9),
                      SizedBox(width: 2),
                      Text(
                        'HOST',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (isSpeaking)
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gemEmerald, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.gemEmerald.withValues(alpha: 0.55),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                CustomAvatar(
                  imageUrl: seat['avatar'] as String?,
                  radius: 28,
                  hasVipFrame: true,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: isMuted ? Colors.black87 : const Color(0xFF00C853),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Icon(
                      isMuted ? Icons.mic_off : Icons.mic,
                      size: 10,
                      color: isMuted ? Colors.redAccent : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isMuted ? Colors.redAccent : const Color(0xFF00E676),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    seat['name']?.toString() ?? widget.room.hostName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedSideSeatCard(int index) {
    final seat = _seats[index];
    final bool isOccupied = seat['avatar'] != null;
    final bool isSpeaking = seat['isSpeaking'] as bool;
    final bool isMuted = seat['isMuted'] as bool;
    final double score = _seatGiftTotals[index] ?? 0;

    return GestureDetector(
      onTap: () => _onTapSeat(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isOccupied
                ? AppColors.goldCoin.withValues(alpha: 0.35)
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '🎁 ${_formatCompactCount(score)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (isSpeaking)
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gemEmerald, width: 1.8),
                    ),
                  ),
                if (isOccupied)
                  CustomAvatar(
                    imageUrl: seat['avatar'] as String?,
                    radius: 17,
                    hasVipFrame: true,
                  )
                else if (_pendingSeatRequestIndex == index)
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.accentOrange.withValues(alpha: 0.2),
                      border: Border.all(color: AppColors.goldCoin, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.hourglass_top_rounded,
                      color: AppColors.goldCoin,
                      size: 16,
                    ),
                  )
                else
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.1),
                      border: Border.all(
                        color: AppColors.goldCoin.withValues(alpha: 0.4),
                        width: 1.2,
                      ),
                    ),
                    child: const Icon(Icons.add, color: Colors.white70, size: 17),
                  ),
                if (isOccupied)
                  Positioned(
                    bottom: -1,
                    right: -1,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isMuted ? Colors.black87 : const Color(0xFF00C853),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isMuted ? Icons.mic_off : Icons.mic,
                        size: 8.5,
                        color: isMuted ? Colors.redAccent : Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              isOccupied
                  ? (seat['name']?.toString() ?? 'Guest')
                  : (_pendingSeatRequestIndex == index ? 'Pending' : 'Join'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isOccupied ? Colors.white : Colors.white60,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickJoinStageCard(int firstEmptySeat) {
    final bool isSeated = _mySeatIndex != null;
    return GestureDetector(
      onTap: () {
        if (isSeated) {
          _showMySeatOptions(_mySeatIndex!);
        } else {
          _onTapSeat(firstEmptySeat);
        }
      },
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isSeated
                ? [
                    AppColors.gemEmerald.withValues(alpha: 0.28),
                    Colors.black.withValues(alpha: 0.35),
                  ]
                : [
                    const Color(0xFF0E4A4B).withValues(alpha: 0.7),
                    Colors.black.withValues(alpha: 0.3),
                  ],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSeated
                ? AppColors.gemEmerald.withValues(alpha: 0.65)
                : AppColors.gemCyan.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.14),
                border: Border.all(
                  color: isSeated ? AppColors.gemEmerald : AppColors.gemCyan,
                  width: 1.2,
                ),
              ),
              child: Icon(
                isSeated
                    ? (_isMicMuted ? Icons.mic_off : Icons.mic)
                    : Icons.add_rounded,
                color: Colors.white,
                size: 15,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                isSeated
                    ? 'Seat ${_mySeatIndex! + 1} • ${_isMicMuted ? "Muted" : "Live"}'
                    : 'Join Mic Stage',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactSeatTile(int index) {
    final seat = _seats[index];
    final bool isOccupied = seat['avatar'] != null;
    final bool isSpeaking = seat['isSpeaking'] as bool;
    final bool isMuted = seat['isMuted'] as bool;
    final double score = _seatGiftTotals[index] ?? 0;

    return GestureDetector(
      onTap: () => _onTapSeat(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (isSpeaking)
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gemEmerald, width: 1.8),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.gemEmerald.withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              if (isOccupied)
                CustomAvatar(
                  imageUrl: seat['avatar'] as String?,
                  radius: 18,
                  hasVipFrame: true,
                )
              else if (_pendingSeatRequestIndex == index)
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.accentOrange.withValues(alpha: 0.2),
                    border: Border.all(color: AppColors.goldCoin, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.hourglass_top_rounded,
                    color: AppColors.goldCoin,
                    size: 18,
                  ),
                )
              else
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                    border: Border.all(
                      color: AppColors.goldCoin.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(Icons.add, color: Colors.white60, size: 18),
                ),
              if (isOccupied)
                Positioned(
                  bottom: -1,
                  right: -1,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isMuted ? Colors.black87 : const Color(0xFF00C853),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 0.8),
                    ),
                    child: Icon(
                      isMuted ? Icons.mic_off : Icons.mic,
                      size: 8.5,
                      color: isMuted ? Colors.redAccent : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            isOccupied
                ? (seat['name']?.toString() ?? 'Guest')
                : (_pendingSeatRequestIndex == index ? 'Pending' : '${index + 1}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isOccupied ? Colors.white : Colors.white54,
              fontSize: 9.5,
              fontWeight: isOccupied ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 1),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('🎁', style: TextStyle(fontSize: 7.5)),
              const SizedBox(width: 2),
              Flexible(
                child: Text(
                  _formatCompactCount(score),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGiftBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFB800), Color(0xFFFF5722)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.accentOrange.withValues(alpha: 0.5),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.card_giftcard, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              _activeGiftBanner!,
              style: AppTextStyles.titleMedium.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingRequestBanner() {
    final req = _incomingSeatRequest;
    if (req == null) return const SizedBox.shrink();

    final userName = req['user']?.toString() ?? 'Guest';
    final seatIdx = (req['seatIndex'] as num?)?.toInt() ?? 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.goldCoin.withValues(alpha: 0.6),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.record_voice_over_rounded,
            color: AppColors.goldCoin,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '🙋 $userName wants Mic Seat ${seatIdx + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const Text(
                  'Consent required to join live stage',
                  style: TextStyle(color: Colors.white60, fontSize: 9.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => _approveSeatRequest(req),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.gemEmerald,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Approve',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              setState(() => _incomingSeatRequest = null);
              _sendMessage('❌ Host declined mic seat request');
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.close, color: Colors.white70, size: 13),
            ),
          ),
        ],
      ),
    );
  }

  void _approveSeatRequest(Map<String, dynamic> req) {
    final seatIdx = (req['seatIndex'] as num?)?.toInt() ?? 1;
    final userName = req['user']?.toString() ?? 'Guest';
    final userId =
        req['userId']?.toString() ?? 'guest_${DateTime.now().millisecondsSinceEpoch}';
    final avatar = req['avatar']?.toString() ??
        R2Config.getPublicUrl('avatars/host_tania_royal.jpg');

    setState(() {
      _incomingSeatRequest = null;
      if (seatIdx >= 0 && seatIdx < _seats.length) {
        _seats[seatIdx]['userId'] = userId;
        _seats[seatIdx]['name'] = userName;
        _seats[seatIdx]['avatar'] = avatar;
        _seats[seatIdx]['isSpeaking'] = true;
        _seats[seatIdx]['isMuted'] = false;
      }
    });

    _sendMessage('🎉 Host approved $userName onto Mic Seat ${seatIdx + 1}!');
    _displayGiftBanner('🎙️ $userName is now Live on Mic Seat ${seatIdx + 1}!');

    _roomChannel?.sendBroadcastMessage(
      event: 'seat_approved',
      payload: {
        'seatIndex': seatIdx,
        'userId': userId,
        'userName': userName,
      },
    );
  }

  void _openBettingWidgetGame() {
    const knownGames = {
      'Ludo',
      'Lucky Race',
      'Bucket Spin',
      'Color Spin',
      '7 Up 7 Down',
      'Balloon Sky',
    };
    if (knownGames.contains(widget.room.category)) {
      _openGameByKey(widget.room.category);
    } else if (widget.room.category == 'Lucky Number') {
      _openGameByKey('Ludo');
    } else {
      _showGameOptionsModal();
    }
  }

  Widget _buildLowerSplitOverlay() {
    final filteredMessages = _chatTabIndex == 0
        ? _messages
        : _messages.where((m) {
            final s = m['sender'] ?? '';
            return s != 'System' &&
                !s.startsWith('📢') &&
                !s.startsWith('📡');
          }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 10, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Leftmost vertical edge tab switcher (All | Chat)
          Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _buildVerticalEdgeTab(
                label: 'All',
                selected: _chatTabIndex == 0,
                onTap: () => setState(() => _chatTabIndex = 0),
              ),
              const SizedBox(height: 6),
              _buildVerticalEdgeTab(
                label: 'Chat',
                selected: _chatTabIndex == 1,
                onTap: () => setState(() => _chatTabIndex = 1),
              ),
              const SizedBox(height: 6),
            ],
          ),
          const SizedBox(width: 6),

          // Left Scrollable Dark-Glass Chat Overlay (~65% width)
          Expanded(
            flex: 66,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_chatTabIndex == 0 && _showWelcomeNotice)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A332D).withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.gemCyan.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Text(
                      'Welcome to Gemgala Game Room! Warning: Harassment, vulgarity, violence, and spam are strictly prohibited. AI reviews rooms 24h.',
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF64FFDA),
                        fontSize: 10.5,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      ListView.separated(
                        controller: _chatScrollController,
                        reverse: true,
                        padding: const EdgeInsets.only(bottom: 8),
                        itemCount: filteredMessages.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 5),
                        itemBuilder: (context, index) {
                          final msg =
                              filteredMessages[filteredMessages.length - 1 - index];
                          final sender = msg['sender'] ?? 'User';
                          final isSys = sender == 'System';
                          final isGift = sender.startsWith('👑');

                          return Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSys
                                    ? AppColors.primaryGreen.withValues(alpha: 0.35)
                                    : Colors.black.withValues(alpha: 0.42),
                                borderRadius: BorderRadius.circular(11),
                                border: isGift
                                    ? Border.all(
                                        color: AppColors.goldCoin.withValues(
                                          alpha: 0.3,
                                        ),
                                        width: 0.8,
                                      )
                                    : null,
                              ),
                              child: RichText(
                                text: TextSpan(
                                  children: [
                                    if (!isSys)
                                      WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Container(
                                          margin: const EdgeInsets.only(right: 4),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isGift
                                                ? const Color(0xFF2563EB)
                                                : const Color(0xFF059669),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            isGift ? 'VIP' : 'LV1',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 8,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                    TextSpan(
                                      text: '$sender: ',
                                      style: TextStyle(
                                        color: isSys
                                            ? AppColors.goldCoin
                                            : (isGift
                                                ? const Color(0xFF60A5FA)
                                                : AppColors.gemCyan),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                    TextSpan(
                                      text: msg['text'] ?? '',
                                      style: TextStyle(
                                        color: isGift
                                            ? const Color(0xFFFDE047)
                                            : Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: isGift
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      if (_unreadMessagesCount > 0)
                        Positioned(
                          bottom: 4,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: GestureDetector(
                              onTap: () {
                                if (_chatScrollController.hasClients) {
                                  _chatScrollController.animateTo(
                                    0,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                  );
                                }
                                setState(() => _unreadMessagesCount = 0);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.35),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      color: Color(0xFF00C853),
                                      size: 16,
                                    ),
                                    Text(
                                      '$_unreadMessagesCount new messages',
                                      style: const TextStyle(
                                        color: Color(0xFF059669),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Right-Side Floating Widgets (~32% width)
          Expanded(
            flex: 32,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Live Betting Mini Widget
                    GestureDetector(
                      onTap: _openBettingWidgetGame,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2E1065), Color(0xFF4C1D95)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(11),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('🏎️', style: TextStyle(fontSize: 12)),
                                  SizedBox(width: 2),
                                  Text('🎲', style: TextStyle(fontSize: 12)),
                                  SizedBox(width: 2),
                                  Text('🪣', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Text(
                                'Betting ${_bettingCountdown}s',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // 2. BIG WIN 99% Quick Widget
                    GestureDetector(
                      onTap: () {
                        BucketPredictionGamePage.showGroupDrawer(
                          context,
                          roomId: widget.room.id,
                          roomName: widget.room.title,
                          initialGameIndex: 0,
                          roomPlayerCount: widget.room.onlineCount,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1E293B), Color(0xFF334155)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.goldCoin.withValues(alpha: 0.65),
                            width: 1.1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'BIG WIN',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.goldCoin,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                '99%',
                                style: TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // 3. Ranking Trophy Widget
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LeaderboardPage(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF047857)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.goldCoin.withValues(alpha: 0.8),
                            width: 1.1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.emoji_events_rounded,
                                  color: AppColors.goldCoin,
                                  size: 13,
                                ),
                                SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    'Ranking',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.goldCoin,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Monthly',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalEdgeTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 20,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF00E676)
              : Colors.black.withValues(alpha: 0.45),
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
          border: Border.all(
            color: selected ? const Color(0xFF00E676) : Colors.white12,
            width: 0.8,
          ),
        ),
        child: RotatedBox(
          quarterTurns: 3,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.black : Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          // "Enter something..." pill input + visible green Send icon button
          Expanded(
            child: Container(
              height: 38,
              padding: const EdgeInsets.only(left: 12, right: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(
                        hintText: 'Enter something...',
                        hintStyle: TextStyle(
                          color: Colors.white54,
                          fontSize: 12.5,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onSubmitted: (txt) => _sendMessage(txt),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _sendMessage(_msgController.text),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: AppColors.gemEmerald,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Green Chat/Mic quick toggle button
          _buildGemgalaBarButton(
            icon: _isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            gradientColors: _isMicMuted
                ? const [Color(0xFF10B981), Color(0xFF047857)]
                : const [Color(0xFF00E676), Color(0xFF00C853)],
            iconColor: Colors.white,
            onTap: _toggleMic,
          ),
          const SizedBox(width: 6),

          // Active Game icon button
          _buildGemgalaBarButton(
            icon: Icons.sports_esports_rounded,
            gradientColors: const [Color(0xFFFBBF24), Color(0xFFF59E0B)],
            iconColor: Colors.black,
            onTap: _showGameOptionsModal,
          ),
          const SizedBox(width: 6),

          // Pink Gift icon button
          _buildGemgalaBarButton(
            icon: Icons.card_giftcard_rounded,
            gradientColors: const [Color(0xFFFF4D8D), Color(0xFFEC4899)],
            iconColor: Colors.white,
            onTap: () => _showGiftModal(),
          ),
          const SizedBox(width: 6),

          // 4-Square Menu button -> Room Tools & Controls sheet
          _buildGemgalaBarButton(
            icon: Icons.grid_view_rounded,
            gradientColors: [
              Colors.white.withValues(alpha: 0.16),
              Colors.white.withValues(alpha: 0.1),
            ],
            iconColor: Colors.white,
            onTap: _showRoomToolsModal,
          ),
        ],
      ),
    );
  }

  Widget _buildGemgalaBarButton({
    required IconData icon,
    required List<Color> gradientColors,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.25),
            width: 1,
          ),
        ),
        child: Icon(icon, color: iconColor, size: 19),
      ),
    );
  }

  void _showRoomToolsModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: const BoxDecoration(
          color: Color(0xFF07241C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.grid_view_rounded,
                  color: AppColors.gemEmerald,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Room Tools & Controls',
                  style: AppTextStyles.titleBold.copyWith(color: Colors.white),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 14,
              alignment: WrapAlignment.start,
              children: [
                _buildRoomToolTile(
                  icon: _isMicMuted ? Icons.mic_off : Icons.mic,
                  label: _isMicMuted ? 'Unmute Mic' : 'Mute Mic',
                  color: _isMicMuted ? Colors.redAccent : AppColors.gemEmerald,
                  onTap: () {
                    Navigator.pop(ctx);
                    _toggleMic();
                  },
                ),
                _buildRoomToolTile(
                  icon: Icons.sensors_rounded,
                  label: 'Co-Host Seat',
                  color: const Color(0xFF00F5D4),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showLiveCoHostRequestModal();
                  },
                ),
                if (_isHost)
                  _buildRoomToolTile(
                    icon: Icons.videocam_rounded,
                    label: _isVideoLiveMode ? 'Audio Mode' : 'Video Live',
                    color: const Color(0xFF06B6D4),
                    onTap: () {
                      Navigator.pop(ctx);
                      _setVideoLiveMode(!_isVideoLiveMode);
                    },
                  ),
                if (_isHost)
                  _buildRoomToolTile(
                    icon: Icons.sports_mma_rounded,
                    label: _isPkBattleActive ? 'Stop PK Duel' : 'Start PK Duel',
                    color: const Color(0xFFFF5252),
                    onTap: () {
                      Navigator.pop(ctx);
                      _togglePkBattle();
                    },
                  ),
                if (_isHost)
                  _buildRoomToolTile(
                    icon: _isSeatLocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_rounded,
                    label: _isSeatLocked ? 'Unlock Seats' : 'Lock Seats',
                    color: AppColors.goldCoin,
                    onTap: () {
                      Navigator.pop(ctx);
                      _toggleSeatsLock();
                    },
                  ),
                _buildRoomToolTile(
                  icon: Icons.share_rounded,
                  label: 'Share Room',
                  color: const Color(0xFF38BDF8),
                  onTap: () {
                    Navigator.pop(ctx);
                    _shareRoomAction();
                  },
                ),
                _buildRoomToolTile(
                  icon: Icons.sports_esports_rounded,
                  label: 'Play All Games',
                  color: const Color(0xFF8B5CF6),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showGameOptionsModal();
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomToolTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 78,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withValues(alpha: 0.55)),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showGiftModal({String? preselectedRecipientId}) {
    final recipients = _collectGiftRecipients();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _GiftBottomSheet(
        recipients: recipients,
        preselectedRecipientId: preselectedRecipientId,
        onSendGift: _triggerGift,
      ),
    );
  }
}

class _GiftBottomSheet extends StatefulWidget {
  final List<Map<String, String>> recipients;
  final String? preselectedRecipientId;
  final Function(
    String name,
    String icon,
    int cost,
    List<Map<String, String>> selectedRecipients,
  ) onSendGift;

  const _GiftBottomSheet({
    required this.recipients,
    required this.preselectedRecipientId,
    required this.onSendGift,
  });

  @override
  State<_GiftBottomSheet> createState() => _GiftBottomSheetState();
}

class _GiftBottomSheetState extends State<_GiftBottomSheet> {
  final Set<String> _selectedIds = {};
  List<Map<String, dynamic>> _gifts = [
    {'name': 'Royal Rose', 'cost': 90, 'icon': '🌹'},
    {'name': 'Emerald Gem', 'cost': 450, 'icon': '💎'},
    {'name': 'Imperial Crown', 'cost': 1800, 'icon': '👑'},
    {'name': 'Golden Lion', 'cost': 4500, 'icon': '🦁'},
    {'name': 'Royal Supercar', 'cost': 9000, 'icon': '🏎️'},
    {'name': 'Diamond Castle', 'cost': 45000, 'icon': '🏰'},
  ];

  @override
  void initState() {
    super.initState();
    final preId = widget.preselectedRecipientId;
    if (preId != null && widget.recipients.any((r) => r['id'] == preId)) {
      _selectedIds.add(preId);
    } else if (widget.recipients.isNotEmpty) {
      _selectedIds.add(widget.recipients.first['id']!);
    }
    _loadLiveGifts();
  }

  Future<void> _loadLiveGifts() async {
    try {
      final rows = await SupabaseConfig.client
          .from('gifts')
          .select('name, icon, price_coins')
          .eq('is_active', true)
          .order('price_coins', ascending: true);
      if (mounted && (rows as List).isNotEmpty) {
        setState(() {
          _gifts = rows
              .map((g) => {
                    'name': g['name']?.toString() ?? 'Gift',
                    'icon': g['icon']?.toString() ?? '🎁',
                    'cost': (g['price_coins'] as num?)?.toInt() ?? 90,
                  })
              .toList();
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final gifts = _gifts;
    final onSendGift = widget.onSendGift;
    final recipients = widget.recipients;
    final selectedRecipients =
        recipients.where((r) => _selectedIds.contains(r['id'])).toList();
    final allSelected =
        recipients.isNotEmpty && _selectedIds.length == recipients.length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF0C4636),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Send Virtual Gift',
                  style: AppTextStyles.titleBold.copyWith(color: AppColors.goldCoin),
                ),
                BlocBuilder<ProfileBloc, ProfileState>(
                  builder: (context, profileState) {
                    final coins = profileState.profile.coinBalance;
                    final coinStr = coins >= 1000
                        ? '${(coins / 1000).toStringAsFixed(2)}K'
                        : coins.toInt().toString();
                    return Row(
                      children: [
                        const RoyalCoinIcon(size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '$coinStr Red Coins',
                          style: AppTextStyles.caption.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Send To Recipient Selector Strip
            Row(
              children: [
                const Text(
                  'Send To:',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              if (allSelected) {
                                _selectedIds.clear();
                              } else {
                                _selectedIds
                                  ..clear()
                                  ..addAll(recipients.map((r) => r['id']!));
                              }
                            });
                          },
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: allSelected
                                  ? AppColors.goldCoin
                                  : Colors.black26,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: allSelected
                                    ? AppColors.goldCoin
                                    : Colors.white24,
                              ),
                            ),
                            child: Text(
                              'All (${recipients.length})',
                              style: TextStyle(
                                color: allSelected ? Colors.black : Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        ...recipients.map((r) {
                          final id = r['id']!;
                          final isSelected = _selectedIds.contains(id);
                          final isHostRole = r['role'] == 'Host';
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedIds.remove(id);
                                } else {
                                  _selectedIds.add(id);
                                }
                              });
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.gemEmerald.withValues(alpha: 0.35)
                                    : Colors.black26,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.gemEmerald
                                      : Colors.white24,
                                ),
                              ),
                              child: Text(
                                isHostRole
                                    ? '👑 ${r['name']}'
                                    : '${r['name']} (${r['role']})',
                                style: TextStyle(
                                  color:
                                      isSelected ? Colors.white : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              selectedRecipients.isEmpty
                  ? 'Select at least 1 recipient above'
                  : selectedRecipients.length == 1
                      ? 'Sending 100% to ${selectedRecipients.first['name']}'
                      : 'Gift divided equally among ${selectedRecipients.length} recipients (${selectedRecipients.length}x split)',
              style: TextStyle(
                color: selectedRecipients.isEmpty
                    ? Colors.redAccent
                    : AppColors.goldCoin.withValues(alpha: 0.9),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.1,
              ),
              itemCount: gifts.length,
              itemBuilder: (context, i) {
                final g = gifts[i];
                return GestureDetector(
                  onTap: selectedRecipients.isEmpty
                      ? null
                      : () {
                          Navigator.pop(context);
                          onSendGift(
                            g['name'] as String,
                            g['icon'] as String,
                            g['cost'] as int,
                            selectedRecipients,
                          );
                        },
                  child: Opacity(
                    opacity: selectedRecipients.isEmpty ? 0.45 : 1.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(g['icon'] as String, style: const TextStyle(fontSize: 28)),
                          const SizedBox(height: 4),
                          Text(
                            g['name'] as String,
                            style: AppTextStyles.caption.copyWith(color: Colors.white),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const RoyalCoinIcon(size: 11),
                              const SizedBox(width: 2),
                              Flexible(
                                child: Text(
                                  '${g['cost']} Red Coins',
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.goldCoin,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
