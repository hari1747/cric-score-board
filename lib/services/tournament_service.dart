import 'package:flutter/foundation.dart';
import '../main.dart';
import 'activity_log_service.dart';
import 'error_log_service.dart';

class TournamentService {
  // Create a tournament
  Future<Map<String, dynamic>> createTournament({
    required String name,
    required String format, // 'knockout' | 'league'
    required int overs,
    required int maxTeams,
  }) async {
    try {
      final uid = supabase.auth.currentUser!.id;
      final result = await supabase.from('tournaments').insert({
        'name': name,
        'format': format,
        'overs': overs,
        'max_teams': maxTeams,
        'status': 'open',
        'created_by': uid,
      }).select().single();
      ActivityLogService.log(
        action: 'tournament.create',
        entityType: 'tournament',
        entityId: result['id'] as String?,
        details: {'name': name, 'format': format},
      );
      return result;
    } catch (e) {
      debugPrint('Create tournament error: $e');
      ErrorLogService.logError(errorType: 'api_error', message: 'Create tournament: $e');
      rethrow;
    }
  }

  // Get all tournaments
  Future<List<Map<String, dynamic>>> getAllTournaments() async {
    try {
      final res = await supabase
          .from('tournaments')
          .select()
          .order('created_at', ascending: false);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Get all tournaments error: $e');
      rethrow;
    }
  }

  // Get tournaments created by me
  Future<List<Map<String, dynamic>>> getMyTournaments() async {
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) return [];
      final res = await supabase
          .from('tournaments')
          .select()
          .eq('created_by', uid)
          .order('created_at', ascending: false);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Get my tournaments error: $e');
      rethrow;
    }
  }

  // Register a team in a tournament
  Future<void> joinTournament({
    required String tournamentId,
    required String teamId,
  }) async {
    try {
      await supabase.from('tournament_teams').insert({
        'tournament_id': tournamentId,
        'team_id': teamId,
      });
      ActivityLogService.log(
        action: 'tournament.join',
        entityType: 'tournament',
        entityId: tournamentId,
        details: {'team_id': teamId},
      );
    } catch (e) {
      debugPrint('Join tournament error: $e');
      ErrorLogService.logError(errorType: 'api_error', message: 'Join tournament: $e');
      rethrow;
    }
  }

  // Get teams in a tournament
  Future<List<Map<String, dynamic>>> getTournamentTeams(String tournamentId) async {
    try {
      final res = await supabase
          .from('tournament_teams')
          .select('id, tournament_id, team_id, joined_at')
          .eq('tournament_id', tournamentId);
      final rows = (res as List).cast<Map<String, dynamic>>();
      if (rows.isEmpty) return [];

      final teamIds = rows.map((r) => r['team_id'] as String).toList();
      final teamsRes = await supabase.from('teams').select('id, name, logo').inFilter('id', teamIds);
      final teamMap = {
        for (final t in (teamsRes as List).cast<Map<String, dynamic>>()) t['id'] as String: t
      };
      return rows.map((r) => {...r, 'team': teamMap[r['team_id']]}).toList();
    } catch (e) {
      debugPrint('Get tournament teams error: $e');
      rethrow;
    }
  }

  // Update tournament status
  Future<void> updateStatus(String tournamentId, String status) async {
    try {
      await supabase.from('tournaments').update({'status': status}).eq('id', tournamentId);
    } catch (e) {
      debugPrint('Update tournament status error: $e');
      rethrow;
    }
  }
}
