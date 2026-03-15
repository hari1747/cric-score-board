import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../main.dart';
import '../../services/county_service.dart';

/// 1v1 County Match scoring screen.
/// Innings 1 → challenger bats, opponent bowls.
/// Innings 2 → opponent bats, challenger bowls.
class CountyMatchScreen extends StatefulWidget {
  final String matchId;
  final String myCountyId;
  final String myName;
  final String opponentCountyId;
  final String opponentName;
  final int maxBalls;
  final int maxLives; // 0 = unlimited
  final bool isChallenger; // true = I bat first in innings 1

  const CountyMatchScreen({
    super.key,
    required this.matchId,
    required this.myCountyId,
    required this.myName,
    required this.opponentCountyId,
    required this.opponentName,
    required this.maxBalls,
    required this.maxLives,
    required this.isChallenger,
  });

  @override
  State<CountyMatchScreen> createState() => _CountyMatchScreenState();
}

class _CountyMatchScreenState extends State<CountyMatchScreen> {
  final _service = CountyService();

  int _innings = 1;
  List<Map<String, dynamic>> _balls = [];

  int _innings1Runs = 0;
  int _innings1Wickets = 0;
  int _innings2Runs = 0;
  int _innings2Wickets = 0;

  bool _isLoading = false;
  bool _isCompleted = false;
  String? _resultMessage;

  // legal balls (non-wide, non-noball) bowled so far in current innings
  int get _legalBalls =>
      _balls.where((b) => b['is_wide'] != true && b['is_no_ball'] != true).length;

  // total runs in current innings
  int get _currentRuns {
    int r = 0;
    for (final b in _balls) r += (b['runs'] as int? ?? 0);
    return r;
  }

  // wickets in current innings
  int get _currentWickets =>
      _balls.where((b) => b['is_wicket'] == true).length;

  // lives remaining (0 = unlimited means always show ∞)
  String get _livesDisplay {
    if (widget.maxLives == 0) return '∞';
    final remaining = widget.maxLives - _currentWickets;
    return '${remaining.clamp(0, widget.maxLives)}';
  }

  // Who is batting in the current innings?
  String get _batsmanName =>
      _innings == 1
          ? (widget.isChallenger ? widget.myName : widget.opponentName)
          : (widget.isChallenger ? widget.opponentName : widget.myName);

  String get _bowlerName =>
      _innings == 1
          ? (widget.isChallenger ? widget.opponentName : widget.myName)
          : (widget.isChallenger ? widget.myName : widget.opponentName);

  @override
  void initState() {
    super.initState();
    _loadBalls();
  }

