import '../main.dart';
import '../models/team_model.dart';
import 'activity_log_service.dart';

class TeamService {
  /// Returns true if a team with the given name already exists (case-insensitive).
  Future<bool> teamNameExists(String name) async {
    final res = await supabase
        .from('teams')
        .select('id')
        .ilike('name', name.trim())
        .limit(1);
    return (res as List).isNotEmpty;
  }

  // Create a new team
  Future<TeamModel> createTeam({
    required String name,
    String? city,
    String? logo,
  }) async {
    // Check for duplicate name
    if (await teamNameExists(name)) {
      throw Exception('A team with the name "$name" already exists.');
    }

    final userId = supabase.auth.currentUser!.id;

    final response = await supabase.from('teams').insert({
      'name': name,
      'city': city,
      'logo': logo,
      'created_by': userId,
    }).select().single();

    final team = TeamModel.fromJson(response);

    // Auto-add creator as a team member
    await supabase.from('team_players').insert({
      'team_id': team.id,
      'user_id': userId,
      'role': 'Player',
    });

    ActivityLogService.log(
      action: 'team.create',
      entityType: 'team',
      entityId: team.id,
      details: {'name': name, 'city': city},
    );

    return team;
  }

  // Get all teams the user is part of (created or joined)
  Future<List<TeamModel>> getMyTeams() async {
    final userId = supabase.auth.currentUser!.id;

    // Teams created by the user
    final createdRes = await supabase
        .from('teams')
        .select()
        .eq('created_by', userId)
        .order('created_at', ascending: false);

    // Teams the user is a member of
    final memberRes = await supabase
        .from('team_players')
        .select('team_id')
        .eq('user_id', userId);

    final createdTeams =
        (createdRes as List).map((e) => TeamModel.fromJson(e)).toList();
    final createdIds = createdTeams.map((t) => t.id).toSet();

    // Find teams user joined but didn't create
    final extraIds = (memberRes as List)
        .map((e) => e['team_id'] as String)
        .where((id) => !createdIds.contains(id))
        .toList();

    if (extraIds.isEmpty) return createdTeams;

    final joinedRes = await supabase
        .from('teams')
        .select()
        .inFilter('id', extraIds)
        .order('created_at', ascending: false);

    final joinedTeams =
        (joinedRes as List).map((e) => TeamModel.fromJson(e)).toList();

    return [...createdTeams, ...joinedTeams];
  }

// Get all teams for match selection
Future<List<TeamModel>> getAllTeamsForMatch() async {
  final response = await supabase
      .from('teams')
      .select()
      .order('name', ascending: true);
  return (response as List).map((e) => TeamModel.fromJson(e)).toList();
}

  // Get all teams (for joining)
  Future<List<TeamModel>> getAllTeams({String? search}) async {
    var query = supabase.from('teams').select();

    if (search != null && search.isNotEmpty) {
      query = query.ilike('name', '%$search%');
    }

    final response = await query.order('created_at', ascending: false);
    return (response as List).map((e) => TeamModel.fromJson(e)).toList();
  }

  // Add player to team
  Future<void> addPlayerToTeam({
    required String teamId,
    required String userId,
    required String role,
    int? jerseyNumber,
  }) async {
    await supabase.from('team_players').insert({
      'team_id': teamId,
      'user_id': userId,
      'role': role,
      'jersey_number': jerseyNumber,
    });
    ActivityLogService.log(
      action: 'player.add',
      entityType: 'team',
      entityId: teamId,
      details: {'user_id': userId, 'role': role},
    );
  }

  // Get players in a team.
  // Uses two separate queries instead of a FK join because there is no
  // foreign-key relationship defined from team_players.user_id → profiles.id
  // in the Supabase schema cache.
  Future<List<Map<String, dynamic>>> getTeamPlayers(String teamId) async {
    // Step 1: fetch team_players rows.
    final tpRes = await supabase
        .from('team_players')
        .select('id, team_id, user_id, role, jersey_number, created_at')
        .eq('team_id', teamId);

    final teamPlayers = (tpRes as List).cast<Map<String, dynamic>>();
    if (teamPlayers.isEmpty) return [];

    // Step 2: fetch profiles for those user IDs.
    final userIds = teamPlayers
        .map((p) => p['user_id'] as String)
        .toSet()
        .toList();

    final profilesRes = await supabase
        .from('profiles')
        .select('id, full_name, username, profile_photo, is_admin')
        .inFilter('id', userIds);

    final profileMap = {
      for (final p in (profilesRes as List).cast<Map<String, dynamic>>())
        p['id'] as String: p
    };

    // Step 3: merge — attach the matching profile to each team_player entry.
    return teamPlayers.map((p) => {
          ...p,
          'profiles': profileMap[p['user_id'] as String],
        }).toList();
  }

