import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';

// ═══════════════════════════════════════════════════════════════════
// WAGON WHEEL — shows shot directions on a cricket field
// ═══════════════════════════════════════════════════════════════════

/// Data for a single shot on the wagon wheel.
class WagonWheelShot {
  final double direction; // 0-360 degrees (0 = straight, clockwise)
  final int runs;

  const WagonWheelShot({required this.direction, required this.runs});
}

/// Displays a wagon wheel showing where shots were played.
class WagonWheelChart extends StatelessWidget {
  final List<WagonWheelShot> shots;
  final String? playerName;
  final double size;

  const WagonWheelChart({
    super.key,
    required this.shots,
    this.playerName,
    this.size = 260,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (playerName != null && playerName!.isNotEmpty) ...[
          Text(
            playerName!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.county.withOpacity(0.08),
            border: Border.all(
              color: AppColors.county.withOpacity(0.2),
              width: 1.5,
            ),
          ),
          child: CustomPaint(
            size: Size(size, size),
            painter: _WagonWheelPainter(shots: shots),
          ),
        ),
        const SizedBox(height: 12),
        // Legend
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendDot('1s', AppColors.chartInn1),
            const SizedBox(width: 12),
            _legendDot('2s', AppColors.chartInn2),
            const SizedBox(width: 12),
            _legendDot('3s', AppColors.accent),
            const SizedBox(width: 12),
            _legendDot('4s', AppColors.wagonWheelPurple),
            const SizedBox(width: 12),
            _legendDot('6s', AppColors.wagonWheelWicket),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// WAGON WHEEL PAINTER
// ═══════════════════════════════════════════════════════════════════

class _WagonWheelPainter extends CustomPainter {
  final List<WagonWheelShot> shots;

  _WagonWheelPainter({required this.shots});

  static Color _colorForRuns(int runs) {
    switch (runs) {
      case 1:
        return AppColors.chartInn1;
      case 2:
        return AppColors.chartInn2;
      case 3:
        return AppColors.accent;
      case 4:
        return AppColors.wagonWheelPurple;
      case 6:
        return AppColors.wagonWheelWicket;
      default:
        return AppColors.dotGray;
    }
  }

  static double _strokeForRuns(int runs) {
    if (runs >= 6) return 3.5;
    if (runs >= 4) return 3.0;
    if (runs >= 3) return 2.5;
    if (runs >= 2) return 2.0;
    return 1.5;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;

    // Draw field rings
    final ringPaint = Paint()
      ..color = AppColors.county.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawCircle(center, radius * 0.33, ringPaint);
    canvas.drawCircle(center, radius * 0.66, ringPaint);
    canvas.drawCircle(center, radius, ringPaint);

    // Draw pitch rectangle
    final pitchPaint = Paint()
      ..color = AppColors.pitchBrown.withOpacity(0.4)
      ..style = PaintingStyle.fill;
    final pitchW = size.width * 0.04;
    final pitchH = size.height * 0.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: pitchW, height: pitchH),
        const Radius.circular(2),
      ),
      pitchPaint,
    );

    // Draw crosshair lines (faint)
    final crossPaint = Paint()
      ..color = AppColors.county.withOpacity(0.08)
      ..strokeWidth = 0.5;
    // Vertical
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      crossPaint,
    );
    // Horizontal
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      crossPaint,
    );

    // Draw batsman dot at center
    canvas.drawCircle(
      center,
      4,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      center,
      4,
      Paint()
        ..color = AppColors.adminColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Draw shot lines
    for (final shot in shots) {
      if (shot.runs <= 0) continue;

      // Convert direction to radians (0° = top/straight, clockwise)
      final radians = (shot.direction - 90) * math.pi / 180;

      // Line length proportional to runs (min 40%, max 95% of radius)
      final lengthFraction = shot.runs >= 6
          ? 0.95
          : shot.runs >= 4
              ? 0.85
              : shot.runs >= 3
                  ? 0.72
                  : shot.runs >= 2
                      ? 0.60
                      : 0.45;

      final endX = center.dx + radius * lengthFraction * math.cos(radians);
      final endY = center.dy + radius * lengthFraction * math.sin(radians);

      final shotPaint = Paint()
        ..color = _colorForRuns(shot.runs)
        ..strokeWidth = _strokeForRuns(shot.runs)
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(center, Offset(endX, endY), shotPaint);

      // Draw dot at the end of line
      canvas.drawCircle(
        Offset(endX, endY),
        shot.runs >= 4 ? 4 : 3,
        Paint()..color = _colorForRuns(shot.runs),
      );
    }

    // Label: "Off" at left, "Leg" at right (for right-handed batsman)
    final offTp = TextPainter(
      text: TextSpan(
        text: 'Off',
        style: TextStyle(
          color: AppColors.county.withOpacity(0.4),
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    offTp.paint(canvas, Offset(6, center.dy - offTp.height / 2));

    final legTp = TextPainter(
      text: TextSpan(
        text: 'Leg',
        style: TextStyle(
          color: AppColors.county.withOpacity(0.4),
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    legTp.paint(
        canvas, Offset(size.width - legTp.width - 6, center.dy - legTp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _WagonWheelPainter oldDelegate) {
    return oldDelegate.shots.length != shots.length;
  }
}

// ═══════════════════════════════════════════════════════════════════
// SHOT DIRECTION PICKER — circular field overlay for selecting direction
// ═══════════════════════════════════════════════════════════════════

/// Shows a circular cricket field and returns the direction angle (0-360)
/// where the user taps. Returns null if dismissed.
Future<double?> showShotDirectionPicker(BuildContext context, int runs) async {
  return showDialog<double>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) => _ShotDirectionPickerDialog(runs: runs),
  );
}

class _ShotDirectionPickerDialog extends StatefulWidget {
  final int runs;

  const _ShotDirectionPickerDialog({required this.runs});

  @override
  State<_ShotDirectionPickerDialog> createState() =>
      _ShotDirectionPickerDialogState();
}

class _ShotDirectionPickerDialogState
    extends State<_ShotDirectionPickerDialog> {
  double? _selectedAngle;

  void _onTapDown(TapDownDetails details, BoxConstraints constraints) {
    final center = Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;

    // Calculate angle in degrees (0° = top/straight, clockwise)
    var angle = math.atan2(dx, -dy) * 180 / math.pi;
    if (angle < 0) angle += 360;

    setState(() => _selectedAngle = angle);
  }

  @override
  Widget build(BuildContext context) {
    final runColor = _WagonWheelPainter._colorForRuns(widget.runs);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Title
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.scoringBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: runColor.withOpacity(0.2),
                  ),
                  child: Center(
                    child: Text(
                      '${widget.runs}',
                      style: TextStyle(
                        color: runColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Tap where the shot went',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Cricket field with tap detection
          LayoutBuilder(
            builder: (context, outerConstraints) {
              final fieldSize = math.min(
                outerConstraints.maxWidth - 16,
                MediaQuery.of(context).size.height * 0.45,
              );

              return GestureDetector(
                onTapDown: (details) =>
                    _onTapDown(details, BoxConstraints.tight(Size(fieldSize, fieldSize))),
                child: Container(
                  width: fieldSize,
                  height: fieldSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.chartInn1.withOpacity(0.25),
                        AppColors.county.withOpacity(0.35),
                      ],
                    ),
                    border: Border.all(
                      color: AppColors.county.withOpacity(0.5),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: CustomPaint(
                    size: Size(fieldSize, fieldSize),
                    painter: _DirectionPickerPainter(
                      selectedAngle: _selectedAngle,
                      runColor: runColor,
                      runs: widget.runs,
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Confirm / Skip buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Skip button
              TextButton(
                onPressed: () => Navigator.pop(context, null),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text(
                  'Skip',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              const SizedBox(width: 16),
              // Confirm button
              ElevatedButton(
                onPressed: _selectedAngle != null
                    ? () => Navigator.pop(context, _selectedAngle)
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: runColor,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade700,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: const Text(
                  'Confirm',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// DIRECTION PICKER PAINTER
// ═══════════════════════════════════════════════════════════════════

class _DirectionPickerPainter extends CustomPainter {
  final double? selectedAngle;
  final Color runColor;
  final int runs;

  _DirectionPickerPainter({
    this.selectedAngle,
    required this.runColor,
    required this.runs,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;

    // Field rings
    final ringPaint = Paint()
      ..color = Colors.white.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawCircle(center, radius * 0.33, ringPaint);
    canvas.drawCircle(center, radius * 0.66, ringPaint);

    // Pitch rectangle
    final pitchPaint = Paint()
      ..color = AppColors.pitchBrown.withOpacity(0.5)
      ..style = PaintingStyle.fill;
    final pitchW = size.width * 0.04;
    final pitchH = size.height * 0.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: pitchW, height: pitchH),
        const Radius.circular(2),
      ),
      pitchPaint,
    );

    // Crosshair lines
    final crossPaint = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..strokeWidth = 0.5;
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      crossPaint,
    );

    // Direction zone labels
    final labelStyle = TextStyle(
      color: Colors.white.withOpacity(0.45),
      fontSize: 9,
      fontWeight: FontWeight.w600,
    );

    void drawLabel(String text, double angle, double dist) {
      final rad = (angle - 90) * math.pi / 180;
      final x = center.dx + radius * dist * math.cos(rad);
      final y = center.dy + radius * dist * math.sin(rad);
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
    }

    drawLabel('Straight', 0, 0.85);
    drawLabel('Mid-On', 330, 0.85);
    drawLabel('Mid-Off', 30, 0.85);
    drawLabel('Cover', 60, 0.85);
    drawLabel('Point', 90, 0.85);
    drawLabel('Square\nLeg', 270, 0.85);
    drawLabel('Mid-\nWicket', 300, 0.85);
    drawLabel('Fine\nLeg', 225, 0.85);
    drawLabel('Third\nMan', 135, 0.85);
    drawLabel('Behind', 180, 0.85);

    // Batsman dot
    canvas.drawCircle(center, 6, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      6,
      Paint()
        ..color = AppColors.adminColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Selected shot line
    if (selectedAngle != null) {
      final radians = (selectedAngle! - 90) * math.pi / 180;
      final lengthFraction = runs >= 6
          ? 0.95
          : runs >= 4
              ? 0.85
              : 0.70;

      final endX = center.dx + radius * lengthFraction * math.cos(radians);
      final endY = center.dy + radius * lengthFraction * math.sin(radians);

      // Glow effect
      canvas.drawLine(
        center,
        Offset(endX, endY),
        Paint()
          ..color = runColor.withOpacity(0.3)
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round,
      );

      // Main line
      canvas.drawLine(
        center,
        Offset(endX, endY),
        Paint()
          ..color = runColor
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );

      // End dot
      canvas.drawCircle(
        Offset(endX, endY),
        6,
        Paint()..color = runColor,
      );
      canvas.drawCircle(
        Offset(endX, endY),
        3,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DirectionPickerPainter oldDelegate) {
    return oldDelegate.selectedAngle != selectedAngle;
  }
}
