import 'package:flutter/foundation.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/r2_config.dart';
import '../../../../core/config/supabase_config.dart';
import '../../domain/entities/party_room.dart';
import '../../domain/repositories/party_repository.dart';

class PartyRepositoryImpl implements PartyRepository {
  static const List<PartyRoom> _fallbackRooms = [
    // 1. Ludo
    PartyRoom(
      id: 'room_101',
      title: 'Royal Ludo Club 🎲',
      hostName: 'Zzzzzzzzzz...',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_tania_royal.jpg',
      countryFlag: '🇵🇭',
      onlineCount: 18,
      category: 'Ludo',
      seatedAvatars: [
        'royal_avatar://YB:E65100',
        'royal_avatar://SQ:8E24AA',
      ],
      isLive: true,
    ),
    PartyRoom(
      id: 'room_102',
      title: 'Dhaka Ludo Masters 🎲',
      hostName: '💖 ANG...',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_zarina_vip.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 24,
      category: 'Ludo',
      seatedAvatars: [
        'royal_avatar://SQ:8E24AA',
      ],
      isLive: true,
    ),
    PartyRoom(
      id: 'room_103',
      title: 'Ayesha Ludo Lounge 🎲',
      hostName: 'Ayesha4357',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_priya_live.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 31,
      category: 'Ludo',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'room_104',
      title: 'Ludo Mega Rush 777 🎲',
      hostName: 'Tanvir_Pro',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 45,
      category: 'Ludo',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'room_105',
      title: 'High Rollers Ludo 🎲',
      hostName: 'Ali_Khan_PK',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 38,
      category: 'Ludo',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'room_106',
      title: 'Fortune Ludo VIP 💎',
      hostName: 'Priya_Royal',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_priya_live.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 52,
      category: 'Ludo',
      seatedAvatars: [],
      isLive: true,
    ),

    // 2. Lucky Race (🟨 sports_motorsports / helmet)
    PartyRoom(
      id: 'race_201',
      title: 'Dhaka Nitro Drift 🏎️',
      hostName: 'Racer_Shanto',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 28,
      category: 'Lucky Race',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'race_202',
      title: 'Formula Royal GP 🏁',
      hostName: 'Hamza_Speed',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 42,
      category: 'Lucky Race',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'race_203',
      title: 'Turbo Speed Challenge ⚡',
      hostName: 'Vikram_Rider',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 35,
      category: 'Lucky Race',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'race_204',
      title: 'Night Highway Racers 🌙',
      hostName: 'Fahim_Turbo',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 19,
      category: 'Lucky Race',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'race_205',
      title: 'Supercar Apex Club 🏎️',
      hostName: 'Zeeshan_Apex',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 61,
      category: 'Lucky Race',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'race_206',
      title: 'Speedway Champions 🏆',
      hostName: 'Rohit_Racer',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 33,
      category: 'Lucky Race',
      seatedAvatars: [],
      isLive: true,
    ),

    // 3. Chatroom (🟥 forum / chat bubbles)
    PartyRoom(
      id: 'chat_301',
      title: 'Night Adda & Acoustic 🎸',
      hostName: 'Nabila_Sings',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_tania_royal.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 64,
      category: 'Chatroom',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'chat_302',
      title: 'Late Night Melody ☕',
      hostName: 'Bilal_Acoustic',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 48,
      category: 'Chatroom',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'chat_303',
      title: 'Bollywood Chai & Talks 🎶',
      hostName: 'Ananya_Voice',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_tania_royal.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 75,
      category: 'Chatroom',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'chat_304',
      title: 'Friendship Hub Dhaka ☕',
      hostName: 'Sabbir_Host',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 29,
      category: 'Chatroom',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'chat_305',
      title: 'Sufi Soul Nights 🌙',
      hostName: 'Zahra_Sufi',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_zarina_vip.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 53,
      category: 'Chatroom',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'chat_306',
      title: 'Desi Music & Chill 🎧',
      hostName: 'Arjun_Radio',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 41,
      category: 'Chatroom',
      seatedAvatars: [],
      isLive: true,
    ),

    // 4. PK (⚡ offline_bolt / lightning)
    PartyRoom(
      id: 'pk_401',
      title: 'Mega PK: Dhaka vs Lahore ⚡',
      hostName: 'Rifat_Boss',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 88,
      category: 'PK',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'pk_402',
      title: '1v1 Crown War: Gift Rush 👑',
      hostName: 'Faizan_King',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 95,
      category: 'PK',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'pk_403',
      title: 'Royal Gladiator PK Arena ⚔️',
      hostName: 'Rhea_Warrior',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_priya_live.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 67,
      category: 'PK',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'pk_404',
      title: 'Star Battle Live PK 💥',
      hostName: 'Mehedi_Host',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 54,
      category: 'PK',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'pk_405',
      title: 'Ultimate Rivalry Showdown 🔥',
      hostName: 'Tariq_Pro',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 73,
      category: 'PK',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'pk_406',
      title: 'Champion Belt PK Clash 🏆',
      hostName: 'Simran_Star',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_priya_live.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 62,
      category: 'PK',
      seatedAvatars: [],
      isLive: true,
    ),

    // 5. Bucket Spin
    PartyRoom(
      id: 'bucket_501',
      title: 'Magic Cauldron Bucket Spin 🪣',
      hostName: 'Nadia_Queen',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_tania_royal.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 44,
      category: 'Bucket Spin',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'bucket_502',
      title: 'Royal Gold Bucket Club ✨',
      hostName: 'Arif_Royal',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 36,
      category: 'Bucket Spin',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'bucket_503',
      title: 'Lahore Spin & Win Arena 🪣',
      hostName: 'Sana_VIP',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_zarina_vip.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 51,
      category: 'Bucket Spin',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'bucket_504',
      title: 'Lucky 8 Items Jackpot 🎯',
      hostName: 'Kabir_Star',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 29,
      category: 'Bucket Spin',
      seatedAvatars: [],
      isLive: true,
    ),

    // 6. Balloon Sky
    PartyRoom(
      id: 'balloon_601',
      title: 'Sky High Balloon Rush 🎈',
      hostName: 'Mahi_Live',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_priya_live.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 39,
      category: 'Balloon Sky',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'balloon_602',
      title: 'Cloud Nine Multiplier ☁️',
      hostName: 'Zain_Flyer',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_shihab_star.jpg',
      countryFlag: '🇵🇰',
      onlineCount: 47,
      category: 'Balloon Sky',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'balloon_603',
      title: 'Golden Balloon Soarers 🎈',
      hostName: 'Tania_Crown',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_tania_royal.jpg',
      countryFlag: '🇧🇩',
      onlineCount: 33,
      category: 'Balloon Sky',
      seatedAvatars: [],
      isLive: true,
    ),
    PartyRoom(
      id: 'balloon_604',
      title: 'Midnight Sky Pop VIP 🌙',
      hostName: 'Dev_Sky',
      hostAvatar: '${R2Config.publicDevUrl}/avatars/host_mehedi_boss.jpg',
      countryFlag: '🇮🇳',
      onlineCount: 26,
      category: 'Balloon Sky',
      seatedAvatars: [],
      isLive: true,
    ),
  ];

