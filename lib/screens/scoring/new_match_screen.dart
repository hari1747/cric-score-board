import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/scoring_service.dart';
import '../../services/team_service.dart';
import '../../models/team_model.dart';
import '../../config/app_colors.dart';
import 'toss_screen.dart';

class NewMatchScreen extends StatefulWidget {
  const NewMatchScreen({super.key});

  @override
  State<NewMatchScreen> createState() => _NewMatchScreenState();
}

class _NewMatchScreenState extends State<NewMatchScreen> {
  final _scoringService = ScoringService();
  final _teamService = TeamService();
  final _oversController = TextEditingController();
  final _powerPlayController = TextEditingController();
  final _cityController = TextEditingController();
  final _groundController = TextEditingController();

  TeamModel? _team1;
  TeamModel? _team2;
  String _matchType = 'normal';
  String _ballType = 'Tennis';
  DateTime _matchDateTime = DateTime.now();
  bool _isLoading = false;

  // ── Squad state ───────────────────────────────────────────────────────
  List<Map<String, dynamic>> _team1Players = [];
  List<Map<String, dynamic>> _team2Players = [];
  Set<String> _team1SelectedIds = {}; // user_ids chosen for team1 squad
  Set<String> _team2SelectedIds = {}; // user_ids chosen for team2 squad
  bool _loadingTeam1Players = false;
  bool _loadingTeam2Players = false;

  static const _gold = AppColors.tournament;

  final List<Map<String, String>> _matchTypes = [
    {'key': 'normal', 'label': 'Limited Overs'},
    {'key': 'box', 'label': 'Box/Turf Cricket'},
  ];

  final List<String> _ballTypes = ['Tennis', 'Leather', 'Other'];