  Future<void> _loadBalls() async {
    setState(() => _isLoading = true);
    try {
      final match = await _service.getMatch(widget.matchId);
      _innings1Runs = match['innings1_runs'] ?? 0;
      _innings1Wickets = match['innings1_wickets'] ?? 0;
      _innings2Runs = match['innings2_runs'] ?? 0;
      _innings2Wickets = match['innings2_wickets'] ?? 0;
      _isCompleted = match['status'] == 'completed';
      _innings = match['current_innings'] ?? 1;
      _balls = await _service.getBalls(widget.matchId, _innings);
    } catch (e) {
      debugPrint('County load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addBall({
    required int runs,
    bool isWicket = false,
    bool isWide = false,
    bool isNoBall = false,
  }) async {
    if (_isCompleted) return;

    final ballNumber = _legalBalls + 1;

    setState(() => _isLoading = true);
    try {
      await _service.addBall(
        matchId: widget.matchId,
        innings: _innings,
        ballNumber: ballNumber,
        runs: runs,
        isWicket: isWicket,
        isWide: isWide,
        isNoBall: isNoBall,
      );
      _balls = await _service.getBalls(widget.matchId, _innings);

      // Refresh totals
      final match = await _service.getMatch(widget.matchId);
      _innings1Runs = match['innings1_runs'] ?? 0;
      _innings1Wickets = match['innings1_wickets'] ?? 0;
      _innings2Runs = match['innings2_runs'] ?? 0;
      _innings2Wickets = match['innings2_wickets'] ?? 0;

      final legalNow = _legalBalls;

      // Check if lives exhausted (maxLives > 0 means limited lives)
      final livesExhausted = widget.maxLives > 0 && _currentWickets >= widget.maxLives;

      final inningsOver = legalNow >= widget.maxBalls || livesExhausted;

      // In innings 2, also check if target achieved
      if (_innings == 2 && _innings2Runs > _innings1Runs) {
        await _finishMatch();
        return;
      }

      if (inningsOver) {
        if (_innings == 1) {
          await _startInnings2();
        } else {
          await _finishMatch();
        }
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

  Future<void> _undo() async {
    setState(() => _isLoading = true);
    try {
      await _service.undoLastBall(widget.matchId, _innings);
      _balls = await _service.getBalls(widget.matchId, _innings);
      final match = await _service.getMatch(widget.matchId);
      _innings1Runs = match['innings1_runs'] ?? 0;
      _innings1Wickets = match['innings1_wickets'] ?? 0;
      _innings2Runs = match['innings2_runs'] ?? 0;
      _innings2Wickets = match['innings2_wickets'] ?? 0;
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _startInnings2() async {
    await _supabaseUpdateInnings2(widget.matchId);
    setState(() {
      _innings = 2;
      _balls = [];
    });

    if (!mounted) return;
    final target = _innings1Runs + 1;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.scoringBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('🏏 Innings 2 Starts!',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$_batsmanName needs $target runs to win in ${widget.maxBalls} balls.',
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Text(
              'First innings: ${widget.isChallenger ? widget.myName : widget.opponentName} scored $_innings1Runs runs.',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
            if (widget.maxLives > 0) ...[
              const SizedBox(height: 4),
              Text(
                'Lives: ${widget.maxLives}',
                style: const TextStyle(color: Colors.orange, fontSize: 12),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.adminColor),
            child: const Text('Start Innings 2',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    _balls = await _service.getBalls(widget.matchId, 2);
    if (mounted) setState(() {});
  }

  Future<void> _supabaseUpdateInnings2(String matchId) async {
    try {
      await supabase
          .from('county_matches')
          .update({'current_innings': 2})
          .eq('id', matchId);
    } catch (e) {
      debugPrint('supabaseUpdateInnings2 error: $e');
    }
  }

  Future<void> _finishMatch() async {
    final i1Runs = _innings1Runs;
    final i2Runs = _innings2Runs;

    String? winnerId;
    String resultMsg;

    if (i2Runs > i1Runs) {
      // Innings 2 batsman wins
      winnerId = widget.isChallenger ? widget.opponentCountyId : widget.myCountyId;
      final winnerName = widget.isChallenger ? widget.opponentName : widget.myName;
      resultMsg = '🎉 $winnerName wins by ${i2Runs - i1Runs} runs!';
    } else if (i1Runs > i2Runs) {
      // Innings 1 batsman wins
      winnerId = widget.isChallenger ? widget.myCountyId : widget.opponentCountyId;
      final winnerName = widget.isChallenger ? widget.myName : widget.opponentName;
      resultMsg = '🎉 $winnerName wins by ${i1Runs - i2Runs} runs!';
    } else {
      resultMsg = '🤝 It\'s a Draw! Both get +5 pts.';
    }

    await _service.completeMatch(
      matchId: widget.matchId,
      winnerId: winnerId,
      challengerId: widget.myCountyId,
      opponentId: widget.opponentCountyId,
      isDraw: winnerId == null,
    );

    setState(() {
      _isCompleted = true;
      _resultMessage = resultMsg;
    });

    if (mounted) {
      _showResultDialog(resultMsg);
    }
  }

  void _showResultDialog(String msg) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.scoringBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Match Over!',
            style: TextStyle(
                color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(msg,
                style: const TextStyle(color: Colors.white70, fontSize: 16)),
            const SizedBox(height: 16),
            _resultScoreRow(
              widget.isChallenger ? widget.myName : widget.opponentName,
              _innings1Runs,
            ),
            const SizedBox(height: 8),
            _resultScoreRow(
              widget.isChallenger ? widget.opponentName : widget.myName,
              _innings2Runs,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.amber.withOpacity(0.1),
                border: Border.all(color: Colors.amber.withOpacity(0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('🏆', style: TextStyle(fontSize: 18)),
                  SizedBox(width: 8),
                  Text(
                    '+10 pts to winner',
                    style: TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // dialog
              Navigator.pop(context); // match screen
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.adminColor),
            child: const Text('Back to County Hub',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _resultScoreRow(String name, int runs) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(name,
            style:
                const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        Text('$runs runs',
            style: const TextStyle(
                color: AppColors.adminColor, fontWeight: FontWeight.w700)),
      ],
    );
  }

  // ── Wide / NB pickers ────────────────────────────────────────────────
  void _showWidePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.scoringBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Wide — How many runs?',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Row(
              children: [1, 2, 3, 4, 5].map((r) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _extraBtn('Wd+${r - 1}', '$r run${r > 1 ? 's' : ''}',
                        () {
                      Navigator.pop(context);
                      _addBall(runs: r, isWide: true);
                    }),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showNoBallPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.scoringBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('No Ball — How many runs?',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Row(
              children: [1, 2, 3, 4, 5, 6].map((r) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _extraBtn('Nb+${r - 1}', '$r run${r > 1 ? 's' : ''}',
                        () {
                      Navigator.pop(context);
                      _addBall(runs: r, isNoBall: true);
                    }),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _extraBtn(String label, String sub, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: Colors.orange.withOpacity(0.15),
          border: Border.all(color: Colors.orange.withOpacity(0.4)),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label,
              style: const TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.w900,
                  fontSize: 12)),
          Text(sub,
              style: const TextStyle(color: Colors.white38, fontSize: 9)),
        ]),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final target = _innings == 2 ? _innings1Runs + 1 : null;
    final overs = widget.maxBalls ~/ 6;

    return Scaffold(
      backgroundColor: AppColors.darkScaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scoringBg,
        elevation: 0,
        title: Text(
          '${widget.myName} vs ${widget.opponentName}',
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_balls.isNotEmpty && !_isCompleted)
            IconButton(
              icon: const Icon(Icons.undo, color: AppColors.adminColor),
              onPressed: _undo,
              tooltip: 'Undo',
            ),
        ],
      ),
      body: _isLoading && _balls.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.adminColor))
          : Column(
              children: [
                // ── Header scoreboard ──
                Container(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.scoringBg,
                  child: Column(
                    children: [
                      // Innings label
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: _innings == 1
                              ? AppColors.adminColor.withOpacity(0.15)
                              : Colors.orange.withOpacity(0.15),
                        ),
                        child: Text(
                          'Innings $_innings',
                          style: TextStyle(
                            color: _innings == 1
                                ? AppColors.adminColor
                                : Colors.orange,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Score
                      Text(
                        '${_innings == 1 ? _innings1Runs : _innings2Runs}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 60,
                            fontWeight: FontWeight.w900),
                      ),
                      // Overs & balls info
                      Text(
                        'Over: ${_legalBalls ~/ 6}.${_legalBalls % 6} / $overs',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.5),
                            fontSize: 14),
                      ),
                      // Lives display
                      if (widget.maxLives > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.favorite,
                                  color: Colors.red, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                'Lives: $_livesDisplay / ${widget.maxLives}',
                                style: const TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      if (widget.maxLives == 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Wickets: $_currentWickets  |  Lives: ∞',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.5),
                                fontSize: 13),
                          ),
                        ),
                      // Target in innings 2
                      if (target != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Target: $target  |  Need: ${(target - _innings2Runs).clamp(0, 9999)} more',
                            style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.w700,
                                fontSize: 13),
                          ),
                        ),
                      const SizedBox(height: 12),
                      // Batsman vs Bowler
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _playerChip('🏏 Batting', _batsmanName,
                              AppColors.adminColor),
                          _playerChip(
                              '🎳 Bowling', _bowlerName, Colors.white54),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Ball by ball current over
                      _buildBallDots(),
                    ],
                  ),
                ),

                // ── Scoring buttons or completed ──
                Expanded(
                  child: _isCompleted
                      ? _buildCompletedView()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              const SizedBox(height: 8),
                              // Run buttons
                              Row(
                                children: [0, 1, 2, 3, 4, 6].map((r) {
                                  Color? c;
                                  if (r == 4) c = AppColors.adminColor;
                                  if (r == 6) c = AppColors.tournament;
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: _runBtn('$r',
                                          () => _addBall(runs: r), c),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                              // Extras + wicket
                              Row(
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: _runBtn(
                                          'Wd', _showWidePicker, Colors.orange),
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: _runBtn('Nb', _showNoBallPicker,
                                          Colors.orange),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: _runBtn(
                                        '🏏 WICKET',
                                        () => _addBall(
                                            runs: 0, isWicket: true),
                                        Colors.red,
                                        height: 56,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              // Recent balls
                              if (_balls.isNotEmpty) _buildRecentBalls(),
                            ],
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildCompletedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            if (_resultMessage != null)
              Text(
                _resultMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800),
              ),
            const SizedBox(height: 20),
            _resultScoreRow(
                widget.isChallenger ? widget.myName : widget.opponentName,
                _innings1Runs),
            const SizedBox(height: 8),
            _resultScoreRow(
                widget.isChallenger ? widget.opponentName : widget.myName,
                _innings2Runs),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.adminColor),
              child: const Text('Back to County Hub',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBallDots() {
    // Show current over balls (last 6 legal balls)
    final dotsToShow = widget.maxBalls.clamp(0, 30);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        ..._balls.take(dotsToShow).map((b) {
          Color c = Colors.white24;
          String label = '${b['runs']}';
          if (b['is_wicket'] == true) {
            c = Colors.red;
            label = 'W';
          } else if (b['is_wide'] == true) {
            c = Colors.orange;
            label = 'Wd';
          } else if (b['is_no_ball'] == true) {
            c = Colors.orange;
            label = 'Nb';
          } else if (b['runs'] == 4) {
            c = AppColors.adminColor;
          } else if (b['runs'] == 6) {
            c = AppColors.tournament;
          }
          return Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c),
            child: Center(
              child: Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 9)),
            ),
          );
        }),
        // Remaining empty dots
        ...List.generate(
          (widget.maxBalls - _legalBalls).clamp(0, widget.maxBalls),
          (_) => Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentBalls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Recent Balls',
            style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ..._balls.reversed.take(6).map((b) {
          Color c = Colors.white24;
          String label = '${b['runs']} runs';
          if (b['is_wicket'] == true) {
            c = Colors.red;
            label = 'WICKET';
          } else if (b['is_wide'] == true) {
            c = Colors.orange;
            label = 'Wide (${b['runs']} run)';
          } else if (b['is_no_ball'] == true) {
            c = Colors.orange;
            label = 'No Ball (${b['runs']} run)';
          }
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: AppColors.scoringBg,
              border: Border.all(color: Colors.white.withOpacity(0.06)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: c),
                  child: Center(
                    child: Text(
                      b['is_wicket'] == true
                          ? 'W'
                          : b['is_wide'] == true
                              ? 'Wd'
                              : b['is_no_ball'] == true
                                  ? 'Nb'
                                  : '${b['runs']}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('Ball ${b['ball_number']}',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 13)),
                const Spacer(),
                Text(label,
                    style: TextStyle(color: c, fontWeight: FontWeight.w600)),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _playerChip(String role, String name, Color color) {
    return Column(
      children: [
        Text(role,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
        Text(name,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w700, fontSize: 13)),
      ],
    );
  }

  Widget _runBtn(String label, VoidCallback onTap, Color? color,
      {double height = 52}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color?.withOpacity(0.15) ?? Colors.white.withOpacity(0.08),
          border: Border.all(
              color:
                  color?.withOpacity(0.4) ?? Colors.white.withOpacity(0.1)),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
                color: color ?? Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: label.length > 2 ? 13 : 20),
          ),
        ),
      ),
    );
  }
}
