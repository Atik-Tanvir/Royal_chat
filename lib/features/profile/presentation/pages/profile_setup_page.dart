import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/r2_storage_service.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../../moments/presentation/bloc/moments_bloc.dart';
import '../../../moments/presentation/bloc/moments_event.dart';
import '../../../moments/presentation/widgets/moment_media_image.dart';
import '../../../navigation/presentation/pages/main_navigation_page.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';
import '../widgets/edit_profile_sheet.dart';

/// Full-screen 3-step onboarding flow triggered on Sign Up / incomplete setup:
/// Step 1: Display Nickname -> Next
/// Step 2: Profile Picture (Upload Photo / Presets / My Feed Photos) -> Next
/// Step 3: Country, Language, Gender, Age & Bio -> Complete & Enter App
class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  int _step = 0; // 0: Name, 1: Photo, 2: Details
  late TextEditingController _nameController;
  late TextEditingController _bioController;

  late String _selectedCountry;
  late String _selectedCountryFlag;
  late String _selectedLanguage;
  late String _selectedGender;
  late int _selectedAge;
  late DateTime _selectedBirthday;
  late String _avatarUrl;

  static int _calculateAge(DateTime birthDate) {
    final now = DateTime.now();
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age.clamp(16, 90);
  }

  static String _formatBirthday(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final dd = dt.day.toString().padLeft(2, '0');
    return '$dd ${months[dt.month - 1]} ${dt.year}';
  }

  static String _toIsoDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  bool _isUploading = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final currentProfile = context.read<ProfileBloc>().state.profile;
    final rawName = currentProfile.nickname.isNotEmpty
        ? currentProfile.nickname
        : (AuthSessionManager.currentUserName ?? '');
    final initialName =
        (rawName == 'Royal Player' || rawName == 'RoyalUser') ? '' : rawName;
    _nameController = TextEditingController(text: initialName);
    _bioController = TextEditingController(
      text: currentProfile.bio.isNotEmpty
          ? currentProfile.bio
          : (AuthSessionManager.currentUserBio ?? ''),
    );

    final savedCountry = AuthSessionManager.normalizeCountryName(
      AuthSessionManager.currentUserCountry,
    );
    final profileCountry = AuthSessionManager.normalizeCountryName(
      currentProfile.country,
    );
    final useSavedCountry = savedCountry.isNotEmpty &&
        savedCountry != 'Global' &&
        (AuthSessionManager.hasSavedCountry ||
            profileCountry.isEmpty ||
            profileCountry == 'Global');

    _selectedCountry = useSavedCountry
        ? savedCountry
        : (profileCountry.isNotEmpty && profileCountry != 'Global'
            ? profileCountry
            : (savedCountry.isNotEmpty && savedCountry != 'Global'
                ? savedCountry
                : 'Bangladesh'));

    final savedFlag = (AuthSessionManager.currentUserCountryFlag ?? '').trim();
    _selectedCountryFlag = (useSavedCountry &&
            savedFlag.isNotEmpty &&
            savedFlag != '🌍')
        ? savedFlag
        : (currentProfile.countryFlag.isNotEmpty &&
                currentProfile.countryFlag != '🌍'
            ? currentProfile.countryFlag
            : AuthSessionManager.flagForCountryName(_selectedCountry));

    final savedLang = (AuthSessionManager.currentUserLanguage ?? '').trim();
    final profileLang = currentProfile.language.trim();
    final useSavedLang = savedLang.isNotEmpty &&
        (AuthSessionManager.hasSavedLanguage || profileLang.isEmpty);
    _selectedLanguage = useSavedLang
        ? savedLang
        : (profileLang.isNotEmpty ? profileLang : 'English');

    _selectedGender =
        currentProfile.gender.contains('♀') ? '♀ Female' : '♂ Male';
    final parsedDob = DateTime.tryParse(
        AuthSessionManager.currentUserBirthday ?? '2004-01-01');
    _selectedBirthday = parsedDob ?? DateTime(2004, 1, 1);
    _selectedAge = currentProfile.age > 0
        ? currentProfile.age
        : _calculateAge(_selectedBirthday);
    _avatarUrl = currentProfile.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      final picker = ImagePicker();
      final file =
          await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (file == null) return;

      setState(() => _isUploading = true);
      final bytes = await file.readAsBytes();
      final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
      final currentUid = AuthSessionManager.currentUserId ?? 'user_custom';

      final uploadedUrl = await R2StorageService.instance.uploadAvatar(
        bytes: bytes,
        userId: currentUid,
        extension: ext,
      );

      if (mounted) {
        setState(() {
          if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
            _avatarUrl = uploadedUrl;
          }
          _isUploading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _handleNext() {
    if (_step == 0) {
      if (_nameController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your display name to continue'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      setState(() => _step = 1);
    } else if (_step == 1) {
      setState(() => _step = 2);
    } else {
      _completeSetup();
    }
  }

  Future<void> _completeSetup() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      setState(() => _step = 0);
      return;
    }

    setState(() => _isSaving = true);
    final genderLabel =
        _selectedGender.contains('♀') ? '♀ $_selectedAge' : '♂ $_selectedAge';
    final normalizedCountry =
        AuthSessionManager.normalizeCountryName(_selectedCountry);
    final profileBloc = context.read<ProfileBloc>();

    await AuthSessionManager.saveProfileDetails(
      name: newName,
      avatarUrl: _avatarUrl,
      country: normalizedCountry,
      countryFlag: _selectedCountryFlag,
      language: _selectedLanguage,
      bio: _bioController.text.trim(),
      gender: genderLabel,
      age: _selectedAge,
      birthday: _toIsoDate(_selectedBirthday),
    );
    await AuthSessionManager.markProfileSetupCompleted(true);

    final syncCompleter = Completer<void>();
    profileBloc.add(
      UpdateProfileDetailsEvent(
        nickname: newName,
        avatarUrl: _avatarUrl.isNotEmpty ? _avatarUrl : null,
        country: normalizedCountry,
        countryFlag: _selectedCountryFlag,
        language: _selectedLanguage,
        bio: _bioController.text.trim(),
        gender: genderLabel,
        age: _selectedAge,
        completer: syncCompleter,
      ),
    );
    await syncCompleter.future
        .timeout(const Duration(seconds: 4), onTimeout: () {});

    if (mounted) {
      try {
        final momentsBloc = context.read<MomentsBloc>();
        final existingProfile = momentsBloc.state.mySocialProfile;
        final existingHandle = existingProfile?.usernameHandle ?? '';
        final handle = existingHandle.isNotEmpty
            ? existingHandle
            : '@${newName.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';
        final effectiveAvatar = _avatarUrl.isNotEmpty
            ? _avatarUrl
            : profileBloc.state.profile.avatarUrl;
        momentsBloc.add(
          UpdateMySocialProfileEvent(
            nickname: newName,
            usernameHandle: handle,
            bio: _bioController.text.trim(),
            location: normalizedCountry,
            countryFlag: _selectedCountryFlag,
            avatarUrl: effectiveAvatar,
            coverGradientIndex: existingProfile?.coverGradientIndex ?? 0,
            coverImageUrl: existingProfile?.coverImageUrl,
          ),
        );
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainNavigationPage()),
    );
  }

  void _showCountryPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF07241D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Select Country / Region',
                style: TextStyle(
                  color: AppColors.goldCoin,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            Expanded(
              child: ListView.separated(
                itemCount: EditProfileSheet.supportedCountries.length,
                separatorBuilder: (_, __) =>
                    const Divider(color: Colors.white10, height: 1),
                itemBuilder: (_, index) {
                  final item = EditProfileSheet.supportedCountries[index];
                  final isSel =
                      AuthSessionManager.normalizeCountryName(item['name']) ==
                          AuthSessionManager.normalizeCountryName(_selectedCountry);
                  return ListTile(
                    leading: Text(item['flag'] ?? '',
                        style: const TextStyle(fontSize: 24)),
                    title: Text(
                      item['name'] ?? '',
                      style: TextStyle(
                        color: isSel ? AppColors.goldCoin : Colors.white,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: isSel
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppColors.goldCoin)
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedCountry = item['name'] ?? 'Global';
                        _selectedCountryFlag = item['flag'] ?? '🌍';
                      });
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLanguagePicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF07241D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.55,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Select App Language',
                      style: TextStyle(
                        color: AppColors.goldCoin,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12, height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: EditProfileSheet.supportedLanguages.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: Colors.white10, height: 1),
                  itemBuilder: (_, index) {
                    final item = EditProfileSheet.supportedLanguages[index];
                    final isSel = item['name'] == _selectedLanguage;
                    return ListTile(
                      leading: Text(item['flag'] ?? '',
                          style: const TextStyle(fontSize: 24)),
                      title: Text(
                        '${item['name']} (${item['native']})',
                        style: TextStyle(
                          color: isSel ? AppColors.goldCoin : Colors.white,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing: isSel
                          ? const Icon(Icons.check_circle_rounded,
                              color: AppColors.goldCoin)
                          : null,
                      onTap: () {
                        setState(() => _selectedLanguage = item['name'] ?? 'English');
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _myFeedPhotos() {
    try {
      final momentsState = context.watch<MomentsBloc>().state;
      final myId = AuthSessionManager.currentUserId ?? '';
      final urls = <String>[];
      for (final p in momentsState.posts) {
        if (p.authorId == myId || myId.isEmpty) {
          for (final url in p.imageUrls) {
            if ((url.startsWith('http') || url.startsWith('data:image')) &&
                !urls.contains(url)) {
              urls.add(url);
            }
          }
        }
      }
      return urls;
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final feedPhotos = _myFeedPhotos();

    return Scaffold(
      backgroundColor: const Color(0xFF041510),
      body: SafeArea(
        child: Column(
          children: [
            // Header + Step Indicator
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_step > 0)
                        TextButton.icon(
                          onPressed: () => setState(() => _step--),
                          icon: const Icon(Icons.arrow_back_ios_rounded,
                              color: Colors.white70, size: 16),
                          label: const Text('Back',
                              style: TextStyle(color: Colors.white70)),
                        )
                      else
                        const RoyalBrandLogo(size: 32, showText: true),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.gemEmerald.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: AppColors.gemEmerald.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          'Step ${_step + 1} of 3',
                          style: const TextStyle(
                            color: AppColors.gemEmerald,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: List.generate(3, (i) {
                      final active = i <= _step;
                      return Expanded(
                        child: Container(
                          margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                          height: 5,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.gemEmerald
                                : Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),

            // Step Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                child: _step == 0
                    ? _buildStepName()
                    : _step == 1
                        ? _buildStepPhoto(feedPhotos)
                        : _buildStepDetails(),
              ),
            ),

            // Bottom Primary Action Bar (Next / Complete)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _handleNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gemEmerald,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.black),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _step < 2 ? 'Next' : 'Complete & Enter App',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              _step < 2
                                  ? Icons.arrow_forward_rounded
                                  : Icons.check_circle_rounded,
                              size: 20,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepName() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.badge_rounded, color: AppColors.goldCoin, size: 54),
        const SizedBox(height: 14),
        const Text(
          'Create Your Display Name',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Choose a unique nickname that friends will see in party rooms, chat, and games.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 28),
        const Text(
          'Display Nickname',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _nameController,
          maxLength: 25,
          autofocus: true,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
          decoration: InputDecoration(
            hintText: 'Enter your name...',
            hintStyle: const TextStyle(color: Colors.white30),
            prefixIcon: const Icon(Icons.person_rounded, color: AppColors.goldCoin),
            filled: true,
            fillColor: const Color(0xFF0E2C22),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.gemEmerald, width: 1.5),
            ),
            counterStyle: const TextStyle(color: Colors.white38),
          ),
        ),
      ],
    );
  }

  Widget _buildStepPhoto(List<String> feedPhotos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Set Your Profile Picture',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Upload a photo from your device or select a Royal avatar. You can also set a profile pic later from your feed photos.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 24),
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomAvatar(
                imageUrl: _avatarUrl,
                fallbackName: _nameController.text.isNotEmpty
                    ? _nameController.text
                    : 'RC',
                radius: 56,
                hasVipFrame: true,
              ),
              if (_isUploading)
                Container(
                  width: 112,
                  height: 112,
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(color: AppColors.goldCoin),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: ElevatedButton.icon(
            onPressed: _isUploading ? null : _pickAndUploadAvatar,
            icon: const Icon(Icons.upload_rounded, size: 18),
            label: Text(
              _isUploading ? 'Uploading Photo...' : 'Upload Profile Photo',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF143C2F),
              foregroundColor: AppColors.gemEmerald,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: AppColors.gemEmerald),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Or Choose Royal Preset Avatar',
          style: TextStyle(
              color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 54,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: EditProfileSheet.presetAvatars.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, index) {
              final url = EditProfileSheet.presetAvatars[index];
              final isSel = _avatarUrl == url;
              return GestureDetector(
                onTap: () => setState(() => _avatarUrl = url),
                child: CustomAvatar(
                  imageUrl: url,
                  fallbackName: 'RC',
                  radius: 25,
                  hasVipFrame: isSel,
                ),
              );
            },
          ),
        ),
        if (feedPhotos.isNotEmpty) ...[
          const SizedBox(height: 22),
          const Text(
            'Choose from Your Feed Photos',
            style: TextStyle(
                color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: feedPhotos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final url = feedPhotos[index];
                final isSel = _avatarUrl == url;
                return GestureDetector(
                  onTap: () => setState(() => _avatarUrl = url),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSel ? AppColors.gemEmerald : Colors.white24,
                        width: isSel ? 2.5 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: MomentMediaImage(source: url, fit: BoxFit.cover),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStepDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Personal Details',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Set your birthday, gender, country, language, and optional bio.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white60, fontSize: 13),
        ),
        const SizedBox(height: 20),

        // Interactive Birthday Date Picker Card
        const Text('Birthday',
            style: TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final now = DateTime.now();
            final maxDate = DateTime(now.year - 16, now.month, now.day);
            final initial = _selectedBirthday.isAfter(maxDate)
                ? maxDate
                : _selectedBirthday;
            final picked = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: DateTime(1950, 1, 1),
              lastDate: maxDate,
              builder: (ctx, child) => Theme(
                data: ThemeData.dark().copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: AppColors.gemEmerald,
                    onPrimary: Colors.black,
                    surface: Color(0xFF0A241D),
                    onSurface: Colors.white,
                  ),
                ),
                child: child!,
              ),
            );
            if (picked != null && mounted) {
              setState(() {
                _selectedBirthday = picked;
                _selectedAge = _calculateAge(picked);
              });
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0E2C22),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                const Icon(Icons.cake_rounded,
                    color: AppColors.goldCoin, size: 19),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _formatBirthday(_selectedBirthday),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.gemEmerald.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$_selectedAge yrs',
                    style: const TextStyle(
                      color: AppColors.gemEmerald,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.calendar_month_rounded,
                    color: Colors.white54, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Country / Region',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _showCountryPicker,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E2C22),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        children: [
                          Text(_selectedCountryFlag,
                              style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedCountry,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down,
                              color: AppColors.goldCoin),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Language',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _showLanguagePicker,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E2C22),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.translate_rounded,
                              color: AppColors.gemCyan, size: 17),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedLanguage,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down,
                              color: AppColors.goldCoin),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  _genderBtn('♂ Male', const Color(0xFF38BDF8)),
                  const SizedBox(width: 8),
                  _genderBtn('♀ Female', const Color(0xFFF472B6)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0E2C22),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove,
                        color: Colors.white70, size: 16),
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      if (_selectedAge > 16) setState(() => _selectedAge--);
                    },
                  ),
                  Text(
                    '$_selectedAge yrs',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, color: Colors.white70, size: 16),
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      if (_selectedAge < 80) setState(() => _selectedAge++);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Personal Bio / Status (Optional)',
            style: TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 6),
        TextField(
          controller: _bioController,
          maxLines: 3,
          maxLength: 120,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Share a bit about yourself (e.g. Voice host | Gamer)...',
            hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
            filled: true,
            fillColor: const Color(0xFF0E2C22),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            counterStyle: const TextStyle(color: Colors.white38),
          ),
        ),
      ],
    );
  }

  Widget _genderBtn(String label, Color accent) {
    final isSel = _selectedGender == label;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedGender = label),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: isSel
                ? accent.withValues(alpha: 0.25)
                : const Color(0xFF0E2C22),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSel ? accent : Colors.white24),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSel ? Colors.white : Colors.white60,
              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}
