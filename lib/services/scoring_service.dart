import '../main.dart';
import '../models/ball_model.dart';
import 'activity_log_service.dart';

class ScoringService {
  // ── Scorer permission helpers ──────────────────────────────────────

  /// Returns true if the current user is the scorer for this match.
  /// Uses `scorer_id` if set, otherwise falls back to `created_by`.
  Future<bool> isCurrentUserScorer(String matchId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return false;

    final match = await supabase
        .from('matches')
        .select()
        .eq('id', matchId)
        .single();

    final scorerId = match['scorer_id'] as String?;
    final createdBy = match['created_by'] as String?;

    return userId == (scorerId ?? createdBy);
  }

  /// Returns the scorer user ID for a match.
  /// Uses `scorer_id` if set, otherwise falls back to `created_by`.
  String? getScorerIdFromMatch(Map<String, dynamic> match) {
    return (match['scorer_id'] as String?) ?? (match['created_by'] as String?);
  }

  /// Change the scorer for a match. Only the current scorer can do this.
  Future<void> changeScorer({
    required String matchId,
    required String newScorerId,
  }) async {
    try {
      await supabase.from('matches').update({
        'scorer_id': newScorerId,
      }).eq('id', matchId);
    } catch (e) {
      // If scorer_id column doesn't exist, update created_by as fallback
      if (e.toString().contains('scorer_id')) {
        await supabase.from('matches').update({
          'created_by': newScorerId,
        }).eq('id', matchId);
      } else {
        rethrow;
      }
    }
  }

  // Create a new match
  Future<Map<String, dynamic>> createMatch({
    String? team1Id,
    String? team2Id,
    required int overs,
    String? venue,
    String? city,
    DateTime? matchDate,
    String matchType = 'normal',
    String ballType = 'Tennis',
    int? powerPlayOvers,
    int? maxLives,
    String? player1Name,
    String? player2Name,
    String? countyMatchId,
  }) async {
    final userId = supabase.auth.currentUser!.id;

    final data = <String, dynamic>{
      'overs': overs,
      'venue': venue,
      'city': city,
      'match_date': matchDate?.toIso8601String(),
      'created_by': userId,
      'status': 'upcoming',
      'match_type': matchType,
      'ball_type': ballType,
      'power_play_overs': powerPlayOvers,
    };
    if (team1Id != null) data['team1_id'] = team1Id;
    if (team2Id != null) data['team2_id'] = team2Id;
    if (maxLives != null) data['max_lives'] = maxLives;
    if (player1Name != null) data['player1_name'] = player1Name;
    if (player2Name != null) data['player2_name'] = player2Name;
    if (countyMatchId != null) data['county_match_id'] = countyMatchId;

    final response = await supabase.from('matches').insert(data).select().single();

    ActivityLogService.log(
      action: 'match.create',
      entityType: 'match',
      entityId: response['id'] as String?,
      details: {'overs': overs, 'match_type': matchType, 'venue': venue},
    );

    return response;
  }

  // Set toss result
  Future<void> setToss({
    required String matchId,
    required String tossWinnerId,
    required String decision, // 'bat' or 'bowl'
  }) async {
    await supabase.from('matches').update({
      'toss_winner': tossWinnerId,
      'toss_decision': decision,
      'status': 'live',
    }).eq('id', matchId);
    ActivityLogService.log(
      action: 'toss.set',
      entityType: 'match',
      entityId: matchId,
      details: {'toss_winner': tossWinnerId, 'decision': decision},
    );
  }

  // Create innings
  Future<Map<String, dynamic>> createInnings({
    required String matchId,
    required String battingTeamId,
    required String bowlingTeamId,
    required int inningsNumber,
  }) async {
    final response = await supabase.from('innings').insert({
      'match_id': matchId,
      'batting_team_id': battingTeamId,
      'bowling_team_id': bowlingTeamId,
      'innings_number': inningsNumber,
    }).select().single();

    return response;
  }

  // Add a ball (score entry)
  Future<BallModel> addBall({
    required String inningsId,
    required int overNumber,
    required int ballNumber,
    required String batsmanId,
    required String bowlerId,
    required int runs,
    bool isWicket = false,
    String? wicketType,
    bool isWide = false,
    bool isNoBall = false,
    bool isBye = false,
    bool isLegBye = false,
    double? shotDirection,
  }) async {
    final data = <String, dynamic>{
      'innings_id': inningsId,
      'over_number': overNumber,
      'ball_number': ballNumber,
      'batsman_id': batsmanId,
      'bowler_id': bowlerId,
      'runs': runs,
      'is_wicket': isWicket,
      'wicket_type': wicketType,
      'is_wide': isWide,
      'is_no_ball': isNoBall,
      'is_bye': isBye,
      'is_leg_bye': isLegBye,
    };
    if (shotDirection != null) {
      data['shot_direction'] = shotDirection;
    }
    final response = await supabase.from('balls').insert(data).select().single();

    // Update innings totals
    await _updateInningsTotals(inningsId);

    return BallModel.fromJson(response);
  }

