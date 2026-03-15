import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../matches/match_result_screen.dart';

/// Shows the "Target Achieved" dialog when the chasing team wins.
void showTargetAchievedDialog({
  required BuildContext context,
  required String matchId,
  required int currentRuns,
  required int totalWickets,
  required int totalBatters,
  required int firstInningsScore,
  required Future<void> Function() onCompleteMatch,
  VoidCallback? onUndoLastBall,
}) {
  final wicketsRemaining = totalBatters - totalWickets - 1;
  final runsDiff = currentRuns - firstInningsScore;
  final winMargin = wicketsRemaining > 0
      ? '$wicketsRemaining wicket${wicketsRemaining != 1 ? "s" : ""}'
      : '$runsDiff run${runsDiff != 1 ? "s" : ""}';

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      backgroundColor: AppColors.scoringBg,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Text('🎉', style: TextStyle(fontSize: 24)),
          SizedBox(width: 8),
          Text(
            'Target Achieved!',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                colors: [AppColors.tournament, AppColors.tournamentDark],
              ),
            ),
            child: Column(
              children: [
                Text(
                  '$currentRuns / $totalWickets',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Won by $winMargin',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Target of ${firstInningsScore + 1} chased successfully!',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white.withOpacity(0.6), fontSize: 13),
          ),
        ],
      ),
      actions: [
        // ── Undo last ball ───────────────────────────────────────────
        if (onUndoLastBall != null)
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context); // close dialog
              onUndoLastBall();       // undo the ball
            },
            icon: const Icon(Icons.undo, color: Colors.orange, size: 18),
            label: const Text(
              'Undo Last Ball',
              style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        // ── Primary action ───────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () async {
              try {
                await onCompleteMatch();
                if (context.mounted) {
                  Navigator.pop(context); // close dialog
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MatchResultScreen(matchId: matchId),
                    ),
                  );
                }
              } catch (_) {
                // Error already logged & shown by the callback;
                // keep the dialog open so the user can retry or undo.
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.adminColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text(
              'Complete Match',
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Shows the "Innings Complete" dialog (after overs are up or all out).
void showInningsCompleteDialog({
  required BuildContext context,
  required String matchId,
  required int totalRuns,
  required int totalWickets,
  required int matchOvers,
  required int inningsNumber,
  required VoidCallback onStartSecondInnings,
  required Future<void> Function() onCompleteMatch,
  VoidCallback? onUndoLastBall,
}) {
  final isFirstInnings = inningsNumber == 1;

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      backgroundColor: AppColors.scoringBg,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Text('🏏', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 8),
          Text(
            isFirstInnings ? '1st Innings Over!' : 'Match Complete!',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                colors: [AppColors.adminColor, AppColors.adminColorDark],
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(children: [
                  Text(
                    '$totalRuns/$totalWickets',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    isFirstInnings ? '1st Innings Score' : 'Final Score',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ]),
                Column(children: [
                  Text(
                    '$matchOvers',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text('Overs',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ],
            ),
          ),
          if (isFirstInnings) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.tournament.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: AppColors.tournament.withOpacity(0.3)),
              ),
              child: Text(
                'Target: ${totalRuns + 1} runs',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.tournament,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        // ── Undo last ball ───────────────────────────────────────────
        if (onUndoLastBall != null)
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context); // close dialog first
              onUndoLastBall();       // then undo the ball
            },
            icon: const Icon(Icons.undo, color: Colors.orange, size: 18),
            label: const Text(
              'Undo Last Ball',
              style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        // ── Primary action ───────────────────────────────────────────
        if (isFirstInnings)
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onStartSecondInnings();
            },
            child: const Text(
              'Start 2nd Innings',
              style: TextStyle(
                color: AppColors.tournament,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          )
        else
          TextButton(
            onPressed: () async {
              try {
                await onCompleteMatch();
                if (context.mounted) {
                  Navigator.pop(context); // close dialog
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MatchResultScreen(matchId: matchId),
                    ),
                  );
                }
              } catch (_) {
                // Error already logged & shown by the callback;
                // keep the dialog open so the user can retry or undo.
              }
            },
            child: const Text(
              'Complete Match',
              style: TextStyle(
                color: AppColors.adminColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    ),
  );
}