  /// Returns a map of teamId → member count for the given team IDs.
  Future<Map<String, int>> getTeamMemberCountMap(List<String> teamIds) async {
    if (teamIds.isEmpty) return {};
    final res = await supabase
        .from('team_players')
        .select('team_id')
        .inFilter('team_id', teamIds);
    final Map<String, int> countMap = {};
    for (final row in (res as List)) {
      final id = row['team_id'] as String;
      countMap[id] = (countMap[id] ?? 0) + 1;
    }
    return countMap;
  }

  /// Grants admin status to a user by setting is_admin = true on their profile.
  Future<void> makeUserAdmin(String userId) async {
    await supabase
        .from('profiles')
        .update({'is_admin': true}).eq('id', userId);
    ActivityLogService.log(
      action: 'player.make_admin',
      entityType: 'profile',
      entityId: userId,
    );
  }

  // ── Match Squad ──────────────────────────────────────────────────────

  /// Save (replace) the selected squad for [teamId] in [matchId].
  Future<void> saveMatchSquad({
    required String matchId,
    required String teamId,
    required List<String> userIds,
  }) async {
    // Remove any existing squad rows for this team in this match
    await supabase
        .from('match_squads')
        .delete()
        .eq('match_id', matchId)
        .eq('team_id', teamId);

    if (userIds.isEmpty) return;

    await supabase.from('match_squads').insert(
      userIds
          .map((uid) => {
                'match_id': matchId,
                'team_id': teamId,
                'user_id': uid,
              })
          .toList(),
    );
  }

  /// Returns the list of user_ids in the squad for [teamId] in [matchId].
  /// Returns empty list if no squad was saved (meaning "use all players").
  Future<List<String>> getMatchSquadUserIds({
    required String matchId,
    required String teamId,
  }) async {
    final res = await supabase
        .from('match_squads')
        .select('user_id')
        .eq('match_id', matchId)
        .eq('team_id', teamId);
    return (res as List).map((r) => r['user_id'] as String).toList();
  }

  // Delete team and all dependent rows
  Future<void> deleteTeam(String teamId) async {
    // Find all matches that involve this team
    final matchesRes = await supabase
        .from('matches')
        .select('id')
        .or('team1_id.eq.$teamId,team2_id.eq.$teamId');
    final matchIds =
        (matchesRes as List).map((m) => m['id'] as String).toList();

    if (matchIds.isNotEmpty) {
      // Find all innings for those matches
      final inningsRes = await supabase
          .from('innings')
          .select('id')
          .inFilter('match_id', matchIds);
      final inningsIds =
          (inningsRes as List).map((i) => i['id'] as String).toList();

      // Delete balls for those innings
      if (inningsIds.isNotEmpty) {
        await supabase
            .from('balls')
            .delete()
            .inFilter('innings_id', inningsIds);
      }

      // Delete innings
      await supabase.from('innings').delete().inFilter('match_id', matchIds);

      // Delete match squads for those matches
      await supabase
          .from('match_squads')
          .delete()
          .inFilter('match_id', matchIds);

      // Delete umpires for those matches
      await supabase.from('umpires').delete().inFilter('match_id', matchIds);

      // Delete the matches
      await supabase.from('matches').delete().inFilter('id', matchIds);
    }

    // Remove tournament team entries
    await supabase.from('tournament_teams').delete().eq('team_id', teamId);

    // Remove team players
    await supabase.from('team_players').delete().eq('team_id', teamId);

    // Remove any remaining match squads referencing this team
    await supabase.from('match_squads').delete().eq('team_id', teamId);

    // Delete the team itself
    final deleted = await supabase
        .from('teams')
        .delete()
        .eq('id', teamId)
        .select();
    if ((deleted as List).isEmpty) {
      throw Exception(
          'Could not delete team. You may not have permission (RLS policy).');
    }
    ActivityLogService.log(
      action: 'team.delete',
      entityType: 'team',
      entityId: teamId,
    );
  }

  // Leave a team (remove self from team_players)
  Future<void> leaveTeam(String teamId, String userId) async {
    await supabase
        .from('team_players')
        .delete()
        .eq('team_id', teamId)
        .eq('user_id', userId);
    ActivityLogService.log(
      action: 'player.leave',
      entityType: 'team',
      entityId: teamId,
      details: {'user_id': userId},
    );
  }

  // Update team
  Future<void> updateTeam({
    required String teamId,
    required String name,
    String? city,
    String? logo,
  }) async {
    await supabase.from('teams').update({
      'name': name,
      'city': city,
      'logo': logo,
    }).eq('id', teamId);
  }
}