  // ⭐ EDIT a previous ball (your special feature!)
  Future<void> editBall({
    required String ballId,
    required String inningsId,
    required int runs,
    bool isWicket = false,
    String? wicketType,
    bool isWide = false,
    bool isNoBall = false,
    bool isBye = false,
    bool isLegBye = false,
    String? editReason,
  }) async {
    await supabase.from('balls').update({
      'runs': runs,
      'is_wicket': isWicket,
      'wicket_type': wicketType,
      'is_wide': isWide,
      'is_no_ball': isNoBall,
      'is_bye': isBye,
      'is_leg_bye': isLegBye,
      'edited': true,
      'edit_reason': editReason,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', ballId);

    // Recalculate innings totals after edit
    await _updateInningsTotals(inningsId);
    ActivityLogService.log(
      action: 'ball.edit',
      entityType: 'match',
      entityId: ballId,
      details: {'innings_id': inningsId, 'reason': editReason},
    );
  }

  // ⭐ UNDO last ball
  Future<void> undoLastBall(String inningsId) async {
    // Get the last ball
    final lastBall = await supabase
        .from('balls')
        .select()
        .eq('innings_id', inningsId)
        .order('created_at', ascending: false)
        .limit(1)
        .single();

    // Delete it
    await supabase.from('balls').delete().eq('id', lastBall['id']);

    // Recalculate totals
    await _updateInningsTotals(inningsId);
    ActivityLogService.log(
      action: 'ball.undo',
      entityType: 'match',
      entityId: lastBall['id'] as String?,
      details: {'innings_id': inningsId},
    );
  }

  // Get all balls for an innings
  Future<List<BallModel>> getInningsBalls(String inningsId) async {
    final response = await supabase
        .from('balls')
        .select('*, batsman:batsman_id(full_name), bowler:bowler_id(full_name)')
        .eq('innings_id', inningsId)
        .order('over_number')
        .order('ball_number');

    return (response as List).map((e) => BallModel.fromJson(e)).toList();
  }

  // Get innings details
  Future<Map<String, dynamic>> getInnings(String inningsId) async {
    return await supabase
        .from('innings')
        .select()
        .eq('id', inningsId)
        .single();
  }

  // Get match details with teams
  Future<Map<String, dynamic>> getMatch(String matchId) async {
    return await supabase
        .from('matches')
        .select('*, team1:team1_id(id, name, logo), team2:team2_id(id, name, logo)')
        .eq('id', matchId)
        .single();
  }

  // Get all matches
  Future<List<Map<String, dynamic>>> getAllMatches() async {
    final response = await supabase
        .from('matches')
        .select('*, team1:team1_id(id, name, logo), team2:team2_id(id, name, logo)')
        .order('created_at', ascending: false);

    return (response as List).cast<Map<String, dynamic>>();
  }

  // Complete a match
  Future<void> completeMatch(String matchId) async {
    await supabase.from('matches').update({
      'status': 'completed',
    }).eq('id', matchId);
    ActivityLogService.log(
      action: 'match.complete',
      entityType: 'match',
      entityId: matchId,
    );
  }

  // Recalculate and update innings totals
  Future<void> _updateInningsTotals(String inningsId) async {
    final balls = await supabase
        .from('balls')
        .select()
        .eq('innings_id', inningsId);

    int totalRuns = 0;
    int totalWickets = 0;
    int legalBalls = 0;

    for (final ball in balls) {
      totalRuns += (ball['runs'] as int);
      if (ball['is_wicket'] == true) totalWickets++;
      if (ball['is_wide'] != true && ball['is_no_ball'] != true) legalBalls++;
    }

    final overs = legalBalls ~/ 6;
    final remainingBalls = legalBalls % 6;
    final totalOvers = overs + (remainingBalls / 10);

    await supabase.from('innings').update({
      'total_runs': totalRuns,
      'total_wickets': totalWickets,
      'total_overs': totalOvers,
    }).eq('id', inningsId);
  }
}
