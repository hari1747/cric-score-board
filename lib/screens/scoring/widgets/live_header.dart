import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/ball_model.dart';

/// ESPN-style live score header shown at the top of the scoring tab.
class LiveHeader extends StatelessWidget {
  final int totalRuns;
  final int totalWickets;
  final num totalOvers;
  final int matchOvers;
  final List<BallModel> currentOverBalls;

  // Innings info
  final int inningsNumber;
  final String battingName;
  final String bowlingName;

  // 1st innings info (shown in 2nd innings)
  final String inn1TeamName;
  final int inn1Runs;
  final int inn1Wickets;
  final String inn1Overs; // already formatted, e.g. "20.0"

  // Match state
  final bool isCompleted;
  final int? target;
  final int? needRuns;
  final String resultText; // e.g. "Team A won by 5 wickets" — empty if ongoing

  // Current players
  final String? striker;
  final String? strikerName;
  final String? nonStrikerName;
  final String? bowlerName;

  // Individual player stats
  final int strikerRuns;
  final int strikerBalls;
  final int nonStrikerRuns;
  final int nonStrikerBalls;
  final int bowlerWickets;
  final int bowlerRunsConceded;
  final int bowlerBallsBowled;

  // For the "tap to select players" prompt
  final bool hasBattingPlayers;
  final bool hasBowlingPlayers;
  final VoidCallback onSelectPlayers;

  // Quick-change buttons (null = hide the button)
  final VoidCallback? onChangeStriker;
  final VoidCallback? onChangeBowler;

  // Ball-colour helper
  final Color Function(BallModel) getBallColor;

