import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/team_model.dart';
import '../../services/scoring_service.dart';
import '../../config/app_colors.dart';
import 'scoring_screen.dart';

class TossScreen extends StatefulWidget {
  final String matchId;
  final TeamModel? team1;
  final TeamModel? team2;
  // For county matches (no teams)
  final String? player1Name;
  final String? player2Name;

  const TossScreen({
    super.key,
    required this.matchId,
    this.team1,
    this.team2,
    this.player1Name,
    this.player2Name,
  });

  @override
  State<TossScreen> createState() => _TossScreenState();
}

class _TossScreenState extends State<TossScreen>
    with SingleTickerProviderStateMixin {
  final _scoringService = ScoringService();
  // 'team1' or 'team2' side
  String? _tossWinnerSide;
  String? _decision; // 'bat' or 'bowl'
  bool _isLoading = false;

  // Coin flip
  String? _coinFlipResult;
  String? _pendingResult;
  bool _isFlipping = false;
  late AnimationController _flipController;
  Animation<double> _flipAnimation = const AlwaysStoppedAnimation(0);

  bool get _isCounty => widget.team1 == null && widget.player1Name != null;

  String get _team1Name =>
      widget.team1?.name ?? widget.player1Name ?? 'Team 1';
  String get _team2Name =>
      widget.team2?.name ?? widget.player2Name ?? 'Team 2';

  String get _team1Id => widget.team1?.id ?? 'team1';
  String get _team2Id => widget.team2?.id ?? 'team2';

  String get _tossWinnerName =>
      _tossWinnerSide == 'team1' ? _team1Name : _team2Name;
  String get _tossWinnerId =>
      _tossWinnerSide == 'team1' ? _team1Id : _team2Id;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _flipController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _isFlipping = false;
          _coinFlipResult = _pendingResult;
        });
        _flipController.reset();
      }
    });
  }

  void _flipCoin() {
    if (_isFlipping) return;

    // Determine result first so coin lands on the correct face
    final isHeads = Random().nextBool();
    _pendingResult = isHeads ? 'Heads' : 'Tails';

    // Heads -> even half-turns (cos >= 0 -> shows H)
    // Tails -> odd half-turns (cos < 0 -> shows T)
    _flipAnimation = Tween<double>(
      begin: 0,
      end: isHeads ? 10 * pi : 11 * pi,
    ).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeOut),
    );

    setState(() {
      _isFlipping = true;
      _coinFlipResult = null;
    });
    _flipController.forward();
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  Future<void> _startMatch() async {
    if (_tossWinnerSide == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select toss winner'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (_decision == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select bat or bowl'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      // Set toss result
      await _scoringService.setToss(
        matchId: widget.matchId,
        tossWinnerId: _tossWinnerId,
        decision: _decision!,
      );

      // Determine batting & bowling teams
      final String battingTeamId;
      final String bowlingTeamId;

      if (_decision == 'bat') {
        battingTeamId = _tossWinnerId;
        bowlingTeamId =
            _tossWinnerSide == 'team1' ? _team2Id : _team1Id;
      } else {
        bowlingTeamId = _tossWinnerId;
        battingTeamId =
            _tossWinnerSide == 'team1' ? _team2Id : _team1Id;
      }

      // Create first innings
      final innings = await _scoringService.createInnings(
        matchId: widget.matchId,
        battingTeamId: battingTeamId,
        bowlingTeamId: bowlingTeamId,
        inningsNumber: 1,
      );

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ScoringScreen(
              matchId: widget.matchId,
              inningsId: innings['id'],
              battingTeamId: battingTeamId,
              bowlingTeamId: bowlingTeamId,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0.5,
        title: const Text(
          'Toss',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),

            // Match teams header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: AppColors.cardBg,
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildTeamBadge(_team1Name),
                  Text(
                    'VS',
                    style: TextStyle(
                      color: AppColors.textHint,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  _buildTeamBadge(_team2Name),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Coin flip
            Center(
              child: Column(
                children: [
                  _buildLabel('FLIP A COIN'),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: _isFlipping ? null : _flipCoin,
                    child: AnimatedBuilder(
                      animation: _flipAnimation,
                      builder: (context, child) {
                        // After flip done -> show result face statically
                        // During flip -> alternate based on animation angle
                        final bool showFront;
                        if (!_isFlipping && _coinFlipResult != null) {
                          showFront = _coinFlipResult == 'Heads';
                        } else {
                          showFront = cos(_flipAnimation.value) >= 0;
                        }

                        final coinDecoration = BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.coinGold,
                              AppColors.coinAmber,
                              AppColors.coinGold,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.coinAmber
                                  .withValues(alpha: 0.4),
                              blurRadius: 16,
                              spreadRadius: 2,
                            ),
                          ],
                          border: Border.all(
                            color: AppColors.coinDeepOrange,
                            width: 3,
                          ),
                        );

                        const coinTextStyle = TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: AppColors.coinBrown,
                        );

                        // Static coin (before first flip or after result)
                        if (!_isFlipping) {
                          return Container(
                            width: 80,
                            height: 80,
                            decoration: coinDecoration,
                            child: Center(
                              child: Text(
                                showFront ? 'H' : 'T',
                                style: coinTextStyle,
                              ),
                            ),
                          );
                        }

                        // Animated coin during flip
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.001)
                            ..rotateY(_flipAnimation.value),
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: coinDecoration,
                            child: Center(
                              child: showFront
                                  ? const Text('H', style: coinTextStyle)
                                  : Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.rotationY(pi),
                                      child: const Text(
                                          'T', style: coinTextStyle),
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_coinFlipResult != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: AppColors.coinFlipBg,
                        border:
                            Border.all(color: AppColors.coinGold),
                      ),
                      child: Text(
                        "It's $_coinFlipResult!",
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.coinBrown,
                        ),
                      ),
                    )
                  else if (!_isFlipping)
                    const Text(
                      'Tap the coin to flip',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textHint,
                        letterSpacing: 0.5,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Toss winner
            _buildLabel('WHO WON THE TOSS?'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildSelectableCard(
                    label: _team1Name,
                    isSelected: _tossWinnerSide == 'team1',
                    onTap: () =>
                        setState(() => _tossWinnerSide = 'team1'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSelectableCard(
                    label: _team2Name,
                    isSelected: _tossWinnerSide == 'team2',
                    onTap: () =>
                        setState(() => _tossWinnerSide = 'team2'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // Decision
            if (_tossWinnerSide != null) ...[
              _buildLabel('${_tossWinnerName.toUpperCase()} CHOSE TO'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildDecisionCard(
                      label: '\u{1F3CF} Bat',
                      sublabel: 'Bat first',
                      isSelected: _decision == 'bat',
                      onTap: () => setState(() => _decision = 'bat'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildDecisionCard(
                      label: '\u{1F3B3} Bowl',
                      sublabel: 'Bowl first',
                      isSelected: _decision == 'bowl',
                      onTap: () => setState(() => _decision = 'bowl'),
                    ),
                  ),
                ],
              ),
            ],

            // Summary
            if (_tossWinnerSide != null && _decision != null) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.primary.withValues(alpha: 0.1),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: AppColors.primary, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$_tossWinnerName won the toss and elected to ${_decision == 'bat' ? 'bat' : 'bowl'} first.',
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _startMatch,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Start Match \u{1F3CF}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamBadge(String name) {
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
            ),
          ),
          child: Center(
            child: Text(
              name[0],
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildSelectableCard({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.1)
              : AppColors.borderLight,
        ),
        child: Column(
          children: [
            if (isSelected)
              const Icon(Icons.check_circle,
                  color: AppColors.primary, size: 24)
            else
              const Icon(Icons.radio_button_unchecked,
                  color: AppColors.textHint, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDecisionCard({
    required String label,
    required String sublabel,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.1)
              : AppColors.borderLight,
        ),
        child: Column(
          children: [
            Text(label, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 8),
            Text(
              sublabel,
              style: TextStyle(
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
