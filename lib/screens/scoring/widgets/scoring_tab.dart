import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import 'package:flutter/services.dart';
import '../../../models/ball_model.dart';

// ─── Color constants (matching scoreboard dark theme) ─────────────────────────
const _navy = AppColors.navyCard;
const _navyLight = AppColors.navyCardLight;
const _orange = AppColors.primary;
const _neonGreen = AppColors.neonGreen;
const _boundaryGreen = AppColors.wagonWheelFour;
const _wicketRed = AppColors.wagonWheelWicket;
const _extrasAmber = AppColors.wagonWheelExtra;
const _byePurple = Color(0xFFAA00FF);
const _white = Colors.white;
const _white70 = Colors.white70;

// ─── Scoring Tab ───────────────────────────────────────────────────────────────

/// The main LIVE scoring tab content (run buttons + extras + ball history).
/// For completed matches this widget shows a "Scoring is locked" banner instead.
class ScoringTab extends StatelessWidget {
  final int totalRuns;
  final int totalWickets;
  final int matchOvers;
  final bool isCompleted;
  final bool isWatchOnly;

  /// Pre-built live header widget (LiveHeader) passed from ScoringScreen.
  final Widget liveHeader;

  /// All balls for the recent-balls history list.
  final List<BallModel> balls;

  // Scoring callbacks
  final void Function(int runs) onAddRuns;
  final VoidCallback onShowWidePicker;
  final VoidCallback onShowNoBallPicker;
  final void Function() onBye;
  final void Function() onLegBye;
  final VoidCallback onShowWicketDialog;
  final void Function(BallModel) onEditBall;
  final VoidCallback? onUndo;
  final VoidCallback? onShowOtherRunsPicker;
  final bool canUndo;

  final Color Function(BallModel) getHistoryBallColor;

