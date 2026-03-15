import '../main.dart';

class UserSearchService {
  /// Searches profiles by username, full name, or phone number.
  /// Returns a list of matching profile maps.
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final results = await supabase
        .from('profiles')
        .select()
        .or('username.ilike.%$trimmed%,full_name.ilike.%$trimmed%,phone.ilike.%$trimmed%')
        .order('full_name', ascending: true)
        .limit(20);

    return (results as List).cast<Map<String, dynamic>>();
  }

  /// Fetches a single user's profile by ID.
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final result = await supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return result;
  }

  /// Fetches player stats (matches, runs, wickets) for a given user.
  Future<Map<String, int>> getPlayerStats(String userId) async {
    try {
      final rawBalls = await supabase
          .from('balls')
          .select(
              'innings_id, runs, is_wide, is_bye, is_leg_bye, is_wicket, batsman_id, bowler_id')
          .or('batsman_id.eq.$userId,bowler_id.eq.$userId');

      final balls = (rawBalls as List).cast<Map<String, dynamic>>();

      // Matches count
      final inningsIds =
          balls.map((b) => b['innings_id'] as String).toSet().toList();

      int matchCount = 0;
      if (inningsIds.isNotEmpty) {
        final inningsRes = await supabase
            .from('innings')
            .select('match_id')
            .inFilter('id', inningsIds);
        matchCount = (inningsRes as List)
            .map((i) => i['match_id'] as String)
            .toSet()
            .length;
      }

      // Runs
      final totalRuns = balls
          .where((b) =>
              b['batsman_id'] == userId &&
              !(b['is_wide'] as bool? ?? false) &&
              !(b['is_bye'] as bool? ?? false) &&
              !(b['is_leg_bye'] as bool? ?? false))
          .fold<int>(0, (sum, b) => sum + (b['runs'] as int? ?? 0));

      // Wickets
      final totalWickets = balls
          .where((b) =>
              b['bowler_id'] == userId && (b['is_wicket'] as bool? ?? false))
          .length;

      return {
        'matches': matchCount,
        'runs': totalRuns,
        'wickets': totalWickets,
      };
    } catch (e) {
      return {'matches': 0, 'runs': 0, 'wickets': 0};
    }
  }

  /// Fetches detailed batting & bowling stats for the full stats screen.
  Future<Map<String, dynamic>> getDetailedStats(String userId) async {
    try {
      final rawBalls = await supabase
          .from('balls')
          .select(
              'innings_id, runs, is_wide, is_no_ball, is_bye, is_leg_bye, is_wicket, batsman_id, bowler_id')
          .or('batsman_id.eq.$userId,bowler_id.eq.$userId');

      final balls = (rawBalls as List).cast<Map<String, dynamic>>();
      if (balls.isEmpty) return {'batting': {}, 'bowling': {}};

      // Get innings -> match mapping
      final inningsIds =
          balls.map((b) => b['innings_id'] as String).toSet().toList();
      final inningsRes = await supabase
          .from('innings')
          .select('id, match_id')
          .inFilter('id', inningsIds);
      final inningsList =
          (inningsRes as List).cast<Map<String, dynamic>>();
      final inningsToMatch = <String, String>{};
      for (final inn in inningsList) {
        inningsToMatch[inn['id'] as String] = inn['match_id'] as String;
      }

      // Group balls by match for per-innings analysis
      final ballsByMatch = <String, List<Map<String, dynamic>>>{};
      for (final b in balls) {
        final innId = b['innings_id'] as String;
        final mid = inningsToMatch[innId];
        if (mid == null) continue;
        ballsByMatch.putIfAbsent(mid, () => []).add(b);
      }

      // ── BATTING STATS ──
      int batMatches = 0;
      int batInnings = 0;
      int totalRuns = 0;
      int totalBallsFaced = 0;
      int totalFours = 0;
      int totalSixes = 0;
      int notOuts = 0;
      int highestScore = 0;
      bool highestNotOut = false;
      int thirties = 0;
      int fifties = 0;
      int hundreds = 0;
      int ducks = 0;

      // ── BOWLING STATS ──
      int bowlMatches = 0;
      int bowlInnings = 0;
      int totalWickets = 0;
      int totalRunsConceded = 0;
      int totalLegalBalls = 0;
      int totalWides = 0;
      int totalNoBalls = 0;
      int bestWickets = 0;
      int bestRuns = 999999;
      int threeWickets = 0;
      int fiveWickets = 0;

      for (final entry in ballsByMatch.entries) {
        final matchBalls = entry.value;

        // Per-match batting
        final batBalls = matchBalls
            .where((b) =>
                b['batsman_id'] == userId &&
                !(b['is_wide'] as bool? ?? false))
            .toList();

        if (batBalls.isNotEmpty) {
          batMatches++;
          batInnings++;
          int inningsRuns = 0;
          bool wasOut = false;

          for (final b in batBalls) {
            totalBallsFaced++;
            if (!(b['is_bye'] as bool? ?? false) &&
                !(b['is_leg_bye'] as bool? ?? false)) {
              final r = b['runs'] as int? ?? 0;
              inningsRuns += r;
              totalRuns += r;
              if (r == 4) totalFours++;
              if (r == 6) totalSixes++;
            }
            if (b['is_wicket'] as bool? ?? false) wasOut = true;
          }

          if (!wasOut) notOuts++;
          if (inningsRuns == 0 && wasOut) ducks++;
          if (inningsRuns >= 100) hundreds++;
          else if (inningsRuns >= 50) fifties++;
          else if (inningsRuns >= 30) thirties++;

          if (inningsRuns > highestScore ||
              (inningsRuns == highestScore && !wasOut && highestNotOut == false)) {
            highestScore = inningsRuns;
            highestNotOut = !wasOut;
          }
        }

        // Per-match bowling
        final bowlBalls = matchBalls
            .where((b) => b['bowler_id'] == userId)
            .toList();

        if (bowlBalls.isNotEmpty) {
          bowlMatches++;
          bowlInnings++;
          int innWickets = 0;
          int innRuns = 0;

          for (final b in bowlBalls) {
            final r = b['runs'] as int? ?? 0;
            innRuns += r;
            totalRunsConceded += r;
            if (!(b['is_wide'] as bool? ?? false) &&
                !(b['is_no_ball'] as bool? ?? false)) {
              totalLegalBalls++;
            }
            if (b['is_wide'] as bool? ?? false) totalWides++;
            if (b['is_no_ball'] as bool? ?? false) totalNoBalls++;
            if (b['is_wicket'] as bool? ?? false) {
              innWickets++;
              totalWickets++;
            }
          }

          if (innWickets >= 5) fiveWickets++;
          else if (innWickets >= 3) threeWickets++;

          if (innWickets > bestWickets ||
              (innWickets == bestWickets && innRuns < bestRuns)) {
            bestWickets = innWickets;
            bestRuns = innRuns;
          }
        }
      }

      final dismissals = batInnings - notOuts;
      final batAvg =
          dismissals > 0 ? (totalRuns / dismissals) : totalRuns.toDouble();
      final sr =
          totalBallsFaced > 0 ? (totalRuns / totalBallsFaced * 100) : 0.0;
      final bowlAvg =
          totalWickets > 0 ? (totalRunsConceded / totalWickets) : 0.0;
      final econ = totalLegalBalls > 0
          ? (totalRunsConceded / (totalLegalBalls / 6))
          : 0.0;

      return {
        'batting': {
          'matches': batMatches,
          'innings': batInnings,
          'notOuts': notOuts,
          'runs': totalRuns,
          'highestScore': '$highestScore${highestNotOut ? '*' : ''}',
          'average': batAvg,
          'strikeRate': sr,
          'thirties': thirties,
          'fifties': fifties,
          'hundreds': hundreds,
          'fours': totalFours,
          'sixes': totalSixes,
          'ducks': ducks,
          'ballsFaced': totalBallsFaced,
        },
        'bowling': {
          'matches': bowlMatches,
          'innings': bowlInnings,
          'overs': '${totalLegalBalls ~/ 6}.${totalLegalBalls % 6}',
          'runsConceded': totalRunsConceded,
          'wickets': totalWickets,
          'economy': econ,
          'average': bowlAvg,
          'bestFigures': bestWickets > 0 ? '$bestWickets/$bestRuns' : '-',
          'threeWickets': threeWickets,
          'fiveWickets': fiveWickets,
          'wides': totalWides,
          'noBalls': totalNoBalls,
        },
      };
    } catch (e) {
      return {'batting': {}, 'bowling': {}};
    }
  }

  /// Fetches recent match history for a player with per-match batting/bowling stats.
  Future<List<Map<String, dynamic>>> getPlayerMatchHistory(String userId) async {
    try {
      // 1. Get all balls where user batted or bowled
      final rawBalls = await supabase
          .from('balls')
          .select(
              'innings_id, runs, is_wide, is_no_ball, is_bye, is_leg_bye, is_wicket, batsman_id, bowler_id')
          .or('batsman_id.eq.$userId,bowler_id.eq.$userId');

      final balls = (rawBalls as List).cast<Map<String, dynamic>>();
      if (balls.isEmpty) return [];

      // 2. Get innings -> match mapping
      final inningsIds =
          balls.map((b) => b['innings_id'] as String).toSet().toList();

      final inningsRes = await supabase
          .from('innings')
          .select('id, match_id, batting_team_id, total_runs, total_wickets, total_overs')
          .inFilter('id', inningsIds);

      final inningsList = (inningsRes as List).cast<Map<String, dynamic>>();
      final inningsMap = <String, Map<String, dynamic>>{};
      for (final inn in inningsList) {
        inningsMap[inn['id'] as String] = inn;
      }

      // 3. Get unique match IDs and fetch match details
      final matchIds =
          inningsList.map((i) => i['match_id'] as String).toSet().toList();

      final matchesRes = await supabase
          .from('matches')
          .select('id, status, overs, venue, match_date, created_at, match_type, player1_name, player2_name, '
              'team1:team1_id(id, name, logo), team2:team2_id(id, name, logo)')
          .inFilter('id', matchIds)
          .order('created_at', ascending: false);

      final matches = (matchesRes as List).cast<Map<String, dynamic>>();

      // 4. Get all innings for these matches (for full score display)
      final allInningsRes = await supabase
          .from('innings')
          .select('id, match_id, innings_number, batting_team_id, total_runs, total_wickets, total_overs')
          .inFilter('match_id', matchIds)
          .order('innings_number');

      final allInnings = (allInningsRes as List).cast<Map<String, dynamic>>();

      // Group innings by match_id
      final inningsByMatch = <String, List<Map<String, dynamic>>>{};
      for (final inn in allInnings) {
        final mid = inn['match_id'] as String;
        inningsByMatch.putIfAbsent(mid, () => []).add(inn);
      }

      // 5. Compute per-match stats for the user
      // Group balls by match_id
      final ballsByMatch = <String, List<Map<String, dynamic>>>{};
      for (final b in balls) {
        final innId = b['innings_id'] as String;
        final inn = inningsMap[innId];
        if (inn == null) continue;
        final mid = inn['match_id'] as String;
        ballsByMatch.putIfAbsent(mid, () => []).add(b);
      }

      // 6. Build result list
      final result = <Map<String, dynamic>>[];
      for (final match in matches) {
        final mid = match['id'] as String;
        final matchBalls = ballsByMatch[mid] ?? [];
        final matchInnings = inningsByMatch[mid] ?? [];

        // Batting stats
        final batBalls = matchBalls.where((b) =>
            b['batsman_id'] == userId &&
            !(b['is_wide'] as bool? ?? false));
        final batRuns = batBalls
            .where((b) =>
                !(b['is_bye'] as bool? ?? false) &&
                !(b['is_leg_bye'] as bool? ?? false))
            .fold<int>(0, (s, b) => s + (b['runs'] as int? ?? 0));
        final batBallsFaced = batBalls.length;
        final batFours = batBalls
            .where((b) =>
                !(b['is_bye'] as bool? ?? false) &&
                !(b['is_leg_bye'] as bool? ?? false) &&
                (b['runs'] as int? ?? 0) == 4)
            .length;
        final batSixes = batBalls
            .where((b) =>
                !(b['is_bye'] as bool? ?? false) &&
                !(b['is_leg_bye'] as bool? ?? false) &&
                (b['runs'] as int? ?? 0) == 6)
            .length;
        final wasOut = matchBalls.any((b) =>
            b['batsman_id'] == userId && (b['is_wicket'] as bool? ?? false));

        // Bowling stats
        final bowlBalls = matchBalls.where((b) => b['bowler_id'] == userId);
        final bowlLegal = bowlBalls
            .where((b) =>
                !(b['is_wide'] as bool? ?? false) &&
                !(b['is_no_ball'] as bool? ?? false))
            .length;
        final bowlRuns = bowlBalls
            .fold<int>(0, (s, b) => s + (b['runs'] as int? ?? 0));
        final bowlWickets = bowlBalls
            .where((b) => (b['is_wicket'] as bool? ?? false))
            .length;

        result.add({
          'match': match,
          'innings': matchInnings,
          'batting': {
            'runs': batRuns,
            'balls': batBallsFaced,
            'fours': batFours,
            'sixes': batSixes,
            'out': wasOut,
            'didBat': batBallsFaced > 0,
          },
          'bowling': {
            'overs_balls': bowlLegal,
            'runs': bowlRuns,
            'wickets': bowlWickets,
            'didBowl': bowlBalls.isNotEmpty,
          },
        });
      }

      return result;
    } catch (e) {
      return [];
    }
  }
}
