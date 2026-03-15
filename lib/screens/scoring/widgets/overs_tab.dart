import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/ball_model.dart';

/// The OVERS tab — shows an ESPN-style over-by-over breakdown.
class OversTab extends StatelessWidget {
  final List<BallModel> balls;
  final Map<int, List<BallModel>> ballsByOver;

  final int totalRuns;
  final int totalWickets;
  final double totalOvers;

  final String battingTeamName;
  final int? firstInningsScore;
  final int inningsNumber;

  /// Lookup from player ID → display name.
  final Map<String, String> playerNameLookup;

  final Color Function(BallModel) getBallColor;

  const OversTab({
    super.key,
    required this.balls,
    required this.ballsByOver,
    required this.totalRuns,
    required this.totalWickets,
    required this.totalOvers,
    required this.battingTeamName,
    this.firstInningsScore,
    required this.inningsNumber,
    required this.playerNameLookup,
    required this.getBallColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Score summary bar
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.adminColor, AppColors.adminGradientDark],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    battingTeamName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(children: [
                    Text(
                      '$totalRuns',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      '-$totalWickets  ($totalOvers)',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 15,
                      ),
                    ),
                  ]),
                ],
              ),
              const Spacer(),
              if (firstInningsScore != null && inningsNumber == 2)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Target ${firstInningsScore! + 1}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      'Need ${(firstInningsScore! + 1) - totalRuns}',
                      style: const TextStyle(
                        color: AppColors.tournament,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),

        // Over-by-over list
        Expanded(
          child: balls.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('🏏',
                          style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 12),
                      Text(
                        'No overs yet',
                        style: TextStyle(
                            color: Colors.white38, fontSize: 15),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: ballsByOver.entries
                      .toList()
                      .reversed
                      .map((e) => _OverCard(
                            over: e.key,
                            balls: e.value,
                            playerNameLookup: playerNameLookup,
                            getBallColor: getBallColor,
                          ))
                      .toList(),
                ),
        ),
      ],
    );
  }
}

// ─── Over Card ────────────────────────────────────────────────────────────────

class _OverCard extends StatelessWidget {
  final int over;
  final List<BallModel> balls;
  final Map<String, String> playerNameLookup;
  final Color Function(BallModel) getBallColor;

  const _OverCard({
    required this.over,
    required this.balls,
    required this.playerNameLookup,
    required this.getBallColor,
  });

  @override
  Widget build(BuildContext context) {
    final overRuns = balls.fold(0, (sum, b) => sum + b.runs);
    final overWickets = balls.where((b) => b.isWicket).length;
    final bowlerName = balls.isNotEmpty
        ? (balls.first.bowlerName ??
            playerNameLookup[balls.first.bowlerId] ??
            'Bowler')
        : 'Bowler';

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: AppColors.scoringBg,
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Over header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.adminColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Ov $over',
                    style: const TextStyle(
                      color: AppColors.adminColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    bowlerName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                Text(
                  '$overRuns run${overRuns != 1 ? "s" : ""}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (overWickets > 0) ...[
                  const SizedBox(width: 6),
                  Text(
                    '· $overWickets wkt',
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Balls row
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Wrap(
              spacing: 5,
              children: balls.map((ball) {
                final color = getBallColor(ball);
                return Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: color == Colors.white24
                        ? Border.all(color: Colors.white24)
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      ball.displayLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
