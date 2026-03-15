import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../config/app_colors.dart';
import '../../models/team_model.dart';
import '../../services/team_service.dart';
import '../../main.dart';
import '../search/user_status_screen.dart';

class TeamDetailScreen extends StatefulWidget {
  final TeamModel team;
  const TeamDetailScreen({super.key, required this.team});

  @override
  State<TeamDetailScreen> createState() => _TeamDetailScreenState();
}

class _TeamDetailScreenState extends State<TeamDetailScreen> {
  final _teamService = TeamService();
  bool _isCreator = false;
  bool _isAdmin = false;

  late String _teamName;
  late String? _teamCity;
  late String? _teamLogo;

  late Future<List<Map<String, dynamic>>> _squadFuture;

  @override
  void initState() {
    super.initState();
    final currentUserId = supabase.auth.currentUser?.id;
    _isCreator = widget.team.createdBy == currentUserId;
    _teamName = widget.team.name;
    _teamCity = widget.team.city;
    _teamLogo = widget.team.logo;
    _squadFuture = _teamService.getTeamPlayers(widget.team.id);
    _loadAdminStatus();
  }

  Future<void> _loadAdminStatus() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;
      final res = await supabase
          .from('profiles')
          .select('is_admin')
          .eq('id', userId)
          .maybeSingle();
      if (mounted) {
        setState(() => _isAdmin = res?['is_admin'] == true);
      }
    } catch (_) {}
  }

  void _refreshSquad() {
    setState(() {
      _squadFuture = _teamService.getTeamPlayers(widget.team.id);
    });
  }

  bool get _canManageTeam => _isCreator || _isAdmin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0,
        title: Text(
          _teamName,
          style: const TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        actions: [
          if (_canManageTeam) ...[
            IconButton(
              icon: const Icon(Icons.person_add, color: AppColors.primary),
              onPressed: _showAddPlayerSheet,
              tooltip: 'Add Player',
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert,
                  color: AppColors.textPrimary),
              color: AppColors.navyCard,
              onSelected: (value) {
                if (value == 'edit') _showEditTeamSheet();
                if (value == 'delete') _confirmDeleteTeam();
              },
              itemBuilder: (_) => [
                if (_isCreator)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined,
                            color: AppColors.textSecondary, size: 20),
                        SizedBox(width: 12),
                        Text('Edit Team',
                            style: TextStyle(color: AppColors.textPrimary)),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline,
                          color: AppColors.error, size: 20),
                      SizedBox(width: 12),
                      Text('Delete Team',
                          style: TextStyle(color: AppColors.error)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _squadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child:
                  CircularProgressIndicator(color: AppColors.primary),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.error, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load squad:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.error, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _refreshSquad,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final players = snapshot.data ?? [];

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              // Team Header
              Container(
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.2),
                        image: _teamLogo != null
                            ? DecorationImage(
                                image: NetworkImage(_teamLogo!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _teamLogo == null
                          ? Center(
                              child: Text(
                                _teamName[0].toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _teamName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    if (_teamCity != null)
                      Text(
                        _teamCity!,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 14,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                          child: Text(
                            '${players.length} Players',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_isAdmin && !_isCreator) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.shield,
                                    color: Colors.white, size: 14),
                                SizedBox(width: 4),
                                Text(
                                  'Admin',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Players List header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Squad',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (_canManageTeam)
                      GestureDetector(
                        onTap: _showAddPlayerSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color:
                                AppColors.primary.withValues(alpha: 0.15),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.add,
                                  color: AppColors.primary, size: 16),
                              SizedBox(width: 4),
                              Text(
                                'Add Player',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (players.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        const Text('👥',
                            style: TextStyle(fontSize: 48)),
                        const SizedBox(height: 12),
                        Text(
                          'No players yet!\nTap + Add Player to add squad members.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textHint,
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...players.asMap().entries.map(
                      (entry) => _buildPlayerCard(
                        entry.value,
                        entry.key + 1,
                      ),
                    ),

              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPlayerCard(Map<String, dynamic> player, int index) {
    final profile = player['profiles'];
    final bool playerIsAdmin = profile?['is_admin'] == true;
    final bool isOwner = player['user_id'] == widget.team.createdBy;

    return GestureDetector(
      onTap: () {
        final playerId = profile?['id'] as String?;
        if (playerId != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserStatusScreen(userId: playerId),
            ),
          );
        }
      },
      onLongPress: _isAdmin ? () => _showAdminOptions(player) : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: AppColors.cardBg,
          border: Border.all(
            color: playerIsAdmin
                ? AppColors.adminColor.withValues(alpha: 0.4)
                : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            // Jersey number
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.borderLight,
              ),
              child: Center(
                child: Text(
                  '${player['jersey_number'] ?? index}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Avatar
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.2),
                image: profile?['profile_photo'] != null
                    ? DecorationImage(
                        image: NetworkImage(profile['profile_photo']),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: profile?['profile_photo'] == null
                  ? Center(
                      child: Text(
                        profile?['full_name']?[0]?.toUpperCase() ?? '?',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),

            // Name & role
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          profile?['full_name'] ?? 'Unknown Player',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (playerIsAdmin) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: AppColors.adminColor
                                .withValues(alpha: 0.15),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shield,
                                  size: 10,
                                  color: AppColors.adminColor),
                              SizedBox(width: 2),
                              Text(
                                'Admin',
                                style: TextStyle(
                                  color: AppColors.adminColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '@${profile?['username'] ?? ''}',
                    style: const TextStyle(
                      color: AppColors.textHint,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Owner / Member badge
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: isOwner
                    ? AppColors.primary.withValues(alpha: 0.15)
                    : AppColors.borderLight,
              ),
              child: Text(
                isOwner ? 'Owner' : 'Member',
                style: TextStyle(
                  color: isOwner
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            // Remove button (for creator or admin)
            if (_canManageTeam) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _removePlayer(player['id']),
                child: Icon(
                  Icons.remove_circle_outline,
                  color: AppColors.error.withValues(alpha: 0.6),
                  size: 20,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }


  // ── Admin options (long press) ─────────────────────────────────────

  void _showAdminOptions(Map<String, dynamic> player) {
    final profile = player['profiles'];
    final playerName = profile?['full_name'] ?? 'this player';
    final playerId = profile?['id'] as String?;
    final playerIsAdmin = profile?['is_admin'] == true;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.navyCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              playerName,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '@${profile?['username'] ?? ''}',
              style: const TextStyle(
                  color: AppColors.textHint, fontSize: 13),
            ),
            const SizedBox(height: 20),

            // Make Admin option
            if (!playerIsAdmin && playerId != null)
              _adminOption(
                icon: Icons.shield_outlined,
                iconColor: AppColors.adminColor,
                label: 'Make Admin',
                subtitle: 'Grant admin access to this player',
                onTap: () {
                  Navigator.pop(context);
                  _confirmMakeAdmin(playerId, playerName);
                },
              ),

            if (playerIsAdmin)
              _adminOption(
                icon: Icons.shield,
                iconColor: AppColors.textHint,
                label: 'Already an Admin',
                subtitle: 'This player already has admin access',
                onTap: null,
              ),

            const SizedBox(height: 8),

            // Remove from team option
            _adminOption(
              icon: Icons.remove_circle_outline,
              iconColor: AppColors.error,
              label: 'Remove from Team',
              subtitle: 'Remove this player from $_teamName',
              onTap: () {
                Navigator.pop(context);
                _removePlayer(player['id']);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _adminOption({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: onTap != null ? AppColors.borderLight : Colors.transparent,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor.withValues(alpha: 0.12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: onTap != null
                          ? AppColors.textPrimary
                          : AppColors.textHint,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        color: AppColors.textHint, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmMakeAdmin(
      String playerId, String playerName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        title: const Text(
          'Make Admin',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Grant admin access to $playerName?\n\nAdmins can manage all teams and matches.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.adminColor),
            child: const Text('Make Admin',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _teamService.makeUserAdmin(playerId);
        _refreshSquad();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$playerName is now an Admin!'),
              backgroundColor: AppColors.adminColor,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed: $e'),
                backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  Future<void> _confirmDeleteTeam() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        title: const Text(
          'Delete Team',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete "$_teamName"?\nThis cannot be undone.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _teamService.deleteTeam(widget.team.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$_teamName deleted'),
              backgroundColor: AppColors.error,
            ),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed to delete: $e'),
                backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  Future<void> _removePlayer(String teamPlayerId) async {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        title: const Text(
          'Remove Player',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove this player from $_teamName?',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await supabase
                  .from('team_players')
                  .delete()
                  .eq('id', teamPlayerId);
              _refreshSquad();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error),
            child: const Text('Remove',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  // ── Edit Team ─────────────────────────────────────────────────────────────

  void _showEditTeamSheet() {
    final nameCtrl = TextEditingController(text: _teamName);
    final cityCtrl = TextEditingController(text: _teamCity ?? '');
    File? pickedLogoFile;
    String? currentLogoUrl = _teamLogo;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) {
          bool isSaving = false;

          Future<void> pickLogo() async {
            final picker = ImagePicker();
            final picked = await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 70,
            );
            if (picked != null) {
              setModalState(() => pickedLogoFile = File(picked.path));
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.navyCard,
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(20)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Edit Team',
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 20),

                  // Team logo picker
                  Center(
                    child: GestureDetector(
                      onTap: pickLogo,
                      child: Stack(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.primary,
                                  AppColors.primaryDark
                                ],
                              ),
                              image: pickedLogoFile != null
                                  ? DecorationImage(
                                      image: FileImage(pickedLogoFile!),
                                      fit: BoxFit.cover,
                                    )
                                  : currentLogoUrl != null
                                      ? DecorationImage(
                                          image:
                                              NetworkImage(currentLogoUrl!),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                            ),
                            child: (pickedLogoFile == null &&
                                    currentLogoUrl == null)
                                ? Center(
                                    child: Text(
                                      _teamName[0].toUpperCase(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primary,
                                border: Border.all(
                                    color: AppColors.navyCard, width: 2),
                              ),
                              child: const Icon(Icons.camera_alt,
                                  color: Colors.white, size: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Center(
                    child: Text('Tap to change logo',
                        style: TextStyle(
                            color: AppColors.textHint, fontSize: 11)),
                  ),
                  const SizedBox(height: 16),

                  _editField(
                      nameCtrl, 'Team Name *', Icons.group_outlined),
                  const SizedBox(height: 12),
                  _editField(cityCtrl, 'City (optional)',
                      Icons.location_city_outlined),
                  const SizedBox(height: 28),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              final newName = nameCtrl.text.trim();
                              if (newName.isEmpty) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Team name cannot be empty'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                                return;
                              }
                              setModalState(() => isSaving = true);
                              try {
                                String? newLogoUrl = currentLogoUrl;
                                if (pickedLogoFile != null) {
                                  final bytes =
                                      await pickedLogoFile!.readAsBytes();
                                  final ext = pickedLogoFile!.path
                                      .split('.')
                                      .last
                                      .toLowerCase();
                                  final mimeType = ext == 'png'
                                      ? 'image/png'
                                      : 'image/jpeg';
                                  final userId =
                                      supabase.auth.currentUser!.id;
                                  final fileName =
                                      'teams/${userId}_${widget.team.id}.$ext';
                                  await supabase.storage
                                      .from('avatars')
                                      .uploadBinary(
                                        fileName,
                                        bytes,
                                        fileOptions: FileOptions(
                                            upsert: true,
                                            contentType: mimeType),
                                      );
                                  newLogoUrl = supabase.storage
                                      .from('avatars')
                                      .getPublicUrl(fileName);
                                }

                                final newCity =
                                    cityCtrl.text.trim().isEmpty
                                        ? null
                                        : cityCtrl.text.trim();
                                await _teamService.updateTeam(
                                  teamId: widget.team.id,
                                  name: newName,
                                  city: newCity,
                                  logo: newLogoUrl,
                                );
                                if (mounted) {
                                  setState(() {
                                    _teamName = newName;
                                    _teamCity = newCity;
                                    _teamLogo = newLogoUrl;
                                  });
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text('Team updated ✓'),
                                      backgroundColor: AppColors.success,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => isSaving = false);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to update: $e'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _editField(
      TextEditingController ctrl, String label, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.borderLight,
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: ctrl,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle:
              const TextStyle(color: AppColors.textHint, fontSize: 13),
          prefixIcon:
              Icon(icon, color: AppColors.textHint, size: 18),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  void _showAddPlayerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.navyCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddPlayerSheet(
        teamId: widget.team.id,
        onPlayerAdded: _refreshSquad,
      ),
    );
  }
}

// ── Add Player Bottom Sheet ───────────────────────────────────────────────────

class _AddPlayerSheet extends StatefulWidget {
  final String teamId;
  final VoidCallback onPlayerAdded;

  const _AddPlayerSheet({
    required this.teamId,
    required this.onPlayerAdded,
  });

  @override
  State<_AddPlayerSheet> createState() => _AddPlayerSheetState();
}

class _AddPlayerSheetState extends State<_AddPlayerSheet> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  int? _jerseyNumber;

  Future<void> _searchPlayers(String query) async {
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }

    setState(() => _isSearching = true);
    try {
      final results = await supabase
          .from('profiles')
          .select()
          .or('full_name.ilike.%$query%,username.ilike.%$query%')
          .limit(10);

      final existing = await supabase
          .from('team_players')
          .select('user_id')
          .eq('team_id', widget.teamId);

      final existingIds =
          (existing as List).map((e) => e['user_id']).toList();

      setState(() {
        _searchResults = (results as List)
            .cast<Map<String, dynamic>>()
            .where((p) => !existingIds.contains(p['id']))
            .toList();
      });
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _addPlayer(Map<String, dynamic> player) async {
    try {
      await supabase.from('team_players').insert({
        'team_id': widget.teamId,
        'user_id': player['id'],
        'role': 'Player',
        'jersey_number': _jerseyNumber,
      });

      widget.onPlayerAdded();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${player['full_name']} added to team! 🎉'),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Add Player',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close,
                      color: AppColors.textHint),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Search field
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppColors.borderLight,
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: _searchController,
                style:
                    const TextStyle(color: AppColors.textPrimary),
                onChanged: _searchPlayers,
                decoration: const InputDecoration(
                  hintText: 'Search by name or username...',
                  hintStyle: TextStyle(color: AppColors.textHint),
                  prefixIcon:
                      Icon(Icons.search, color: AppColors.textHint),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Search results
            if (_isSearching)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(
                      color: AppColors.primary),
                ),
              )
            else if (_searchResults.isNotEmpty)
              Container(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _searchResults.length,
                  itemBuilder: (_, index) {
                    final player = _searchResults[index];
                    return ListTile(
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary
                              .withValues(alpha: 0.2),
                        ),
                        child: Center(
                          child: Text(
                            player['full_name']?[0]
                                    ?.toUpperCase() ??
                                '?',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                      title: Text(
                        player['full_name'] ?? '',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '@${player['username'] ?? ''} • ${player['playing_role'] ?? 'Player'}',
                        style: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 12),
                      ),
                      trailing: ElevatedButton(
                        onPressed: () => _addPlayer(player),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12),
                        ),
                        child: const Text(
                          'Add',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              )
            else if (_searchController.text.isNotEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'No players found',
                    style: TextStyle(color: AppColors.textHint),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
