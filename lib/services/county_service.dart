import '../main.dart';
import 'activity_log_service.dart';

class CountyService {
  // ── Profile ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>?> getMyProfile() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    return await supabase
        .from('county_players')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
  }

  Future<Map<String, dynamic>> register(String displayName) async {
    final uid = supabase.auth.currentUser!.id;
    final result = await supabase.from('county_players').insert({
      'user_id': uid,
      'display_name': displayName,
      'points': 0,
    }).select().single();
    ActivityLogService.log(
      action: 'county.register',
      entityType: 'county',
      entityId: result['id'] as String?,
      details: {'display_name': displayName},
    );
    return result;
  }

  // ── Players ──────────────────────────────────────────────────────────

  /// Returns all county players including self (for admin management).
  Future<List<Map<String, dynamic>>> getAllPlayersAdmin() async {
    final res = await supabase
        .from('county_players')
        .select()
        .order('points', ascending: false);
    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Removes a county player registration by their county_players row id.
  Future<void> removePlayer(String countyPlayerId) async {
    await supabase
        .from('county_players')
        .delete()
        .eq('id', countyPlayerId);
  }

  Future<List<Map<String, dynamic>>> getAllPlayers() async {
    final uid = supabase.auth.currentUser?.id ?? '';
    final res = await supabase
        .from('county_players')
        .select()
        .neq('user_id', uid)
        .order('points', ascending: false);
    return (res as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    final res = await supabase
        .from('county_players')
        .select()
        .order('points', ascending: false)
        .limit(50);
    return (res as List).cast<Map<String, dynamic>>();
  }

  // ── Match creation ───────────────────────────────────────────────────
  Future<Map<String, dynamic>> createMatch({
    required String challengerId,
    required String opponentId,
    required int maxBalls,
    int maxLives = 1,
  }) async {
    final result = await supabase.from('county_matches').insert({
      'challenger_id': challengerId,
      'opponent_id': opponentId,
      'max_balls': maxBalls,
      'max_lives': maxLives,
      'points_stake': 10,
      'wicket_ends_innings': maxLives == 1,
      'status': 'live',
    }).select().single();
    ActivityLogService.log(
      action: 'county.match_create',
      entityType: 'county_match',
      entityId: result['id'] as String?,
    );
    return result;
  }

  /// Link a normal match (from matches table) to county players for points tracking.
  Future<Map<String, dynamic>> linkMatch({
    required String challengerId,
    required String opponentId,
    required int maxBalls,
    required int maxLives,
  }) async {
    return await supabase.from('county_matches').insert({
      'challenger_id': challengerId,
      'opponent_id': opponentId,
      'max_balls': maxBalls,
      'max_lives': maxLives,
      'points_stake': 10,
      'wicket_ends_innings': false,
      'status': 'live',
    }).select().single();
  }

  /// Find county match by player IDs that is still live (for linking after completion).
  Future<Map<String, dynamic>?> findLiveCountyMatch({
    required String challengerId,
    required String opponentId,
  }) async {
    return await supabase
        .from('county_matches')
        .select()
        .eq('challenger_id', challengerId)
        .eq('opponent_id', opponentId)
        .eq('status', 'live')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  // ── Balls ────────────────────────────────────────────────────────────
  Future<void> addBall({
    required String matchId,
    required int innings,
    required int ballNumber,
    required int runs,
    bool isWicket = false,
    bool isWide = false,
    bool isNoBall = false,
  }) async {
    await supabase.from('county_balls').insert({
      'match_id': matchId,
      'innings': innings,
      'ball_number': ballNumber,
      'runs': runs,
      'is_wicket': isWicket,
      'is_wide': isWide,
      'is_no_ball': isNoBall,
    });
    await _updateTotals(matchId, innings);
  }

  Future<void> undoLastBall(String matchId, int innings) async {
    final last = await supabase
        .from('county_balls')
        .select()
        .eq('match_id', matchId)
        .eq('innings', innings)
        .order('ball_number', ascending: false)
        .limit(1)
        .maybeSingle();
    if (last != null) {
      await supabase.from('county_balls').delete().eq('id', last['id']);
      await _updateTotals(matchId, innings);
    }
  }

  Future<void> _updateTotals(String matchId, int innings) async {
    final balls = (await supabase
            .from('county_balls')
            .select()
            .eq('match_id', matchId)
            .eq('innings', innings))
        .cast<Map<String, dynamic>>();

    int runs = 0, wickets = 0;
    for (final b in balls) {
      runs += (b['runs'] as int);
      if (b['is_wicket'] == true) wickets++;
    }
    final update = innings == 1
        ? {'innings1_runs': runs, 'innings1_wickets': wickets}
        : {'innings2_runs': runs, 'innings2_wickets': wickets};
    await supabase.from('county_matches').update(update).eq('id', matchId);
  }

  Future<List<Map<String, dynamic>>> getBalls(
      String matchId, int innings) async {
    final res = await supabase
        .from('county_balls')
        .select()
        .eq('match_id', matchId)
        .eq('innings', innings)
        .order('ball_number');
    return (res as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getMatch(String matchId) async {
    return await supabase
        .from('county_matches')
        .select()
        .eq('id', matchId)
        .single();
  }

  // ── Complete match & update points ───────────────────────────────────
  /// Flat points: winner +10, loser 0, draw +5 each.
  Future<void> completeMatch({
    required String matchId,
    String? winnerId,
    required String challengerId,
    required String opponentId,
    bool isDraw = false,
  }) async {
    await supabase.from('county_matches').update({
      'status': 'completed',
      'winner_id': winnerId,
    }).eq('id', matchId);
    ActivityLogService.log(
      action: 'county.match_complete',
      entityType: 'county_match',
      entityId: matchId,
      details: {'winner_id': winnerId, 'is_draw': isDraw},
    );

    if (isDraw) {
      await _adjustPoints(challengerId, 5, isWin: false, isLoss: false);
      await _adjustPoints(opponentId, 5, isWin: false, isLoss: false);
    } else if (winnerId != null) {
      final loserId = winnerId == challengerId ? opponentId : challengerId;
      await _adjustPoints(winnerId, 10, isWin: true, isLoss: false);
      await _adjustPoints(loserId, 0, isWin: false, isLoss: true);
    }
  }

  Future<void> _adjustPoints(String countyId, int delta,
      {required bool isWin, required bool isLoss}) async {
    final p = await supabase
        .from('county_players')
        .select('points, wins, losses, matches_played')
        .eq('id', countyId)
        .single();
    await supabase.from('county_players').update({
      'points': (p['points'] as int) + delta,
      'wins': (p['wins'] as int) + (isWin ? 1 : 0),
      'losses': (p['losses'] as int) + (isLoss ? 1 : 0),
      'matches_played': (p['matches_played'] as int) + 1,
    }).eq('id', countyId);
  }

  Future<List<Map<String, dynamic>>> getMyMatches(String myCountyId) async {
    final res = await supabase
        .from('county_matches')
        .select()
        .or('challenger_id.eq.$myCountyId,opponent_id.eq.$myCountyId')
        .order('created_at', ascending: false)
        .limit(20);
    return (res as List).cast<Map<String, dynamic>>();
  }
}
