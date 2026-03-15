import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';

// ═══════════════════════════════════════════════════════════════════
// ANALYSIS TAB — Manhattan, Worm, Scoring Wheel, Run Rate
// ═══════════════════════════════════════════════════════════════════

class MatchAnalysisTab extends StatelessWidget {
  /// balls grouped by innings id
  final Map<String, List<Map<String, dynamic>>> ballsByInnings;

  /// ordered innings metadata (innings_number, batting_team_id, …)
  final List<Map<String, dynamic>> innings;

  /// team name resolver
  final String Function(String?) teamName;

  const MatchAnalysisTab({
    super.key,
    required this.ballsByInnings,
    required this.innings,
    required this.teamName,
  });

  // ── helpers ──────────────────────────────────────────────────────

  /// Returns runs per over for an innings: [over1Runs, over2Runs, …]
  List<int> _runsPerOver(String inningsId) {
    final balls = ballsByInnings[inningsId] ?? [];
    final overMap = <int, int>{};
    for (final b in balls) {
      final over = (b['over_number'] as int?) ?? 1;
      overMap[over] = (overMap[over] ?? 0) + ((b['runs'] as int?) ?? 0);
    }
    if (overMap.isEmpty) return [];
    final maxOver = overMap.keys.reduce(math.max);
    return List.generate(maxOver, (i) => overMap[i + 1] ?? 0);
  }

  /// Returns cumulative runs after each ball for worm chart.
  List<double> _cumulativeRuns(String inningsId) {
    final balls = ballsByInnings[inningsId] ?? [];
    // sort by over then ball
    final sorted = List<Map<String, dynamic>>.from(balls)
      ..sort((a, b) {
        final oa = (a['over_number'] as int?) ?? 0;
        final ob = (b['over_number'] as int?) ?? 0;
        if (oa != ob) return oa.compareTo(ob);
        return ((a['ball_number'] as int?) ?? 0)
            .compareTo((b['ball_number'] as int?) ?? 0);
      });
    double cumulative = 0;
    final list = <double>[0]; // start at 0
    for (final b in sorted) {
      cumulative += ((b['runs'] as int?) ?? 0);
      list.add(cumulative);
    }
    return list;
  }

  /// Returns shot distribution: {0: count, 1: count, 2: count, 3: count, 4: count, 6: count}
  Map<int, int> _shotDistribution(String inningsId) {
    final balls = ballsByInnings[inningsId] ?? [];
    final dist = <int, int>{0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 6: 0};
    for (final b in balls) {
      // Skip wides and no-balls for shot distribution
      if (b['is_wide'] == true || b['is_no_ball'] == true) continue;
      final runs = (b['runs'] as int?) ?? 0;
      if (runs == 5) {
        // 5 runs is rare, count as 'other' under 3
        dist[3] = (dist[3] ?? 0) + 1;
      } else if (runs >= 6) {
        dist[6] = (dist[6] ?? 0) + 1;
      } else {
        dist[runs] = (dist[runs] ?? 0) + 1;
      }
    }
    return dist;
  }

  /// Returns run rate per over: [rr1, rr2, …]
  List<double> _runRatePerOver(String inningsId) {
    final rpo = _runsPerOver(inningsId);
    double cumRuns = 0;
    final rates = <double>[];
    for (int i = 0; i < rpo.length; i++) {
      cumRuns += rpo[i];
      rates.add(cumRuns / (i + 1));
    }
    return rates;
  }

  @override
  Widget build(BuildContext context) {
    if (innings.isEmpty) {
      return const Center(
        child: Text('No data available',
            style: TextStyle(color: Colors.grey)),
      );
    }

    // Get innings IDs and team names
    final inn1 = innings[0];
    final inn1Id = inn1['id'] as String;
    final inn1Team = teamName(inn1['batting_team_id'] as String?);
    String? inn2Id;
    String inn2Team = '';
    if (innings.length >= 2) {
      final inn2 = innings[1];
      inn2Id = inn2['id'] as String;
      inn2Team = teamName(inn2['batting_team_id'] as String?);
    }

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Manhattan Chart ──
          _sectionTitle('Manhattan Chart', 'Runs scored per over'),
          const SizedBox(height: 8),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: AppColors.scoringBg,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
            child: CustomPaint(
              size: const Size(double.infinity, 180),
              painter: _ManhattanPainter(
                inn1Data: _runsPerOver(inn1Id),
                inn2Data: inn2Id != null ? _runsPerOver(inn2Id) : [],
                inn1Color: AppColors.chartInn1,
                inn2Color: AppColors.chartInn2,
              ),
            ),
          ),
          const SizedBox(height: 4),
          _legend(inn1Team, AppColors.chartInn1, inn2Team, AppColors.chartInn2),

