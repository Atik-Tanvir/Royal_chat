import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../calls/presentation/pages/one_on_one_call_page.dart';
import '../../../moments/presentation/bloc/moments_bloc.dart';
import '../../../moments/presentation/bloc/moments_state.dart';
import '../../../moments/presentation/widgets/moment_post_card.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';
import '../../domain/entities/user_profile.dart';
import '../widgets/edit_profile_sheet.dart';

class UserDetailPage extends StatefulWidget {
  final String userId;
  final String username;
  final String countryFlag;
  final String countryName;

  const UserDetailPage({
    super.key,
    this.userId = '',
    this.username = '',
    this.countryFlag = '🇧🇩',
    this.countryName = 'Bangladesh',
  });

  @override
  State<UserDetailPage> createState() => _UserDetailPageState();
}

class _UserDetailPageState extends State<UserDetailPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showEditProfileSheet(BuildContext context) {
    EditProfileSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final profile = state.profile;
        final isOwnProfile = widget.userId.isEmpty || widget.userId == profile.userId;
        final currentUsername = isOwnProfile
            ? (profile.nickname.isNotEmpty ? profile.nickname : widget.username)
            : (widget.username.isNotEmpty ? widget.username : 'Player');
        final currentAvatar = isOwnProfile ? profile.avatarUrl : '';
        final targetId = isOwnProfile ? profile.userId : widget.userId;

        return Scaffold(
          backgroundColor: const Color(0xFF031A14),
          body: Stack(
            children: [
              // Top Cover
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 380,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF031A14), Color(0xFF07382D)],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Royal Emblem or Safe Custom Avatar
                      Positioned(
                        bottom: 30,
                        child: CustomAvatar(
                          imageUrl: currentAvatar,
                          fallbackName: currentUsername,
                          radius: 68,
                          hasVipFrame: true,
                        ),
                      ),

                      // Top User ID & Online Pill
                      Positioned(
                        bottom: 20,
                        left: 20,
                        right: 20,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ID:$targetId',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.6),
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.45),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(radius: 4, backgroundColor: Color(0xFF10B981)),
                                  SizedBox(width: 5),
                                  Text(
                                    'Online',
                                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Top Nav Buttons (Back & Single Edit for own profile)
              Positioned(
                top: MediaQuery.of(context).padding.top + 6,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.black26,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    Text(
                      currentUsername,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                      ),
                    ),
                    if (isOwnProfile)
                      CircleAvatar(
                        backgroundColor: Colors.black26,
                        child: IconButton(
                          icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                          tooltip: 'Edit Profile',
                          onPressed: () => _showEditProfileSheet(context),
                        ),
                      )
                    else
                      const SizedBox(width: 40),
                  ],
                ),
              ),

              // Bottom Sheet Card with Info / Moments Tabs
              Positioned.fill(
                top: 320,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF063025),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, -6)),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Subtabs Bar
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        alignment: Alignment.centerLeft,
                        child: TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          indicatorColor: AppColors.goldCoin,
                          indicatorWeight: 3,
                          indicatorSize: TabBarIndicatorSize.label,
                          labelColor: AppColors.goldCoin,
                          labelStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          unselectedLabelColor: Colors.white54,
                          unselectedLabelStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.normal),
                          tabs: const [
                            Tab(text: 'Info'),
                            Tab(text: 'Moments'),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),

                      // Tab Views
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildInfoTab(profile, currentUsername, currentAvatar, isOwnProfile),
                            _buildMomentsTab(targetId),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Action Bar for 1v1 Calls (only when viewing another user)
              if (!isOwnProfile)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: _buildBottomCallBar(context, currentUsername, currentAvatar),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoTab(UserProfile profile, String name, String avatar, bool isOwnProfile) {
    final charmLevel = 1 + (profile.gemBalance ~/ 5000);
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, isOwnProfile ? 32 : 96),
      children: [
        // Avatar + Name + Gender/Age Row
        Row(
          children: [
            CustomAvatar(
              imageUrl: avatar,
              fallbackName: name,
              radius: 28,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0072FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          profile.gender.isNotEmpty ? profile.gender : '♂ 20',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F7658),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isOwnProfile
                              ? '${profile.countryFlag} ${profile.country}'
                              : '${widget.countryFlag} ${widget.countryName}',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Personal bio
        Text(
          profile.bio.isNotEmpty
              ? profile.bio
              : 'Royal Chat Live official verified member ✨',
          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 16),

        // Country & Language Chips
        Row(
          children: [
            _buildBadgeChip(
              isOwnProfile
                  ? '${profile.countryFlag} ${profile.country}'
                  : '${widget.countryFlag} ${widget.countryName}',
            ),
            const SizedBox(width: 8),
            _buildBadgeChip('🌐 ${profile.language}'),
          ],
        ),
        const SizedBox(height: 24),

        // Wealth Level & Charm Level Cards
        Row(
          children: [
            // Wealth Level Card
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F3E32), Color(0xFF08261F)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shield_rounded, color: AppColors.gemEmerald, size: 30),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Wealth Level', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.gemEmerald,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '👑 LV${profile.level}',
                            style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Charm Level Card (dynamic from gems)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2E1C40), Color(0xFF1A1024)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.purpleAccent, size: 30),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Charm Level', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.purpleAccent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '💎 LV$charmLevel',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMomentsTab(String targetUserId) {
    return BlocBuilder<MomentsBloc, MomentsState>(
      builder: (context, mState) {
        final effectiveId = targetUserId.isNotEmpty
            ? targetUserId
            : (AuthSessionManager.currentUserId ?? '');
        final userPosts = mState.posts
            .where((p) => p.authorId == effectiveId)
            .toList();

        if (userPosts.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.auto_awesome_rounded, color: AppColors.goldCoin, size: 36),
                ),
                const SizedBox(height: 12),
                const Text(
                  'No moments posted yet',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
          itemCount: userPosts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, idx) => MomentPostCard(post: userPosts[idx]),
        );
      },
    );
  }

  Widget _buildBadgeChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildBottomCallBar(BuildContext context, String currentUsername, String currentAvatar) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: BoxDecoration(
        color: const Color(0xFF031A14).withValues(alpha: 0.95),
        border: const Border(
          top: BorderSide(color: Color(0xFF1C3830), width: 1.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Voice Call Button
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OneOnOneCallPage(
                      calleeId: widget.userId.isNotEmpty ? widget.userId : 'user_target',
                      calleeName: currentUsername,
                      calleeAvatar: currentAvatar,
                      calleeCountry: widget.countryFlag,
                      isVideoCall: false,
                      coinsPerSecond: 10,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.call_rounded, size: 18),
              label: const Text('Voice (10 🪙/sec)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D5E42),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppColors.gemEmerald, width: 1),
                ),
                elevation: 0,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Video Call Button
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OneOnOneCallPage(
                      calleeId: widget.userId.isNotEmpty ? widget.userId : 'user_target',
                      calleeName: currentUsername,
                      calleeAvatar: currentAvatar,
                      calleeCountry: widget.countryFlag,
                      isVideoCall: true,
                      coinsPerSecond: 100,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.videocam_rounded, size: 20),
              label: const Text('Video (100 🪙/sec)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.goldCoin,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
