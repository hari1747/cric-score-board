import 'package:flutter/foundation.dart';
import '../main.dart';

/// Badge definition with icon, name, description, and rarity.
class PlayerBadge {
  final String id;
  final String name;
  final String icon; // emoji
  final String description;
  final String rarity; // bronze, silver, gold, diamond
  final int? count; // how many times earned (e.g., 3 centuries)

  const PlayerBadge({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
    this.rarity = 'bronze',
    this.count,
  });
}

class AchievementsService {
  /// Computes all achievements/badges for a player from their ball-by-ball data.
  Future<List<PlayerBadge>> getPlayerAchievements(String userId) async {
    try {
      // 1. Fetch all balls where user participated
      final rawBalls = await supabase
          .from('balls')
          .select(
              'innings_id, runs, is_wide, is_no_ball, is_bye, is_leg_bye, is_wicket, wicket_type, batsman_id, bowler_id, over_number, ball_number')
          .or('batsman_id.eq.$userId,bowler_id.eq.$userId');

      final balls = (rawBalls as List).cast<Map<String, dynamic>>();
      if (balls.isEmpty) return [];

      // 2. Get innings -> match mapping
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

      // Group balls by match
      final ballsByMatch = <String, List<Map<String, dynamic>>>{};
      for (final b in balls) {
        final innId = b['innings_id'] as String;
        final mid = inningsToMatch[innId];
        if (mid == null) continue;
        ballsByMatch.putIfAbsent(mid, () => []).add(b);
      }

      final badges = <PlayerBadge>[];

      // ── BATTING ACHIEVEMENTS ──
      int totalMatches = 0;
      int totalRuns = 0;
      int totalSixes = 0;
      int totalFours = 0;
      int centuries = 0;
      int halfCenturies = 0;
      int thirties = 0;
      int ducks = 0;
      int highestScore = 0;

      // ── BOWLING ACHIEVEMENTS ──
      int totalWickets = 0;
      int threeWicketHauls = 0;
      int fiveWicketHauls = 0;
      int hatTricks = 0;
      int maidenOvers = 0;

      for (final entry in ballsByMatch.entries) {
        final matchBalls = entry.value;
        totalMatches++;

        // === Batting stats per match ===
        final batBalls = matchBalls
            .where((b) =>
                b['batsman_id'] == userId &&
                !(b['is_wide'] as bool? ?? false))
            .toList();

        if (batBalls.isNotEmpty) {
          int inningsRuns = 0;
          bool wasOut = false;

          for (final b in batBalls) {
            if (!(b['is_bye'] as bool? ?? false) &&
                !(b['is_leg_bye'] as bool? ?? false)) {
              final r = b['runs'] as int? ?? 0;
              inningsRuns += r;
              if (r == 4) totalFours++;
              if (r == 6) totalSixes++;
            }
            if (b['is_wicket'] as bool? ?? false) wasOut = true;
          }

          totalRuns += inningsRuns;
          if (inningsRuns > highestScore) highestScore = inningsRuns;
          if (inningsRuns >= 100) {
            centuries++;
          } else if (inningsRuns >= 50) {
            halfCenturies++;
          } else if (inningsRuns >= 30) {
            thirties++;
          }
          if (inningsRuns == 0 && wasOut) ducks++;
        }

        // === Bowling stats per match ===
        final bowlBalls = matchBalls
            .where((b) => b['bowler_id'] == userId)
            .toList();

        if (bowlBalls.isNotEmpty) {
          int innWickets = 0;

          for (final b in bowlBalls) {
            if (b['is_wicket'] as bool? ?? false) {
              innWickets++;
              totalWickets++;
            }
          }

          if (innWickets >= 5) {
            fiveWicketHauls++;
          } else if (innWickets >= 3) {
            threeWicketHauls++;
          }

          // Check for hat-trick (3 consecutive wickets)
          final sortedBowl = List<Map<String, dynamic>>.from(bowlBalls)
            ..sort((a, b) {
              final oa = (a['over_number'] as int?) ?? 0;
              final ob = (b['over_number'] as int?) ?? 0;
              if (oa != ob) return oa.compareTo(ob);
              final ba = (a['ball_number'] as int?) ?? 0;
              final bb = (b['ball_number'] as int?) ?? 0;
              return ba.compareTo(bb);
            });

          int consecutiveWickets = 0;
          for (final b in sortedBowl) {
            if (b['is_wicket'] as bool? ?? false) {
              consecutiveWickets++;
              if (consecutiveWickets >= 3) {
                hatTricks++;
                consecutiveWickets = 0; // reset after counting
              }
            } else {
              // Only reset if it's a legal delivery (not wide/no-ball)
              if (!(b['is_wide'] as bool? ?? false) &&
                  !(b['is_no_ball'] as bool? ?? false)) {
                consecutiveWickets = 0;
              }
            }
          }

          // Check for maiden overs
          final overGroups = <int, List<Map<String, dynamic>>>{};
          for (final b in bowlBalls) {
            final overNum = b['over_number'] as int? ?? 0;
            overGroups.putIfAbsent(overNum, () => []).add(b);
          }
          for (final overBalls in overGroups.values) {
            final legalBalls = overBalls
                .where((b) =>
                    !(b['is_wide'] as bool? ?? false) &&
                    !(b['is_no_ball'] as bool? ?? false))
                .toList();
            if (legalBalls.length >= 6) {
              final runsInOver = overBalls.fold<int>(
                  0, (s, b) => s + (b['runs'] as int? ?? 0));
              if (runsInOver == 0) maidenOvers++;
            }
          }
        }
      }

      // ── BUILD BADGES ──

      // Match milestones
      if (totalMatches >= 1) {
        badges.add(PlayerBadge(
          id: 'debut',
          name: 'Debut Star',
          icon: '⭐',
          description: 'Played first match',
          rarity: 'bronze',
        ));
      }
      if (totalMatches >= 10) {
        badges.add(PlayerBadge(
          id: 'matches_10',
          name: 'Regular Player',
          icon: '🏟️',
          description: 'Played 10+ matches',
          rarity: 'bronze',
          count: totalMatches,
        ));
      }
      if (totalMatches >= 25) {
        badges.add(PlayerBadge(
          id: 'matches_25',
          name: 'Veteran',
          icon: '🎖️',
          description: 'Played 25+ matches',
          rarity: 'silver',
          count: totalMatches,
        ));
      }
      if (totalMatches >= 50) {
        badges.add(PlayerBadge(
          id: 'matches_50',
          name: 'Legend',
          icon: '👑',
          description: 'Played 50+ matches',
          rarity: 'gold',
          count: totalMatches,
        ));
      }
      if (totalMatches >= 100) {
        badges.add(PlayerBadge(
          id: 'matches_100',
          name: 'Centurion',
          icon: '🏆',
          description: 'Played 100+ matches',
          rarity: 'diamond',
          count: totalMatches,
        ));
      }

      // Batting milestones
      if (centuries > 0) {
        badges.add(PlayerBadge(
          id: 'century_maker',
          name: 'Century Maker',
          icon: '💯',
          description: 'Scored a century (100+ runs)',
          rarity: centuries >= 5 ? 'diamond' : centuries >= 3 ? 'gold' : 'silver',
          count: centuries,
        ));
      }
      if (halfCenturies > 0) {
        badges.add(PlayerBadge(
          id: 'half_century',
          name: 'Fifty Club',
          icon: '🔥',
          description: 'Scored a half-century (50+ runs)',
          rarity: halfCenturies >= 10 ? 'gold' : halfCenturies >= 5 ? 'silver' : 'bronze',
          count: halfCenturies,
        ));
      }
      if (totalRuns >= 500) {
        badges.add(PlayerBadge(
          id: 'runs_500',
          name: 'Run Machine',
          icon: '🏃',
          description: 'Scored 500+ career runs',
          rarity: 'silver',
          count: totalRuns,
        ));
      }
      if (totalRuns >= 1000) {
        badges.add(PlayerBadge(
          id: 'runs_1000',
          name: 'Run King',
          icon: '👑',
          description: 'Scored 1000+ career runs',
          rarity: 'gold',
          count: totalRuns,
        ));
      }
      if (totalSixes >= 10) {
        badges.add(PlayerBadge(
          id: 'six_machine',
          name: 'Six Machine',
          icon: '💪',
          description: 'Hit 10+ career sixes',
          rarity: totalSixes >= 50 ? 'gold' : 'silver',
          count: totalSixes,
        ));
      }
      if (totalFours >= 20) {
        badges.add(PlayerBadge(
          id: 'boundary_king',
          name: 'Boundary King',
          icon: '🎯',
          description: 'Hit 20+ career fours',
          rarity: totalFours >= 100 ? 'gold' : 'silver',
          count: totalFours,
        ));
      }
      if (highestScore >= 50) {
        String tier;
        String rarity;
        if (highestScore >= 100) {
          tier = '${highestScore}*';
          rarity = 'gold';
        } else {
          tier = '$highestScore';
          rarity = 'silver';
        }
        badges.add(PlayerBadge(
          id: 'highest_score',
          name: 'Personal Best: $tier',
          icon: '📈',
          description: 'Highest individual score',
          rarity: rarity,
        ));
      }

      // Bowling milestones
      if (fiveWicketHauls > 0) {
        badges.add(PlayerBadge(
          id: 'five_wickets',
          name: 'Five-For Hero',
          icon: '🎳',
          description: 'Took 5+ wickets in an innings',
          rarity: fiveWicketHauls >= 3 ? 'diamond' : 'gold',
          count: fiveWicketHauls,
        ));
      }
      if (threeWicketHauls > 0) {
        badges.add(PlayerBadge(
          id: 'three_wickets',
          name: 'Wicket Taker',
          icon: '🎯',
          description: 'Took 3+ wickets in an innings',
          rarity: threeWicketHauls >= 5 ? 'gold' : 'silver',
          count: threeWicketHauls,
        ));
      }
      if (hatTricks > 0) {
        badges.add(PlayerBadge(
          id: 'hat_trick',
          name: 'Hat-Trick Hero',
          icon: '🎩',
          description: 'Took 3 wickets on consecutive balls',
          rarity: 'diamond',
          count: hatTricks,
        ));
      }
      if (totalWickets >= 25) {
        badges.add(PlayerBadge(
          id: 'wickets_25',
          name: 'Wicket Collector',
          icon: '🎳',
          description: 'Took 25+ career wickets',
          rarity: totalWickets >= 100 ? 'diamond' : totalWickets >= 50 ? 'gold' : 'silver',
          count: totalWickets,
        ));
      }
      if (maidenOvers >= 5) {
        badges.add(PlayerBadge(
          id: 'maiden_master',
          name: 'Maiden Master',
          icon: '🛡️',
          description: 'Bowled 5+ maiden overs',
          rarity: maidenOvers >= 20 ? 'gold' : 'silver',
          count: maidenOvers,
        ));
      }

      // Sort by rarity (diamond > gold > silver > bronze)
      const rarityOrder = {'diamond': 0, 'gold': 1, 'silver': 2, 'bronze': 3};
      badges.sort((a, b) =>
          (rarityOrder[a.rarity] ?? 4).compareTo(rarityOrder[b.rarity] ?? 4));

      return badges;
    } catch (e) {
      debugPrint('Error computing achievements: $e');
      return [];
    }
  }
}