          const SizedBox(height: 28),

          // ── Worm Chart ──
          _sectionTitle('Worm Chart', 'Run progression comparison'),
          const SizedBox(height: 8),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: AppColors.scoringBg,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
            child: CustomPaint(
              size: const Size(double.infinity, 180),
              painter: _WormPainter(
                inn1Data: _cumulativeRuns(inn1Id),
                inn2Data: inn2Id != null ? _cumulativeRuns(inn2Id) : [],
                inn1Color: AppColors.chartInn1,
                inn2Color: AppColors.chartInn2,
              ),
            ),
          ),
          const SizedBox(height: 4),
          _legend(inn1Team, AppColors.chartInn1, inn2Team, AppColors.chartInn2),

          const SizedBox(height: 28),

          // ── Scoring Wheel ──
          _sectionTitle('Scoring Wheel', 'Shot distribution'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildScoringWheel(inn1Id, inn1Team),
              ),
              if (inn2Id != null)
                Expanded(
                  child: _buildScoringWheel(inn2Id, inn2Team),
                ),
            ],
          ),

          const SizedBox(height: 28),

          // ── Run Rate Graph ──
          _sectionTitle('Run Rate', 'Per-over run rate progression'),
          const SizedBox(height: 8),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: AppColors.scoringBg,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
            child: CustomPaint(
              size: const Size(double.infinity, 180),
              painter: _RunRatePainter(
                inn1Data: _runRatePerOver(inn1Id),
                inn2Data: inn2Id != null ? _runRatePerOver(inn2Id) : [],
                inn1Color: AppColors.chartInn1,
                inn2Color: AppColors.chartInn2,
              ),
            ),
          ),
          const SizedBox(height: 4),
          _legend(inn1Team, AppColors.chartInn1, inn2Team, AppColors.chartInn2),

          const SizedBox(height: 32),
        ],
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: AppColors.tealAccent,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800)),
            Text(subtitle,
                style: TextStyle(
                    fontSize: 11, color: Colors.grey.shade500)),
          ],
        ),
      ],
    );
  }

  Widget _legend(String team1, Color c1, String team2, Color c2) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: c1, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(team1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        if (team2.isNotEmpty) ...[
          const SizedBox(width: 16),
          Container(width: 12, height: 12, decoration: BoxDecoration(color: c2, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 4),
          Text(team2, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ],
    );
  }

  Widget _buildScoringWheel(String inningsId, String teamName) {
    final dist = _shotDistribution(inningsId);
    final total = dist.values.fold<int>(0, (s, v) => s + v);
    if (total == 0) {
      return const Center(child: Text('No data', style: TextStyle(color: Colors.grey)));
    }

    return Column(
      children: [
        SizedBox(
          height: 130,
          width: 130,
          child: CustomPaint(
            painter: _ScoringWheelPainter(distribution: dist, total: total),
          ),
        ),
        const SizedBox(height: 8),
        Text(teamName,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          alignment: WrapAlignment.center,
          children: [
            _dotLabel('0s', dist[0] ?? 0, AppColors.dotGray),
            _dotLabel('1s', dist[1] ?? 0, AppColors.chartInn1),
            _dotLabel('2s', dist[2] ?? 0, AppColors.chartInn2),
            _dotLabel('3s', dist[3] ?? 0, AppColors.accent),
            _dotLabel('4s', dist[4] ?? 0, AppColors.wagonWheelPurple),
            _dotLabel('6s', dist[6] ?? 0, AppColors.wagonWheelWicket),
          ],
        ),
      ],
    );
  }

  Widget _dotLabel(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 2),
        Text('$label:$count', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// MANHATTAN PAINTER — bar chart, runs per over
// ═══════════════════════════════════════════════════════════════════

class _ManhattanPainter extends CustomPainter {
  final List<int> inn1Data;
  final List<int> inn2Data;
  final Color inn1Color;
  final Color inn2Color;

  _ManhattanPainter({
    required this.inn1Data,
    required this.inn2Data,
    required this.inn1Color,
    required this.inn2Color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (inn1Data.isEmpty && inn2Data.isEmpty) return;

    final maxOvers = math.max(inn1Data.length, inn2Data.length);
    final maxRuns = math.max(
      inn1Data.isEmpty ? 0 : inn1Data.reduce(math.max),
      inn2Data.isEmpty ? 0 : inn2Data.reduce(math.max),
    );
    if (maxOvers == 0 || maxRuns == 0) return;

    final leftPad = 28.0;
    final bottomPad = 20.0;
    final chartW = size.width - leftPad - 8;
    final chartH = size.height - bottomPad - 8;
    final barGroupW = chartW / maxOvers;
    final barW = inn2Data.isEmpty
        ? barGroupW * 0.6
        : barGroupW * 0.35;

    // Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 0.5;
    final textStyle = const TextStyle(color: Colors.white38, fontSize: 9);

    for (int i = 0; i <= 4; i++) {
      final y = 8 + chartH - (chartH * i / 4);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - 8, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '${(maxRuns * i / 4).round()}', style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 4, y - tp.height / 2));
    }

    // Bars
    for (int i = 0; i < maxOvers; i++) {
      final x = leftPad + i * barGroupW;

      // Inn 1
      if (i < inn1Data.length && inn1Data[i] > 0) {
        final h = (inn1Data[i] / maxRuns) * chartH;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            inn2Data.isEmpty ? x + barGroupW * 0.2 : x + barGroupW * 0.05,
            8 + chartH - h, barW, h),
          const Radius.circular(2),
        );
        canvas.drawRRect(rect, Paint()..color = inn1Color);
      }

      // Inn 2
      if (i < inn2Data.length && inn2Data[i] > 0) {
        final h = (inn2Data[i] / maxRuns) * chartH;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x + barGroupW * 0.5, 8 + chartH - h, barW, h),
          const Radius.circular(2),
        );
        canvas.drawRRect(rect, Paint()..color = inn2Color);
      }

      // Over label
      if (maxOvers <= 20 || (i + 1) % 2 == 0 || i == 0) {
        final tp = TextPainter(
          text: TextSpan(text: '${i + 1}', style: textStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + barGroupW / 2 - tp.width / 2, 8 + chartH + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ═══════════════════════════════════════════════════════════════════
// WORM PAINTER — cumulative run progression
// ═══════════════════════════════════════════════════════════════════

class _WormPainter extends CustomPainter {
  final List<double> inn1Data;
  final List<double> inn2Data;
  final Color inn1Color;
  final Color inn2Color;

  _WormPainter({
    required this.inn1Data,
    required this.inn2Data,
    required this.inn1Color,
    required this.inn2Color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (inn1Data.isEmpty && inn2Data.isEmpty) return;

    final maxBalls = math.max(inn1Data.length, inn2Data.length);
    final maxRuns = math.max(
      inn1Data.isEmpty ? 0.0 : inn1Data.reduce(math.max),
      inn2Data.isEmpty ? 0.0 : inn2Data.reduce(math.max),
    );
    if (maxBalls <= 1 || maxRuns == 0) return;

    final leftPad = 28.0;
    final bottomPad = 20.0;
    final chartW = size.width - leftPad - 8;
    final chartH = size.height - bottomPad - 8;

    // Grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 0.5;
    final textStyle = const TextStyle(color: Colors.white38, fontSize: 9);

    for (int i = 0; i <= 4; i++) {
      final y = 8 + chartH - (chartH * i / 4);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - 8, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '${(maxRuns * i / 4).round()}', style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 4, y - tp.height / 2));
    }

    // Draw line for each innings
    void drawLine(List<double> data, Color color) {
      if (data.length < 2) return;
      final path = Path();
      for (int i = 0; i < data.length; i++) {
        final x = leftPad + (i / (maxBalls - 1)) * chartW;
        final y = 8 + chartH - (data[i] / maxRuns) * chartH;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    drawLine(inn1Data, inn1Color);
    drawLine(inn2Data, inn2Color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ═══════════════════════════════════════════════════════════════════
// SCORING WHEEL PAINTER — donut chart
// ═══════════════════════════════════════════════════════════════════

class _ScoringWheelPainter extends CustomPainter {
  final Map<int, int> distribution;
  final int total;

  static const _colors = {
    0: AppColors.dotGray, // dots
    1: AppColors.chartInn1, // singles
    2: AppColors.chartInn2, // doubles
    3: AppColors.accent, // triples
    4: AppColors.wagonWheelPurple, // fours
    6: AppColors.wagonWheelWicket, // sixes
  };

  _ScoringWheelPainter({required this.distribution, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    final innerRadius = radius * 0.55;

    double startAngle = -math.pi / 2;

    for (final entry in [0, 1, 2, 3, 4, 6]) {
      final count = distribution[entry] ?? 0;
      if (count == 0) continue;
      final sweep = (count / total) * 2 * math.pi;
      final paint = Paint()
        ..color = _colors[entry] ?? Colors.grey
        ..style = PaintingStyle.fill;

      final path = Path()
        ..addArc(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          sweep,
        )
        ..arcTo(
          Rect.fromCircle(center: center, radius: innerRadius),
          startAngle + sweep,
          -sweep,
          false,
        )
        ..close();

      canvas.drawPath(path, paint);

      // Gap between slices
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.inputBg
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      startAngle += sweep;
    }

    // Center text
    final tp = TextPainter(
      text: TextSpan(
        text: '$total\nballs',
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ═══════════════════════════════════════════════════════════════════
// RUN RATE PAINTER — line chart
// ═══════════════════════════════════════════════════════════════════

class _RunRatePainter extends CustomPainter {
  final List<double> inn1Data;
  final List<double> inn2Data;
  final Color inn1Color;
  final Color inn2Color;

  _RunRatePainter({
    required this.inn1Data,
    required this.inn2Data,
    required this.inn1Color,
    required this.inn2Color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (inn1Data.isEmpty && inn2Data.isEmpty) return;

    final maxOvers = math.max(inn1Data.length, inn2Data.length);
    final maxRR = math.max(
      inn1Data.isEmpty ? 0.0 : inn1Data.reduce(math.max),
      inn2Data.isEmpty ? 0.0 : inn2Data.reduce(math.max),
    );
    if (maxOvers == 0 || maxRR == 0) return;

    // Round up max RR for a cleaner Y axis
    final yMax = (maxRR.ceil() + 1).toDouble();

    final leftPad = 28.0;
    final bottomPad = 20.0;
    final chartW = size.width - leftPad - 8;
    final chartH = size.height - bottomPad - 8;

    // Grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 0.5;
    final textStyle = const TextStyle(color: Colors.white38, fontSize: 9);

    for (int i = 0; i <= 4; i++) {
      final y = 8 + chartH - (chartH * i / 4);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - 8, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: (yMax * i / 4).toStringAsFixed(1), style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 4, y - tp.height / 2));
    }

    // Over labels
    for (int i = 0; i < maxOvers; i++) {
      if (maxOvers <= 20 || (i + 1) % 2 == 0 || i == 0) {
        final x = leftPad + (i / math.max(1, maxOvers - 1)) * chartW;
        final tp = TextPainter(
          text: TextSpan(text: '${i + 1}', style: textStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, 8 + chartH + 4));
      }
    }

    // Draw lines
    void drawLine(List<double> data, Color color) {
      if (data.length < 2) return;
      final path = Path();
      for (int i = 0; i < data.length; i++) {
        final x = leftPad + (i / math.max(1, maxOvers - 1)) * chartW;
        final y = 8 + chartH - (data[i] / yMax) * chartH;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // Dots at each point
      for (int i = 0; i < data.length; i++) {
        final x = leftPad + (i / math.max(1, maxOvers - 1)) * chartW;
        final y = 8 + chartH - (data[i] / yMax) * chartH;
        canvas.drawCircle(Offset(x, y), 3, Paint()..color = color);
        canvas.drawCircle(
          Offset(x, y), 1.5,
          Paint()..color = AppColors.scoringBg,
        );
      }
    }

    drawLine(inn1Data, inn1Color);
    drawLine(inn2Data, inn2Color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
