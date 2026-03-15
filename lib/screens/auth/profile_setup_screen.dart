import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import '../../main.dart';
import '../home/home_screen.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();

  String? _selectedGender;
  String? _selectedBattingStyle;
  String? _selectedBowlingStyle;
  String? _selectedBloodGroup;
  bool _isBloodDonor = false;
  DateTime? _selectedDOB;
  File? _profileImage;
  bool _isLoading = false;
  bool _isLoadingProfile = true;
  bool _isEditMode = false;
  String? _existingPhotoUrl;

  final String _email = supabase.auth.currentUser?.email ?? '';

  final List<String> _genders = ['Male', 'Female', 'Other'];

  final List<String> _battingStyles = [
    'Right Hand Bat',
    'Left Hand Bat',
  ];

  final List<String> _bowlingStyles = [
    'Right Arm Fast',
    'Right Arm Medium',
    'Right Arm Spin',
    'Left Arm Fast',
    'Left Arm Medium',
    'Left Arm Spin',
  ];

  final List<String> _bloodGroups = [
    'A+', 'A−', 'B+', 'B−', 'AB+', 'AB−', 'O+', 'O−',
  ];

  @override
  void initState() {
    super.initState();
    _loadExistingProfile();
  }

  /// Loads the current user's profile from Supabase and pre-fills all fields.
  Future<void> _loadExistingProfile() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) {
        if (mounted) setState(() => _isLoadingProfile = false);
        return;
      }
      final data = await supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (!mounted) return;
      if (data != null) {
        _nameController.text = data['full_name'] as String? ?? '';
        _usernameController.text = data['username'] as String? ?? '';
        _phoneController.text = data['phone'] as String? ?? '';
        _cityController.text = data['city'] as String? ?? '';
        _selectedGender = data['gender'] as String?;
        _selectedBattingStyle = data['batting_style'] as String?;
        _selectedBowlingStyle = data['bowling_style'] as String?;
        _selectedBloodGroup = data['blood_group'] as String?;
        _isBloodDonor = (data['is_blood_donor'] as bool?) ?? false;
        _existingPhotoUrl = data['profile_photo'] as String?;
        if (data['dob'] != null) {
          try {
            _selectedDOB = DateTime.parse(data['dob'] as String);
          } catch (_) {}
        }
        _isEditMode = true;
      }
    } catch (e) {
      debugPrint('Load profile error: $e');
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked != null) {
      setState(() => _profileImage = File(picked.path));
    }
  }

  Future<void> _pickDOB() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18),
      firstDate: DateTime(1950),
      lastDate: DateTime(now.year - 5),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.adminColor,
              surface: AppColors.scoringBg,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _selectedDOB = picked);
  }

  Future<void> _saveProfile() async {
    if (_nameController.text.isEmpty ||
        _usernameController.text.isEmpty ||
        _phoneController.text.isEmpty) {
      _showError('Please fill in all required fields');
      return;
    }

    if (_selectedGender == null) {
      _showError('Please select your gender');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final userId = supabase.auth.currentUser!.id;
      // Preserve the existing photo; only replace if a new one is picked.
      String? photoUrl = _existingPhotoUrl;

      // Upload new profile photo if user picked one
      if (_profileImage != null) {
        final bytes = await _profileImage!.readAsBytes();
        final ext = _profileImage!.path.split('.').last.toLowerCase();
        final mimeType = ext == 'png' ? 'image/png' : 'image/jpeg';
        final fileName = '$userId.$ext';
        await supabase.storage.from('avatars').uploadBinary(
              fileName,
              bytes,
              fileOptions: FileOptions(upsert: true, contentType: mimeType),
            );
        photoUrl = supabase.storage.from('avatars').getPublicUrl(fileName);
      }

      final profileData = {
        'full_name': _nameController.text.trim(),
        'username': _usernameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'city': _cityController.text.trim(),
        'dob': _selectedDOB?.toIso8601String(),
        'gender': _selectedGender,
        'batting_style': _selectedBattingStyle,
        'bowling_style': _selectedBowlingStyle,
        'blood_group': _selectedBloodGroup,
        'is_blood_donor': _isBloodDonor,
        'profile_photo': photoUrl,
      };

      if (_isEditMode) {
        // Update only profile fields — preserves is_admin and other flags
        await supabase.from('profiles').update(profileData).eq('id', userId);
      } else {
        // New profile — insert with id
        await supabase.from('profiles').insert({...profileData, 'id': userId});
      }

      if (mounted) {
        if (_isEditMode) {
          // Editing existing profile — just go back to the profile screen
          Navigator.of(context).pop();
        } else {
          // First-time setup — navigate to home
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        }
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show spinner while loading existing profile data
    if (_isLoadingProfile) {
      return const Scaffold(
        backgroundColor: AppColors.scoringBg,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.adminColor),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.scoringBg,
      body: CustomScrollView(
        slivers: [
          // App Bar with profile photo
          SliverAppBar(
            expandedHeight: 200,
            backgroundColor: AppColors.scoringBg,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.scoringBg, AppColors.darkScaffoldBg],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 40),

                    // Profile photo
                    GestureDetector(
                      onTap: _pickImage,
                      child: Stack(
                        children: [
                          Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.adminColor,
                                  AppColors.adminColorDark
                                ],
                              ),
                              border: Border.all(
                                color: AppColors.adminColor,
                                width: 2,
                              ),
                              image: _profileImage != null
                                  ? DecorationImage(
                                      image: FileImage(_profileImage!),
                                      fit: BoxFit.cover,
                                    )
                                  : _existingPhotoUrl != null
                                      ? DecorationImage(
                                          image: NetworkImage(_existingPhotoUrl!),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                            ),
                            child: _profileImage == null && _existingPhotoUrl == null
                                ? const Center(
                                    child: Text(
                                      '🏏',
                                      style: TextStyle(fontSize: 40),
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.adminColor,
                                border: Border.all(
                                  color: AppColors.darkScaffoldBg,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),
                    const Text(
                      'Tap to add photo',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            title: Text(
              _isEditMode ? 'Edit Profile' : 'Complete Profile',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          // Form fields
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Personal Info Section
                  _buildSectionTitle('Personal Information'),
                  const SizedBox(height: 16),

                  // Full Name
                  _buildLabel('Full Name *'),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _nameController,
                    hint: 'Enter your full name',
                    icon: Icons.person_outline,
                  ),
                  const SizedBox(height: 16),

                  // Username
                  _buildLabel('Username *'),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _usernameController,
                    hint: 'Choose a unique username',
                    icon: Icons.alternate_email,
                  ),
                  const SizedBox(height: 16),

                  // Email (read only)
                  _buildLabel('Email'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border:
                          Border.all(color: Colors.white.withOpacity(0.05)),
                      color: Colors.white.withOpacity(0.03),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.email_outlined,
                            color: Colors.white24, size: 20),
                        const SizedBox(width: 12),
                        Text(
                          _email,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.4),
                            fontSize: 15,
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.lock_outline,
                            color: Colors.white24, size: 16),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Phone
                  _buildLabel('Phone Number *'),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _phoneController,
                    hint: 'Enter your phone number',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),

                  // Date of Birth
                  _buildLabel('Date of Birth'),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _pickDOB,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withOpacity(0.1)),
                        color: Colors.white.withOpacity(0.05),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_outlined,
                              color: Colors.white38, size: 20),
                          const SizedBox(width: 12),
                          Text(
                            _selectedDOB == null
                                ? 'Select your date of birth'
                                : '${_selectedDOB!.day}/${_selectedDOB!.month}/${_selectedDOB!.year}',
                            style: TextStyle(
                              color: _selectedDOB == null
                                  ? Colors.white.withOpacity(0.3)
                                  : Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Gender
                  _buildLabel('Gender *'),
                  const SizedBox(height: 8),
                  _buildDropdown(
                    value: _selectedGender,
                    hint: 'Select your gender',
                    icon: Icons.person_outlined,
                    items: _genders,
                    onChanged: (val) =>
                        setState(() => _selectedGender = val),
                  ),
                  const SizedBox(height: 16),

                  // City
                  _buildLabel('City'),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _cityController,
                    hint: 'Enter your city',
                    icon: Icons.location_city_outlined,
                  ),

                  const SizedBox(height: 32),

                  // Cricket Info Section
                  _buildSectionTitle('Cricket Information'),
                  const SizedBox(height: 16),

                  // Batting Style
                  _buildLabel('Batting Style'),
                  const SizedBox(height: 8),
                  _buildDropdown(
                    value: _selectedBattingStyle,
                    hint: 'Select batting style',
                    icon: Icons.sports_cricket_outlined,
                    items: _battingStyles,
                    onChanged: (val) =>
                        setState(() => _selectedBattingStyle = val),
                  ),
                  const SizedBox(height: 16),

                  // Bowling Style
                  _buildLabel('Bowling Style'),
                  const SizedBox(height: 8),
                  _buildDropdown(
                    value: _selectedBowlingStyle,
                    hint: 'Select bowling style',
                    icon: Icons.sports_cricket_outlined,
                    items: _bowlingStyles,
                    onChanged: (val) =>
                        setState(() => _selectedBowlingStyle = val),
                  ),

                  const SizedBox(height: 32),

                  // Health Info Section
                  _buildSectionTitle('Health Information'),
                  const SizedBox(height: 16),

                  // Blood Group
                  _buildLabel('Blood Group'),
                  const SizedBox(height: 8),
                  _buildDropdown(
                    value: _selectedBloodGroup,
                    hint: 'Select your blood group',
                    icon: Icons.bloodtype_outlined,
                    items: _bloodGroups,
                    onChanged: (val) =>
                        setState(() => _selectedBloodGroup = val),
                  ),
                  const SizedBox(height: 16),

                  // Blood Donor Toggle
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: _isBloodDonor
                              ? Colors.red.withOpacity(0.4)
                              : Colors.white.withOpacity(0.1)),
                      color: _isBloodDonor
                          ? Colors.red.withOpacity(0.07)
                          : Colors.white.withOpacity(0.05),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isBloodDonor
                                ? Colors.red.withOpacity(0.15)
                                : Colors.white.withOpacity(0.06),
                          ),
                          child: Center(
                            child: Text(
                              '🩸',
                              style: TextStyle(
                                  fontSize: _isBloodDonor ? 20 : 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Willing to Donate Blood?',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Help save lives when needed',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isBloodDonor,
                          onChanged: (val) =>
                              setState(() => _isBloodDonor = val),
                          activeColor: Colors.red,
                          activeTrackColor: Colors.red.withOpacity(0.3),
                          inactiveThumbColor: Colors.white38,
                          inactiveTrackColor:
                              Colors.white.withOpacity(0.1),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.adminColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _isEditMode ? 'Save Changes' : "Let's Play Cricket! 🏏",
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: AppColors.adminColor,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.white.withOpacity(0.5),
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
        color: Colors.white.withOpacity(0.05),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
          prefixIcon: Icon(icon, color: Colors.white38, size: 20),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String? value,
    required String hint,
    required IconData icon,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
        color: Colors.white.withOpacity(0.05),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: Row(
            children: [
              Icon(icon, color: Colors.white38, size: 20),
              const SizedBox(width: 12),
              Text(
                hint,
                style:
                    TextStyle(color: Colors.white.withOpacity(0.3)),
              ),
            ],
          ),
          dropdownColor: AppColors.scoringBg,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down,
              color: Colors.white38),
          items: items
              .map((item) => DropdownMenuItem(
                    value: item,
                    child: Text(
                      item,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ))
              .toList(),
          onChanged: onChanged,
          selectedItemBuilder: (context) => items
              .map((item) => Row(
                    children: [
                      Icon(icon, color: Colors.white38, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        item,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ))
              .toList(),
        ),
      ),
    );
  }
}