import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../main.dart';

/// The SQUADS tab — shows both teams' rosters fetched from Supabase.
class SquadsTab extends StatelessWidget {
  final String battingTeamId;
  final String bowlingTeamId;
  final Map<String, dynamic>? match;

  const SquadsTab({
    super.key,
    required this.battingTeamId,
    required this.bowlingTeamId,
    required this.match,
  });

  // ── Data fetching ──────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> _fetchSquad(String teamId) async {
    try {
      // Step 1: team_players (no FK join in schema)
      final tpRes = await supabase
          .from('team_players')
          .select('id, team_id, user_id, role, jersey_number')
          .eq('team_id', teamId);

      final players = (tpRes as List).cast<Map<String, dynamic>>();
      if (players.isEmpty) return [];

      // Step 2: profiles for those user IDs
      final userIds =
          players.map((p) => p['user_id'] as String).toList();
      final profilesRes = await supabase
          .from('profiles')
          .select('id, full_name, username, profile_photo')
          .inFilter('id', userIds);

      final profileMap = {
        for (final p in (profilesRes as List).cast<Map<String, dynamic>>())
          p['id'] as String: p
      };

      // Step 3: merge profiles into player rows
      return players
          .map((p) => {
                ...p,
                'profiles': profileMap[p['user_id'] as String],
              })
          .toList();
    } catch (e) {
      debugPrint('Error fetching squad for team $teamId: $e');
      return [];
    }
  }

  String _shortRole(String role) {
    if (role == 'Wicket Keeper Batsman') return 'WK-BAT';
    if (role == 'All-rounder') return 'ALL';
    if (role == 'Batsman') return 'BAT';
    if (role == 'Bowler') return 'BOWL';
    if (role == 'Wicket Keeper') return 'WK';
    return role.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<List<Map<String, dynamic>>>>(
      future: Future.wait([
        _fetchSquad(battingTeamId),
        _fetchSquad(bowlingTeamId),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child:
                CircularProgressIndicator(color: AppColors.adminColor),
          );
        }

        final battingSquad = snapshot.data?[0] ?? [];
        final bowlingSquad = snapshot.data?[1] ?? [];

        final isBattingTeam1 =
            battingTeamId == (match?['team1_id'] as String?) ||
            battingTeamId == 'team1';
        final team1Name = match?['team1']?['name'] ?? match?['player1_name'] ?? 'Team 1';
        final team2Name = match?['team2']?['name'] ?? match?['player2_name'] ?? 'Team 2';
        final battingTeamName = isBattingTeam1 ? team1Name : team2Name;
        final bowlingTeamName = isBattingTeam1 ? team2Name : team1Name;

        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Container(
                color: AppColors.scoringBg,
                child: TabBar(
                  indicatorColor: AppColors.adminColor,
                  labelColor: AppColors.adminColor,
                  unselectedLabelColor: Colors.white38,
                  tabs: [
                    Tab(text: battingTeamName),
                    Tab(text: bowlingTeamName),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _SquadList(
                        players: battingSquad,
                        shortRole: _shortRole),
                    _SquadList(
                        players: bowlingSquad,
                        shortRole: _shortRole),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Squad List ───────────────────────────────────────────────────────────────

class _SquadList extends StatelessWidget {
  final List<Map<String, dynamic>> players;
  final String Function(String) shortRole;

  const _SquadList({required this.players, required this.shortRole});

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return Center(
        child: Text(
          'No squad data available',
          style: const TextStyle(color: Colors.white38),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: players.length,
      itemBuilder: (_, index) {
        final player = players[index];
        final profile = player['profiles'];
        final role = player['role'] ?? 'Player';

        Color roleColor = AppColors.adminColor;
        if (role.contains('Bowler')) roleColor = Colors.orange;
        if (role.contains('Wicket')) roleColor = Colors.blue;
        if (role.contains('All')) roleColor = Colors.purple;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.scoringBg,
            border:
                Border.all(color: Colors.white.withOpacity(0.06)),
          ),
          child: Row(
            children: [
              // Jersey number circle
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.08),
                ),
                child: Center(
                  child: Text(
                    '${player['jersey_number'] ?? index + 1}',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Avatar
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: roleColor.withOpacity(0.2),
                ),
                child: Center(
                  child: Text(
                    profile?['full_name']?[0]?.toUpperCase() ?? '?',
                    style: TextStyle(
                      color: roleColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Name + batting style
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile?['full_name'] ?? 'Unknown',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      profile?['batting_style'] ?? '',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              // Role badge
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: roleColor.withOpacity(0.15),
                ),
                child: Text(
                  shortRole(role),
                  style: TextStyle(
                    color: roleColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