  @override
  void dispose() {
    _oversController.dispose();
    _powerPlayController.dispose();
    _cityController.dispose();
    _groundController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _matchDateTime,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
        data: ThemeData.light().copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            surface: AppColors.cardBg,
          ),
        ),
        child: child!,
      ),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_matchDateTime),
      builder: (ctx, child) => Theme(
        data: ThemeData.light().copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            surface: AppColors.cardBg,
          ),
        ),
        child: child!,
      ),
    );
    if (time == null) return;
    setState(() {
      _matchDateTime = DateTime(
          date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  // ── Fetch all team players after a team is chosen ──────────────────
  Future<void> _fetchTeamPlayers(bool isTeam1, String teamId) async {
    if (isTeam1) {
      setState(() => _loadingTeam1Players = true);
    } else {
      setState(() => _loadingTeam2Players = true);
    }
    try {
      final players = await _teamService.getTeamPlayers(teamId);
      setState(() {
        if (isTeam1) {
          _team1Players = players;
          // Pre-select all players by default
          _team1SelectedIds = players
              .map((p) => p['user_id'] as String)
              .toSet();
        } else {
          _team2Players = players;
          _team2SelectedIds = players
              .map((p) => p['user_id'] as String)
              .toSet();
        }
      });
    } catch (e) {
      debugPrint('Failed to fetch players: $e');
    } finally {
      if (mounted) {
        setState(() {
          if (isTeam1) {
            _loadingTeam1Players = false;
          } else {
            _loadingTeam2Players = false;
          }
        });
      }
    }
  }

  Future<void> _selectTeam(bool isTeam1) async {
    if (isTeam1) {
      // ── Team A: only the current user's teams ─────────────────────
      final teams = await _teamService.getMyTeams();
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.navyCard,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => Column(
          children: [
            _sheetHandle(),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Your Teams',
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
              ),
            ),
            Expanded(
              child: teams.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No teams found.\nCreate a team from the Teams tab first.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppColors.textSecondary, fontSize: 14),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: teams.length,
                      itemBuilder: (_, i) {
                        final team = teams[i];
                        return ListTile(
                          leading: _teamAvatar(team, 40),
                          title: Text(team.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary)),
                          subtitle: team.city != null
                              ? Text(team.city!,
                                  style: const TextStyle(
                                      color: AppColors.textSecondary, fontSize: 12))
                              : null,
                          onTap: () {
                            setState(() {
                              _team1 = team;
                              _team1Players = [];
                              _team1SelectedIds = {};
                            });
                            Navigator.pop(context);
                            _fetchTeamPlayers(true, team.id);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    } else {
      // ── Team B: searchable list of all teams ──────────────────────
      List<TeamModel> allTeams = await _teamService.getAllTeamsForMatch();
      List<TeamModel> filtered = List.from(allTeams);
      if (!mounted) return;
      final searchController = TextEditingController();
      showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.navyCard,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.75,
              child: Column(
                children: [
                  _sheetHandle(),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Select Opponent Team',
                          style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TextField(
                      controller: searchController,
                      autofocus: true,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search teams...',
                        hintStyle: const TextStyle(color: AppColors.textHint),
                        prefixIcon: const Icon(Icons.search,
                            color: AppColors.textHint),
                        filled: true,
                        fillColor: AppColors.borderLight,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (query) {
                        setSheetState(() {
                          filtered = allTeams
                              .where((t) => t.name
                                  .toLowerCase()
                                  .contains(query.toLowerCase()))
                              .toList();
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No teams found',
                                style: TextStyle(color: AppColors.textSecondary)))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final team = filtered[i];
                              return ListTile(
                                leading: _teamAvatar(team, 40),
                                title: Text(team.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary)),
                                subtitle: team.city != null
                                    ? Text(team.city!,
                                        style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12))
                                    : null,
                                onTap: () {
                                  setState(() {
                                    _team2 = team;
                                    _team2Players = [];
                                    _team2SelectedIds = {};
                                  });
                                  Navigator.pop(context);
                                  _fetchTeamPlayers(false, team.id);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }
  }

  // ── Squad picker ────────────────────────────────────────────────────
  void _showSquadPicker(bool isTeam1) {
    final players = isTeam1 ? _team1Players : _team2Players;
    final teamName = isTeam1 ? _team1?.name : _team2?.name;

    if (players.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No players found in this team. Add players first.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    // Work on a local copy so cancel doesn't change state
    final tempSelected = Set<String>.from(
        isTeam1 ? _team1SelectedIds : _team2SelectedIds);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navyCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final allSelected = tempSelected.length == players.length;

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              children: [
                _sheetHandle(),

                // Title row
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Select Squad',
                              style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800),
                            ),
                            Text(
                              teamName ?? '',
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      // Count badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: tempSelected.isEmpty
                              ? AppColors.borderLight
                              : _gold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: tempSelected.isEmpty
                                ? AppColors.border
                                : _gold.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          '${tempSelected.length} / ${players.length} selected',
                          style: TextStyle(
                            color: tempSelected.isEmpty
                                ? AppColors.textHint
                                : _gold,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Select All row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InkWell(
                    onTap: () {
                      setSheetState(() {
                        if (allSelected) {
                          tempSelected.clear();
                        } else {
                          tempSelected.addAll(
                              players.map((p) => p['user_id'] as String));
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: allSelected
                            ? AppColors.primary.withValues(alpha: 0.1)
                            : AppColors.borderLight,
                        border: Border.all(
                          color: allSelected
                              ? AppColors.primary.withValues(alpha: 0.4)
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            allSelected
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            color: allSelected ? AppColors.primary : AppColors.textHint,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Select All Players',
                            style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 14),
                          ),
                          const Spacer(),
                          Text(
                            '${players.length} players',
                            style: const TextStyle(
                                color: AppColors.textHint, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),
                const Divider(color: AppColors.borderLight, height: 1),

                // Player list
                Expanded(
                  child: ListView.builder(
                    itemCount: players.length,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemBuilder: (_, i) {
                      final player = players[i];
                      final profile = player['profiles'] as Map<String, dynamic>?;
                      final userId = player['user_id'] as String;
                      final name = profile?['full_name'] as String? ??
                          'Unknown Player';
                      final jersey = player['jersey_number'];
                      final initial =
                          name.isNotEmpty ? name[0].toUpperCase() : '?';
                      final isSelected = tempSelected.contains(userId);

                      return InkWell(
                        onTap: () {
                          setSheetState(() {
                            if (isSelected) {
                              tempSelected.remove(userId);
                            } else {
                              tempSelected.add(userId);
                            }
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary.withValues(alpha: 0.3)
                                  : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              // Avatar
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? AppColors.primary.withValues(alpha: 0.2)
                                      : AppColors.borderLight,
                                ),
                                child: Center(
                                  child: Text(
                                    initial,
                                    style: TextStyle(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Name + jersey
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14),
                                    ),
                                    if (jersey != null)
                                      Text(
                                        'Jersey #$jersey',
                                        style: const TextStyle(
                                            color: AppColors.textHint,
                                            fontSize: 12),
                                      ),
                                  ],
                                ),
                              ),

                              // Checkbox
                              Icon(
                                isSelected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: isSelected ? AppColors.primary : AppColors.border,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Confirm button
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      MediaQuery.of(context).padding.bottom + 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: tempSelected.isEmpty
                          ? null
                          : () {
                              setState(() {
                                if (isTeam1) {
                                  _team1SelectedIds =
                                      Set.from(tempSelected);
                                } else {
                                  _team2SelectedIds =
                                      Set.from(tempSelected);
                                }
                              });
                              Navigator.pop(context);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        disabledBackgroundColor: AppColors.borderLight,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        tempSelected.isEmpty
                            ? 'Select at least 1 player'
                            : 'Confirm Squad (${tempSelected.length})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _proceed(bool scheduleOnly) async {
    if (_team1 == null || _team2 == null) {
      _showError('Please select both teams');
      return;
    }
    if (_team1!.id == _team2!.id) {
      _showError('Please select different teams');
      return;
    }
    final overs = int.tryParse(_oversController.text.trim());
    if (overs == null || overs < 1 || overs > 100) {
      _showError('Please enter valid number of overs (1\u2013100)');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final powerPlay =
          int.tryParse(_powerPlayController.text.trim());
      final match = await _scoringService.createMatch(
        team1Id: _team1!.id,
        team2Id: _team2!.id,
        overs: overs,
        venue: _groundController.text.trim().isEmpty
            ? null
            : _groundController.text.trim(),
        city: _cityController.text.trim().isEmpty
            ? null
            : _cityController.text.trim(),
        matchDate: _matchDateTime,
        matchType: _matchType,
        ballType: _ballType,
        powerPlayOvers: powerPlay,
      );

      // Save squads if any players were specifically selected
      final matchId = match['id'] as String;
      if (_team1SelectedIds.isNotEmpty) {
        await _teamService.saveMatchSquad(
          matchId: matchId,
          teamId: _team1!.id,
          userIds: _team1SelectedIds.toList(),
        );
      }
      if (_team2SelectedIds.isNotEmpty) {
        await _teamService.saveMatchSquad(
          matchId: matchId,
          teamId: _team2!.id,
          userIds: _team2SelectedIds.toList(),
        );
      }

      if (!mounted) return;
      if (scheduleOnly) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Match scheduled!'),
              backgroundColor: AppColors.primary),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                TossScreen(matchId: matchId, team1: _team1!, team2: _team2!),
          ),
        );
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.error),
    );
  }

  Widget _sheetHandle() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
          color: AppColors.border, borderRadius: BorderRadius.circular(2)),
    );
  }

  Widget _teamAvatar(TeamModel? team, double size) {
    if (team == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.borderLight,
          border: Border.all(color: AppColors.border, width: 2),
        ),
        child: Icon(Icons.add, color: AppColors.textHint, size: size * 0.4),
      );
    }
    if (team.logo != null && team.logo!.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: team.logo!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (_, __) => _avatarFallback(team, size),
          errorWidget: (_, __, ___) => _avatarFallback(team, size),
        ),
      );
    }
    return _avatarFallback(team, size);
  }

  Widget _avatarFallback(TeamModel team, double size) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(
          team.name[0].toUpperCase(),
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: size * 0.38),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final day = days[dt.weekday - 1];
    final month = months[dt.month - 1];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour < 12 ? 'AM' : 'PM';
    return '$day, $month ${dt.day} ${dt.year} $hour:$minute $ampm';
  }

  // ── Build ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: Column(
        children: [
          // Header
          Container(
            color: AppColors.primary,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // AppBar row
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 4),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const Expanded(
                          child: Text('Start a match',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.help_outline,
                              color: Colors.white),
                          onPressed: () {},
                        ),
                        IconButton(
                          icon: const Icon(Icons.more_vert,
                              color: Colors.white),
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),

                  // Teams row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Row(
                      children: [
                        // ── Team 1 ──
                        Expanded(
                          child: Column(
                            children: [
                              // Avatar + name — tap to select team
                              GestureDetector(
                                onTap: () => _selectTeam(true),
                                child: Column(
                                  children: [
                                    _teamAvatar(_team1, 64),
                                    const SizedBox(height: 8),
                                    Text(
                                      _team1?.name ?? 'Select Team',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              // Squad button — tap to pick squad
                              _buildSquadButton(
                                isTeam1: true,
                                players: _team1Players,
                                selectedCount: _team1SelectedIds.length,
                                isLoading: _loadingTeam1Players,
                                teamSelected: _team1 != null,
                              ),
                            ],
                          ),
                        ),

                        // VS badge
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('vs',
                              style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14)),
                        ),

                        // ── Team 2 ──
                        Expanded(
                          child: Column(
                            children: [
                              GestureDetector(
                                onTap: () => _selectTeam(false),
                                child: Column(
                                  children: [
                                    _teamAvatar(_team2, 64),
                                    const SizedBox(height: 8),
                                    Text(
                                      _team2?.name ?? 'Select Team',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildSquadButton(
                                isTeam1: false,
                                players: _team2Players,
                                selectedCount: _team2SelectedIds.length,
                                isLoading: _loadingTeam2Players,
                                teamSelected: _team2 != null,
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

          // Scrollable form
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Match type', required: true),
                  const SizedBox(height: 10),
                  Row(
                    children: _matchTypes.map((t) {
                      final selected = _matchType == t['key'];
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _matchType = t['key']!),
                        child: Container(
                          margin: const EdgeInsets.only(right: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 9),
                          decoration: BoxDecoration(
                            color: selected ? AppColors.primary : Colors.transparent,
                            border: Border.all(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.border),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            t['label']!,
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: _buildUnderlineField(
                          controller: _oversController,
                          label: 'No. of overs',
                          required: true,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildUnderlineField(
                          controller: _powerPlayController,
                          label: 'Power play overs',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  _buildUnderlineField(
                    controller: _cityController,
                    label: 'City / town',
                    required: true,
                  ),
                  const SizedBox(height: 8),

                  _buildUnderlineField(
                    controller: _groundController,
                    label: 'Ground',
                  ),
                  const SizedBox(height: 8),

                  GestureDetector(
                    onTap: _pickDateTime,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Date & time',
                            style: TextStyle(
                                color: AppColors.textHint, fontSize: 12)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _formatDateTime(_matchDateTime),
                                style: const TextStyle(
                                    fontSize: 15,
                                    color: AppColors.textPrimary),
                              ),
                            ),
                            Icon(Icons.calendar_today,
                                size: 18, color: AppColors.textHint),
                          ],
                        ),
                        const Divider(height: 12, color: AppColors.border),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildLabel('Ball type', required: true),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _ballType,
                        isExpanded: true,
                        dropdownColor: AppColors.navyCard,
                        icon: const Icon(Icons.keyboard_arrow_down,
                            color: AppColors.primary),
                        style: const TextStyle(
                            color: AppColors.textPrimary, fontSize: 15),
                        items: _ballTypes.map((type) {
                          Color dotColor;
                          if (type == 'Tennis') {
                            dotColor = AppColors.ballTennis;
                          } else if (type == 'Leather') {
                            dotColor = AppColors.ballLeather;
                          } else {
                            dotColor = AppColors.ballOther;
                          }
                          return DropdownMenuItem(
                            value: type,
                            child: Row(
                              children: [
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: dotColor),
                                ),
                                const SizedBox(width: 10),
                                Text(type),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setState(() => _ballType = val!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),

          // Bottom buttons
          Container(
            padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              border: Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, -2)),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : () => _proceed(true),
                    style: OutlinedButton.styleFrom(
                      padding:
                          const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Schedule match',
                        style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : () => _proceed(false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding:
                          const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white))
                        : const Text('Next (toss)',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Squad button widget ─────────────────────────────────────────────
  Widget _buildSquadButton({
    required bool isTeam1,
    required List<Map<String, dynamic>> players,
    required int selectedCount,
    required bool isLoading,
    required bool teamSelected,
  }) {
    if (!teamSelected) {
      // Team not yet chosen — show disabled Squad button
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text('Squad',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );
    }

    if (isLoading) {
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: _gold.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: Colors.white),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _showSquadPicker(isTeam1),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selectedCount > 0 ? _gold : Colors.white.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selectedCount > 0)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(Icons.people, color: Colors.white, size: 13),
              ),
            Text(
              selectedCount > 0
                  ? 'Squad ($selectedCount)'
                  : 'Pick Squad',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text, {bool required = false}) {
    return RichText(
      text: TextSpan(
        text: text,
        style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w600),
        children: required
            ? const [
                TextSpan(
                    text: ' *',
                    style: TextStyle(color: AppColors.primary))
              ]
            : [],
      ),
    );
  }

  Widget _buildUnderlineField({
    required TextEditingController controller,
    required String label,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        labelStyle:
            const TextStyle(color: AppColors.textHint, fontSize: 13),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.only(bottom: 8),
      ),
    );
  }
}