  const ScoringTab({
    super.key,
    required this.totalRuns,
    required this.totalWickets,
    required this.matchOvers,
    required this.isCompleted,
    this.isWatchOnly = false,
    required this.liveHeader,
    required this.balls,
    required this.onAddRuns,
    required this.onShowWidePicker,
    required this.onShowNoBallPicker,
    required this.onBye,
    required this.onLegBye,
    required this.onShowWicketDialog,
    required this.onEditBall,
    required this.getHistoryBallColor,
    this.onUndo,
    this.onShowOtherRunsPicker,
    this.canUndo = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isCompleted) {
      return _CompletedMatchBanner(
        totalRuns: totalRuns,
        totalWickets: totalWickets,
        matchOvers: matchOvers,
      );
    }

    return Column(
      children: [
        // ESPN-style score header
        liveHeader,

        // Scoring buttons — dark navy background
        Expanded(
          child: Container(
            color: _navy,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  // Watch-only banner (replaces scoring buttons)
                  if (isWatchOnly) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: _orange.withOpacity(0.1),
                        border: Border.all(
                            color: _orange.withOpacity(0.3)),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.visibility,
                              color: _orange, size: 28),
                          SizedBox(height: 8),
                          Text(
                            'Watch Mode',
                            style: TextStyle(
                              color: _orange,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Only the designated scorer can add or edit scores.\nYou can view the scorecard, overs, and squads.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _white70,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Scoring buttons — only shown for scorer
                  if (!isWatchOnly) ...[
                    const SizedBox(height: 4),

                    // ── Row 1: 0 | 1 | 2 | UNDO ──
                    Row(
                      children: [
                        ...[0, 1, 2].map((runs) => Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: _RunButton3D(
                                  label: '$runs',
                                  onTap: () => onAddRuns(runs),
                                  bgColor: _navyLight,
                                  textColor: _white,
                                  borderColor: AppColors.buttonBlueBorder,
                                  shadowColor: AppColors.buttonShadowDark,
                                  height: 52,
                                ),
                              ),
                            )),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'UNDO',
                              icon: Icons.undo_rounded,
                              onTap: canUndo ? (onUndo ?? () {}) : () {},
                              bgColor: canUndo
                                  ? _orange.withOpacity(0.15)
                                  : _navyLight.withOpacity(0.4),
                              textColor: canUndo
                                  ? _orange
                                  : _white.withOpacity(0.25),
                              borderColor: canUndo
                                  ? _orange.withOpacity(0.4)
                                  : _white.withOpacity(0.08),
                              shadowColor: _navy,
                              height: 52,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 4),

                    // ── Row 2: 3 | 4 FOUR | 6 SIX | 5,7 ──
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: '3',
                              onTap: () => onAddRuns(3),
                              bgColor: _navyLight,
                              textColor: _white,
                              borderColor: AppColors.buttonBlueBorder,
                              shadowColor: AppColors.buttonShadowDark,
                              height: 52,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'FOUR',
                              sublabel: '4',
                              onTap: () => onAddRuns(4),
                              bgColor: _boundaryGreen,
                              textColor: _white,
                              borderColor: _neonGreen,
                              shadowColor: AppColors.buttonGreenShadow,
                              height: 52,
                              glow: true,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'SIX',
                              sublabel: '6',
                              onTap: () => onAddRuns(6),
                              bgColor: AppColors.wagonWheelSix,
                              textColor: _navy,
                              borderColor: AppColors.buttonGoldenBorder,
                              shadowColor: AppColors.buttonGoldenShadow,
                              height: 52,
                              glow: true,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: '5, 7',
                              onTap: onShowOtherRunsPicker ?? () {},
                              bgColor: _navyLight,
                              textColor: _white70,
                              borderColor: AppColors.buttonBlueBorder,
                              shadowColor: AppColors.buttonShadowDark,
                              height: 52,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 4),

                    // ── Row 3: WD | NB | BYE | LB ──
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'WD',
                              onTap: onShowWidePicker,
                              bgColor: _extrasAmber.withOpacity(0.15),
                              textColor: _extrasAmber,
                              borderColor: _extrasAmber.withOpacity(0.4),
                              shadowColor: _navy,
                              height: 48,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'NB',
                              onTap: onShowNoBallPicker,
                              bgColor: _extrasAmber.withOpacity(0.15),
                              textColor: _extrasAmber,
                              borderColor: _extrasAmber.withOpacity(0.4),
                              shadowColor: _navy,
                              height: 48,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'BYE',
                              onTap: onBye,
                              bgColor: _byePurple.withOpacity(0.15),
                              textColor: _byePurple,
                              borderColor: _byePurple.withOpacity(0.4),
                              shadowColor: _navy,
                              height: 48,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _RunButton3D(
                              label: 'LB',
                              onTap: onLegBye,
                              bgColor: _byePurple.withOpacity(0.15),
                              textColor: _byePurple,
                              borderColor: _byePurple.withOpacity(0.4),
                              shadowColor: _navy,
                              height: 48,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    // ── Row 4: WICKET (full width) ──
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: _RunButton3D(
                        label: 'OUT',
                        icon: Icons.sports_cricket,
                        onTap: onShowWicketDialog,
                        bgColor: _wicketRed,
                        textColor: _white,
                        borderColor: AppColors.buttonRedBorder,
                        shadowColor: AppColors.buttonRedShadow,
                        height: 52,
                        glow: true,
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],

                  // Recent balls history — all balls, newest first
                  if (balls.isNotEmpty) ...[
                    Row(children: [
                      const Text(
                        'Recent Balls',
                        style: TextStyle(
                          color: _white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      if (!isWatchOnly)
                        Text(
                          'Tap to edit',
                          style: TextStyle(
                            color: _white.withOpacity(0.3),
                            fontSize: 12,
                          ),
                        ),
                    ]),
                    const SizedBox(height: 8),
                    // Show ALL balls (newest first) — no artificial limit
                    ...balls.reversed.map(
                          (ball) => BallHistoryItem(
                            ball: ball,
                            onEdit: isWatchOnly ? () {} : () => onEditBall(ball),
                            getColor: getHistoryBallColor,
                            isWatchOnly: isWatchOnly,
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── 3D Tactile Run Button ────────────────────────────────────────────────────

class _RunButton3D extends StatefulWidget {
  final String label;
  final String? sublabel;
  final IconData? icon;
  final VoidCallback onTap;
  final Color bgColor;
  final Color textColor;
  final Color borderColor;
  final Color shadowColor;
  final double height;
  final bool glow;

  const _RunButton3D({
    required this.label,
    this.sublabel,
    this.icon,
    required this.onTap,
    required this.bgColor,
    required this.textColor,
    required this.borderColor,
    required this.shadowColor,
    this.height = 56,
    this.glow = false,
  });

  @override
  State<_RunButton3D> createState() => _RunButton3DState();
}

class _RunButton3DState extends State<_RunButton3D> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        height: widget.height,
        transform: Matrix4.translationValues(0, _pressed ? 3 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: widget.bgColor,
          border: Border.all(
            color: widget.borderColor,
            width: 1.5,
          ),
          boxShadow: _pressed
              ? []
              : [
                  // Bottom shadow for 3D depth
                  BoxShadow(
                    color: widget.shadowColor,
                    blurRadius: 0,
                    offset: const Offset(0, 4),
                    spreadRadius: 0,
                  ),
                  // Subtle blur shadow
                  BoxShadow(
                    color: widget.shadowColor.withOpacity(0.5),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                  // Glow effect for special buttons
                  if (widget.glow)
                    BoxShadow(
                      color: widget.bgColor.withOpacity(0.3),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                ],
          // Top highlight for 3D raised look
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(widget.bgColor, _white, 0.15) ?? widget.bgColor,
              widget.bgColor,
              Color.lerp(widget.bgColor, Colors.black, 0.1) ?? widget.bgColor,
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: Center(
          child: widget.sublabel != null
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.sublabel!,
                      style: TextStyle(
                        color: widget.textColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.label,
                      style: TextStyle(
                        color: widget.textColor.withOpacity(0.8),
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                )
              : widget.icon != null
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(widget.icon, color: widget.textColor, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          widget.label,
                          style: TextStyle(
                            color: widget.textColor,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      widget.label,
                      style: TextStyle(
                        color: widget.textColor,
                        fontWeight: FontWeight.w900,
                        fontSize: widget.label.length > 2 ? 14 : 24,
                        letterSpacing: widget.label.length > 2 ? 1 : 0,
                      ),
                    ),
        ),
      ),
    );
  }
}

// ─── Ball History Item (dark theme) ───────────────────────────────────────────

class BallHistoryItem extends StatelessWidget {
  final BallModel ball;
  final VoidCallback onEdit;
  final Color Function(BallModel) getColor;
  final bool isWatchOnly;

  const BallHistoryItem({
    super.key,
    required this.ball,
    required this.onEdit,
    required this.getColor,
    this.isWatchOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isWatchOnly ? null : onEdit,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: _navyLight,
          border: Border.all(
            color: ball.edited
                ? _orange.withOpacity(0.5)
                : _white.withOpacity(0.06),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: getColor(ball),
              ),
              child: Center(
                child: Text(
                  ball.displayLabel,
                  style: const TextStyle(
                    color: _white,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${ball.overNumber - 1}.${ball.ballNumber}',
              style: TextStyle(
                color: _white.withOpacity(0.5),
                fontSize: 13,
              ),
            ),
            if (ball.isWicket)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  ball.wicketType?.toUpperCase() ?? 'OUT',
                  style: const TextStyle(
                    color: _wicketRed,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const Spacer(),
            if (ball.edited)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.edit, color: _orange, size: 13),
              ),
            if (!isWatchOnly)
              Icon(Icons.edit_outlined,
                  color: _white.withOpacity(0.2), size: 16),
          ],
        ),
      ),
    );
  }
}

// ─── Completed Match Banner (dark theme) ──────────────────────────────────────

class _CompletedMatchBanner extends StatelessWidget {
  final int totalRuns;
  final int totalWickets;
  final int matchOvers;

  const _CompletedMatchBanner({
    required this.totalRuns,
    required this.totalWickets,
    required this.matchOvers,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _navy,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _orange.withOpacity(0.15),
                  border: Border.all(
                    color: _orange.withOpacity(0.4),
                    width: 2,
                  ),
                ),
                child: const Center(
                  child: Text('🏆', style: TextStyle(fontSize: 48)),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'MATCH COMPLETED',
                style: TextStyle(
                  color: _orange,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: _navyLight,
                  border:
                      Border.all(color: _white.withOpacity(0.08)),
                ),
                child: Column(
                  children: [
                    Text(
                      '$totalRuns/$totalWickets',
                      style: const TextStyle(
                        color: _white,
                        fontSize: 52,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'in $matchOvers overs',
                      style: const TextStyle(
                          color: _white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: _wicketRed.withOpacity(0.1),
                  border: Border.all(color: _wicketRed.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline, color: _wicketRed.withOpacity(0.8), size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Scoring is locked for completed matches',
                      style: TextStyle(color: _wicketRed.withOpacity(0.8), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
