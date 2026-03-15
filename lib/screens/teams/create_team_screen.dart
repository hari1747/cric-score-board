import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../config/app_colors.dart';
import '../../services/team_service.dart';
import '../../main.dart';

class CreateTeamScreen extends StatefulWidget {
  const CreateTeamScreen({super.key});

  @override
  State<CreateTeamScreen> createState() => _CreateTeamScreenState();
}

class _CreateTeamScreenState extends State<CreateTeamScreen> {
  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  final _teamService = TeamService();
  File? _teamImage;
  bool _isLoading = false;

  Future<void> _pickTeamImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked != null) {
      setState(() => _teamImage = File(picked.path));
    }
  }

  Future<void> _createTeam() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter a team name'),
            backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? logoUrl;

      // Upload team logo if one was selected
      if (_teamImage != null) {
        final userId = supabase.auth.currentUser!.id;
        final bytes = await _teamImage!.readAsBytes();
        final ext = _teamImage!.path.split('.').last.toLowerCase();
        final mimeType = ext == 'png' ? 'image/png' : 'image/jpeg';
        final fileName =
            'teams/${userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        await supabase.storage.from('avatars').uploadBinary(
              fileName,
              bytes,
              fileOptions: FileOptions(upsert: true, contentType: mimeType),
            );
        logoUrl = supabase.storage.from('avatars').getPublicUrl(fileName);
      }

      await _teamService.createTeam(
        name: _nameController.text.trim(),
        city: _cityController.text.trim().isEmpty
            ? null
            : _cityController.text.trim(),
        logo: logoUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Team created successfully! 🎉'),
              backgroundColor: AppColors.primary),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0,
        title: const Text('Create Team',
            style:
                TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Team logo picker
            Center(
              child: GestureDetector(
                onTap: _pickTeamImage,
                child: Stack(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                        ),
                        image: _teamImage != null
                            ? DecorationImage(
                                image: FileImage(_teamImage!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _teamImage == null
                          ? Center(
                              child: ValueListenableBuilder(
                                valueListenable: _nameController,
                                builder: (_, __, ___) => Text(
                                  _nameController.text.isEmpty
                                      ? '🏏'
                                      : _nameController.text[0].toUpperCase(),
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: _nameController.text.isEmpty
                                        ? 36
                                        : 42,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            )
                          : null,
                    ),
                    // Camera badge
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.camera_alt,
                            color: Colors.white, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Tap to add team logo',
                style: TextStyle(color: AppColors.textHint, fontSize: 12),
              ),
            ),

            const SizedBox(height: 28),

            _buildLabel('Team Name *'),
            const SizedBox(height: 8),
            _buildField(_nameController, 'e.g. Mumbai Warriors', Icons.group),

            const SizedBox(height: 20),

            _buildLabel('City'),
            const SizedBox(height: 8),
            _buildField(_cityController, 'e.g. Mumbai', Icons.location_city),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _createTeam,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Create Team',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(label,
        style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
            letterSpacing: 1));
  }

  Widget _buildField(
      TextEditingController controller, String hint, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        color: AppColors.borderLight,
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: AppColors.textHint),
          prefixIcon: Icon(icon, color: AppColors.textHint, size: 20),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }
}
