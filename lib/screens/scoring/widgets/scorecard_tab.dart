import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/ball_model.dart';

/// The SCORECARD tab — shows batting + bowling tables plus an over summary.
class ScorecardTab extends StatelessWidget {
  final int totalRuns;
  final int totalWickets;
  final num totalOvers;
  final int matchOvers;

  final Map<String, Map<String, int>> batsmanStats;
  final Map<String, Map<String, int>> bowlerStats;
  final Map<int, List<BallModel>> ballsByOver;

  final bool isCompleted;
  final String battingTeamName;

  final Color Function(BallModel) getBallColor;

  const ScorecardTab({
    super.key,
    required this.totalRuns,
    required this.totalWickets,
    required this.totalOvers,
    required this.matchOvers,
    required this.batsmanStats,
    required this.bowlerStats,
    required this.ballsByOver,
    required this.isCompleted,
    required this.battingTeamName,
    required this.getBallColor,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Result banner when completed
          if (isCompleted) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: AppColors.adminColor.withOpacity(0.12),
                border: Border.all(
                    color: AppColors.adminColor.withOpacity(0.3)),
              ),
              child: Text(
                'Match Completed · $battingTeamName $totalRuns-$totalWickets ($totalOvers ov)',
                style: const TextStyle(
                  color: AppColors.adminColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Summary card (Score / Overs / RR)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [AppColors.adminColor, AppColors.adminColorDark],
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SummaryItem(
                    label: 'Score',
                    value: '$totalRuns/$totalWickets'),
                _SummaryItem(
                    label: 'Overs',
                    value: '$totalOvers/$matchOvers'),
                _SummaryItem(
                  label: 'RR',
                  value: totalOvers > 0
                      ? (totalRuns / totalOvers).toStringAsFixed(2)
                      : '0.00',
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Batting table ──────────────────────────────────────────
          _SectionHeader(title: 'BATTING'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: AppColors.scoringBg,
            ),
            child: Column(
              children: [
                _TableHeader(
                    columns: const [' R', ' B', '4s', '6s', ' SR']),
                Divider(
                    color: Colors.white.withOpacity(0.06), height: 1),
                if (batsmanStats.isEmpty)
                  const _EmptyRow(text: 'No batting data yet')
                else
                  ...batsmanStats.entries.map((e) => _BatsmanRow(
                      name: e.key, stats: e.value)),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Bowling table ─────────────────────────────────────────
          _SectionHeader(title: 'BOWLING'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: AppColors.scoringBg,
            ),
            child: Column(
              children: [
                _TableHeader(
                    columns: const [' O', ' R', ' W', 'Wd', 'Nb'],
                    label: 'Bowler'),
                Divider(
                    color: Colors.white.withOpacity(0.06), height: 1),
                if (bowlerStats.isEmpty)
                  const _EmptyRow(text: 'No bowling data yet')
                else
                  ...bowlerStats.entries.map((e) => _BowlerRow(
                      name: e.key, stats: e.value)),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Over summary ──────────────────────────────────────────
          _SectionHeader(title: 'OVER SUMMARY'),
          const SizedBox(height: 8),
          ...ballsByOver.entries.map(
            (e) => _OverSummaryCard(
              over: e.key,
              balls: e.value,
              getBallColor: getBallColor,
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─── Private helper widgets ───────────────────────────────────────────────────

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: TextStyle(
              color: Colors.white.withOpacity(0.7), fontSize: 12),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: AppColors.adminColor,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _TableHeader extends StatelessWidget {
  final List<String> columns;
  final String label;

  const _TableHeader(
      {required this.columns, this.label = 'Batsman'});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ...columns.map(
            (h) => SizedBox(
              width: 36,
              child: Text(
                h,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  final String text;
  const _EmptyRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child:
          Text(text, style: const TextStyle(color: Colors.white38)),
    );
  }
}

class _BatsmanRow extends StatelessWidget {
  final String name;
  final Map<String, int> stats;

  const _BatsmanRow({required this.name, required this.stats});

  @override
  Widget build(BuildContext context) {
    final runs = stats['runs'] ?? 0;
    final balls = stats['balls'] ?? 0;
    final sr =
        balls > 0 ? (runs / balls * 100).toStringAsFixed(1) : '0.0';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _StatCell('$runs', highlight: true),
              _StatCell('$balls'),
              _StatCell('${stats['fours']}'),
              _StatCell('${stats['sixes']}'),
              _StatCell(sr),
            ],
          ),
        ),
        Divider(color: Colors.white.withOpacity(0.04), height: 1),
      ],
    );
  }
}

class _BowlerRow extends StatelessWidget {
  final String name;
  final Map<String, int> stats;

  const _BowlerRow({required this.name, required this.stats});

  @override
  Widget build(BuildContext context) {
    final balls = stats['balls'] ?? 0;
    final overs = '${balls ~/ 6}.${balls % 6}';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _StatCell(overs),
              _StatCell('${stats['runs']}'),
              _StatCell('${stats['wickets']}', highlight: true),
              _StatCell('${stats['wides']}'),
              _StatCell('${stats['noballs']}'),
            ],
          ),
        ),
        Divider(color: Colors.white.withOpacity(0.04), height: 1),
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  final String value;
  final bool highlight;

  const _StatCell(this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: TextStyle(
          color:
              highlight ? AppColors.adminColor : Colors.white,
          fontSize: 13,
          fontWeight:
              highlight ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _OverSummaryCard extends StatelessWidget {
  final int over;
  final List<BallModel> balls;
  final Color Function(BallModel) getBallColor;

  const _OverSummaryCard({
    required this.over,
    required this.balls,
    required this.getBallColor,
  });

  @override
  Widget build(BuildContext context) {
    final overRuns = balls.fold(0, (sum, b) => sum + b.runs);
    final overWickets = balls.where((b) => b.isWicket).length;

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
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.adminColor.withOpacity(0.15),
            ),
            child: Center(
              child: Text(
                '$over',
                style: const TextStyle(
                  color: AppColors.adminColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: balls.map((ball) {
                return Container(
                  margin: const EdgeInsets.only(right: 4),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: getBallColor(ball),
                  ),
                  child: Center(
                    child: Text(
                      ball.displayLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$overRuns runs',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              if (overWickets > 0)
                Text(
                  '$overWickets wkt',
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