  const LiveHeader({
    super.key,
    required this.totalRuns,
    required this.totalWickets,
    required this.totalOvers,
    required this.matchOvers,
    required this.currentOverBalls,
    required this.inningsNumber,
    required this.battingName,
    required this.bowlingName,
    required this.inn1TeamName,
    required this.inn1Runs,
    required this.inn1Wickets,
    required this.inn1Overs,
    required this.isCompleted,
    this.target,
    this.needRuns,
    this.resultText = '',
    this.striker,
    this.strikerName,
    this.nonStrikerName,
    this.bowlerName,
    this.strikerRuns = 0,
    this.strikerBalls = 0,
    this.nonStrikerRuns = 0,
    this.nonStrikerBalls = 0,
    this.bowlerWickets = 0,
    this.bowlerRunsConceded = 0,
    this.bowlerBallsBowled = 0,
    required this.hasBattingPlayers,
    required this.hasBowlingPlayers,
    required this.onSelectPlayers,
    this.onChangeStriker,
    this.onChangeBowler,
    required this.getBallColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navyCardLight, AppColors.navyCard],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Score rows ──────────────────────────────────────────────
          if (inningsNumber == 2 || isCompleted) ...[
            // 1st innings (smaller, above)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Row(
                children: [
                  Text(
                    inn1TeamName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$inn1Runs-$inn1Wickets ($inn1Overs)',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // 2nd innings (larger, current)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    battingName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$totalRuns',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '-$totalWickets',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6, left: 8),
                    child: Text(
                      '($totalOvers / $matchOvers ov)',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (!isCompleted && target != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Target $target',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            needRuns != null && needRuns! > 0
                                ? 'Need $needRuns'
                                : '🎉 Won!',
                            style: const TextStyle(
                              color: AppColors.tournament,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            // Result line (when completed)
            if (isCompleted && resultText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                child: Text(
                  resultText,
                  style: const TextStyle(
                    color: AppColors.tournament,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ] else ...[
            // ── 1st innings only: single large score ─────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Row(children: [
                Text(
                  battingName.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: Colors.white.withOpacity(0.15),
                  ),
                  child: const Text(
                    '1st Innings',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$totalRuns',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 50,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      '-$totalWickets',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7, left: 10),
                    child: Text(
                      '($totalOvers / $matchOvers ov)',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.55),
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ── CRR / Projected / RRR row ───────────────────────────────
          if (!isCompleted && totalOvers > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
              child: Builder(builder: (context) {
                final crr = totalRuns / (totalOvers == 0 ? 1 : totalOvers);
                return Row(
                  children: [
                    Text(
                      'CRR: ${crr.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.55),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 16),
                    if (inningsNumber == 1)
                      Text(
                        'Projected: ${(crr * matchOvers).round()}',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.55),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (inningsNumber == 2 &&
                        target != null &&
                        needRuns != null &&
                        needRuns! > 0) ...[
                      Builder(builder: (context) {
                        final remainOvers = matchOvers - totalOvers;
                        if (remainOvers <= 0) return const SizedBox.shrink();
                        final rrr = needRuns! / remainOvers;
                        return Text(
                          'RRR: ${rrr.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: rrr > crr
                                ? AppColors.wagonWheelWicket.withOpacity(0.8)
                                : AppColors.neonGreen.withOpacity(0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      }),
                    ],
                  ],
                );
              }),
            ),

          // ── Players row ─────────────────────────────────────────────
          if (striker != null)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.black.withOpacity(0.2),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Batting side ──────────────────────────────────────
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Text('🏏 ', style: TextStyle(fontSize: 11)),
                          Flexible(
                            child: Text(
                              strikerName ?? '',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Text(
                            ' *',
                            style: TextStyle(
                              color: AppColors.tournament,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$strikerRuns ($strikerBalls)',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ]),
                        if (nonStrikerName != null &&
                            nonStrikerName!.isNotEmpty)
                          Row(children: [
                            Flexible(
                              child: Text(
                                nonStrikerName!,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.5),
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$nonStrikerRuns ($nonStrikerBalls)',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.5),
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ]),
                        // Swap Strike button — swaps striker ↔ non-striker
                        if (onChangeStriker != null)
                          GestureDetector(
                            onTap: onChangeStriker,
                            child: Container(
                              margin: const EdgeInsets.only(top: 5),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.3)),
                                color: Colors.white.withOpacity(0.07),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.swap_vert,
                                      color: AppColors.tournament, size: 10),
                                  SizedBox(width: 3),
                                  Text(
                                    'Swap Strike',
                                    style: TextStyle(
                                      color: AppColors.tournament,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // ── Bowling side ──────────────────────────────────────
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        '🎳 Bowling',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                      Text(
                        bowlerName ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${bowlerBallsBowled ~/ 6}.${bowlerBallsBowled % 6}-$bowlerRunsConceded-$bowlerWickets',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                      // Change Bowler button
                      if (onChangeBowler != null)
                        GestureDetector(
                          onTap: onChangeBowler,
                          child: Container(
                            margin: const EdgeInsets.only(top: 5),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.3)),
                              color: Colors.white.withOpacity(0.07),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.swap_horiz,
                                    color: AppColors.tournament, size: 10),
                                SizedBox(width: 3),
                                Text(
                                  'Change Bowler',
                                  style: TextStyle(
                                    color: AppColors.tournament,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            )
          else
            GestureDetector(
              onTap: hasBattingPlayers && hasBowlingPlayers
                  ? onSelectPlayers
                  : null,
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.black.withOpacity(0.2),
                  border: Border.all(
                      color: Colors.white.withOpacity(0.25)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.person_add_outlined,
                      color: hasBattingPlayers && hasBowlingPlayers
                          ? Colors.white70
                          : Colors.white38,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      !hasBattingPlayers || !hasBowlingPlayers
                          ? 'Add players to teams first'
                          : 'Tap to select batsmen & bowler',
                      style: TextStyle(
                        color: hasBattingPlayers && hasBowlingPlayers
                            ? Colors.white70
                            : Colors.white38,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── This over balls ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(children: [
              Text(
                'This over  ',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.5), fontSize: 12),
              ),
              ...currentOverBalls.map((ball) => Container(
                    margin: const EdgeInsets.only(right: 5),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: getBallColor(ball),
                      border: ball.edited
                          ? Border.all(color: Colors.yellow, width: 2)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        ball.displayLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  )),
              if (currentOverBalls.isEmpty)
                Row(
                  children: List.generate(
                    6,
                    (_) => Container(
                      margin: const EdgeInsets.only(right: 5),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withOpacity(0.25)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}