  @override
  Future<List<PartyRoom>> getPartyRooms({String? category, String? country}) async {
    try {
      var query = SupabaseConfig.client
          .from('rooms')
          .select('*, room_seats(seat_index, user_id, avatar_url)');
      if (category != null && category.isNotEmpty && category != 'All') {
        query = query.eq('category', category);
      }
      if (country != null && country.isNotEmpty && country != 'All') {
        query = query.eq('country', country);
      }
      final response = await query.order('created_at', ascending: false);
      if (response.isNotEmpty) {
        final List<PartyRoom> loaded = (response as List).map((row) {
          // Extract real occupied seats from joined room_seats
          final roomSeatsRaw = row['room_seats'];
          final List<String> seated = [];
          if (roomSeatsRaw is List) {
            for (var seat in roomSeatsRaw) {
              final seatIdx = (seat['seat_index'] as num?)?.toInt() ?? 0;
              final uid = seat['user_id']?.toString() ?? '';
              final avatar = seat['avatar_url']?.toString() ?? '';
              if (seatIdx > 0 && uid.isNotEmpty && avatar.isNotEmpty) {
                seated.add(avatar);
              }
            }
          }

          final hostAvatar = (row['host_avatar'] as String?)?.isNotEmpty == true
              ? row['host_avatar'] as String
              : 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_tania_royal.jpg';

          final rawCat = row['category'] as String? ?? 'Ludo';
          final normalizedCat = rawCat == 'Lucky Number' ? 'Ludo' : rawCat;

          return PartyRoom(
            id: row['id'] as String,
            title: row['title'] as String? ?? 'Live Party Room',
            hostName: row['host_name'] as String? ?? 'Host',
            hostAvatar: hostAvatar,
            countryFlag: row['country_flag'] as String? ?? '🇧🇩',
            onlineCount: (row['online_count'] as num?)?.toInt() ?? 1,
            category: normalizedCat,
            seatedAvatars: seated,
            isLive: row['status'] == 'live',
          );
        }).toList();

        // Ensure all categories exist; supplement with fallback if any category is missing
        final categoriesPresent = loaded.map((r) => r.category).toSet();
        for (final fb in _fallbackRooms) {
          if (!categoriesPresent.contains(fb.category)) {
            loaded.add(fb);
          }
        }

        return loaded;
      }
    } catch (e) {
      debugPrint('[PartyRepository] Supabase fetch error: $e');
    }

    // Fallback when Supabase query fails or returns empty
    return _fallbackRooms.where((r) {
      if (category != null && category.isNotEmpty && category != 'All' && r.category != category) {
        return false;
      }
      if (country != null && country.isNotEmpty && country != 'All' && !r.countryFlag.contains(country)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<PartyRoom> createRoom({required String title, required String category, String? roomId}) async {
    final currentUserId = AuthSessionManager.currentUserId;
    String hostName = 'Host';
    String hostAvatar = '${R2Config.publicDevUrl}/avatars/host_tania_royal.jpg';
    String countryFlag = AuthSessionManager.currentUserCountryFlag ?? '🌍';
    String country = AuthSessionManager.currentUserCountry ?? 'Global';

    if (currentUserId != null) {
      try {
        final profileRes = await SupabaseConfig.client
            .from('profiles')
            .select()
            .eq('id', currentUserId)
            .maybeSingle();

        if (profileRes != null) {
          final nick = profileRes['nickname'] as String?;
          if (nick != null && nick.isNotEmpty) hostName = nick;
          final av = profileRes['avatar_url'] as String?;
          if (av != null && av.isNotEmpty) hostAvatar = av;
          final flag = profileRes['country_flag'] as String?;
          if (flag != null && flag.isNotEmpty) countryFlag = flag;
          final cntry = profileRes['country'] as String?;
          if (cntry != null && cntry.isNotEmpty) country = cntry;
        }
      } catch (e) {
        debugPrint('[PartyRepository] Fetch host profile error: $e');
      }
    }

    final newId = (roomId != null && roomId.isNotEmpty)
        ? roomId
        : 'room_${DateTime.now().millisecondsSinceEpoch}';
    final newRoom = PartyRoom(
      id: newId,
      title: title,
      hostName: hostName,
      hostAvatar: hostAvatar,
      countryFlag: countryFlag,
      onlineCount: 1,
      category: category,
      seatedAvatars: const [],
      isLive: true,
    );

    try {
      await SupabaseConfig.client.from('rooms').insert({
        'id': newRoom.id,
        'title': newRoom.title,
        'host_id': currentUserId ?? 'developer_demo_user',
        'host_name': newRoom.hostName,
        'host_avatar': newRoom.hostAvatar,
        'category': newRoom.category,
        'country': country,
        'country_flag': newRoom.countryFlag,
        'online_count': newRoom.onlineCount,
        'status': 'live',
      });

      // Batch insert 8 seats in room_seats table in a single query
      final seatsData = List.generate(8, (i) => {
        'room_id': newRoom.id,
        'seat_index': i,
        'user_id': i == 0 ? currentUserId : null,
        'user_name': i == 0 ? hostName : null,
        'avatar_url': i == 0 ? hostAvatar : null,
        'is_muted': false,
      });

      await SupabaseConfig.client.from('room_seats').insert(seatsData);

      // Broadcast live alert so followers and nearby users see the newly opened room
      await SupabaseConfig.client.from('system_messages').insert({
        'title': '🔴 $hostName started a live room: $title',
        'content':
            '{"room_id":"${newRoom.id}","host_id":"${currentUserId ?? 'developer_demo_user'}","host_name":"$hostName","category":"$category"}',
        'type': 'room_live_alert',
        'is_read': false,
      });
    } catch (e) {
      debugPrint('[PartyRepository] Supabase insert error: $e');
    }

    return newRoom;
  }
}
