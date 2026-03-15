import 'dart:async';
import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/scoring_service.dart';
import '../../services/team_service.dart';
import '../../services/county_service.dart';
import '../../services/error_log_service.dart';
import '../../models/ball_model.dart';
import '../../config/supabase_config.dart';
import '../../main.dart';

// Extracted dialogs
import 'dialogs/edit_ball_sheet.dart';
import 'dialogs/scoring_dialogs.dart';
import 'dialogs/innings_dialogs.dart';

// Extracted tab widgets
import 'widgets/live_header.dart';
import 'widgets/scoring_tab.dart';
import 'widgets/scorecard_tab.dart';
import 'widgets/overs_tab.dart';
import 'widgets/squads_tab.dart';
import 'widgets/wagon_wheel.dart';
import 'widgets/boundary_celebration.dart';

class ScoringScreen extends StatefulWidget {
  final String matchId;
  final String inningsId;
  final String battingTeamId;
  final String bowlingTeamId;
  final bool isWatchOnly;

  const ScoringScreen({
    super.key,
    required this.matchId,
    required this.inningsId,
    required this.battingTeamId,
    required this.bowlingTeamId,
    this.isWatchOnly = false,
  });

  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen>
    with SingleTickerProviderStateMixin {
  final _scoringService = ScoringService();
  final _teamService = TeamService();
  final _countyService = CountyService();
  Map<String, dynamic>? _match;
  Map<String, dynamic>? _innings;
  List<BallModel> _balls = [];
  bool _isLoading = true;
  int _currentOver = 1;
  int _currentBall = 1;
  late TabController _tabController;

  // Player selection
  String? _striker;
  String? _nonStriker;
  String? _currentBowler;
  String? _strikerName;
  String? _nonStrikerName;
  String? _bowlerName;
  List<Map<String, dynamic>> _battingPlayers = [];
  List<Map<String, dynamic>> _bowlingPlayers = [];
  final List<String> _dismissedBatsmen = [];

  // 2nd innings target tracking
  int? _firstInningsScore;
  Map<String, dynamic>? _firstInningsData; // full 1st innings row

  // Wagon wheel toggle
  bool _wagonWheelEnabled = false;

  // Boundary celebration overlay
  int? _celebrationRuns; // null = no celebration, 4 or 6 = show celebration

  // Realtime subscriptions (watch mode only)
  RealtimeChannel? _ballsChannel;
  RealtimeChannel? _inningsChannel;
  Timer? _realtimeDebounce;
  Timer? _pollingTimer; // Fallback polling when realtime fails

  // County mode helpers
  bool get _isCountyMode => _match?['match_type'] == 'county';
  int get _maxLives => (_match?['max_lives'] as int?) ?? 999;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _pollingTimer?.cancel();
    _removeChannels();
    _tabController.dispose();
    super.dispose();
  }

  void _removeChannels() {
    if (_ballsChannel != null) {
      supabase.removeChannel(_ballsChannel!);
      _ballsChannel = null;
    }
    if (_inningsChannel != null) {
      supabase.removeChannel(_inningsChannel!);
      _inningsChannel = null;
    }
  }

  /// Subscribe to realtime changes (watch mode only)
  void _subscribeToRealtime() {
    if (!widget.isWatchOnly) return;

    // Remove old channels first to avoid stale/duplicate subscriptions
    _removeChannels();

    _ballsChannel = supabase
        .channel('scoring-balls-${widget.matchId}-${DateTime.now().millisecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'balls',
          callback: (payload) {
            debugPrint('Realtime: balls changed, reloading...');
            _debouncedReload();
          },
        )
        .subscribe((status, [error]) {
          debugPrint('Realtime balls status: $status, error: $error');
          if (status == RealtimeSubscribeStatus.channelError ||
              status == RealtimeSubscribeStatus.timedOut) {
            debugPrint('Realtime balls subscription failed, starting polling fallback');
            _startPollingFallback();
          } else if (status == RealtimeSubscribeStatus.subscribed) {
            debugPrint('Realtime balls subscribed OK, stopping polling');
            _pollingTimer?.cancel();
          }
        });

    _inningsChannel = supabase
        .channel('scoring-innings-${widget.matchId}-${DateTime.now().millisecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'innings',
          callback: (payload) {
            debugPrint('Realtime: innings updated, reloading...');
            _debouncedReload();
          },
        )
        .subscribe();

    debugPrint('Realtime: subscribed to balls & innings (watch mode)');

    // Start polling as a fallback — realtime can silently disconnect on mobile
    _startPollingFallback();
  }

  /// Polling fallback: refresh every 10 seconds in case realtime drops
  void _startPollingFallback() {
    _pollingTimer?.cancel();
    if (!widget.isWatchOnly) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _refreshWatchData();
    });
  }

  void _debouncedReload() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _refreshWatchData();
    });
  }

  /// Lightweight refresh — reloads innings + balls without re-prompting player selection
  Future<void> _refreshWatchData() async {
    try {
      // Check if a new innings has been created (e.g. scorer started 2nd innings)
      await _checkForInningsChange();
      await _loadInnings();
      await _loadFirstInningsScore();
      // Auto-detect current players from ball data for watch mode
      if (widget.isWatchOnly) _autoDetectPlayers();
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Watch refresh error: $e');
    }
  }

  /// Detects if the scorer has moved to a new innings and navigates to it
  Future<void> _checkForInningsChange() async {
    if (!widget.isWatchOnly) return;
    try {
      final inningsList = await supabase
          .from('innings')
          .select()
          .eq('match_id', widget.matchId)
          .order('innings_number', ascending: true);

      if (inningsList.isEmpty) return;
      final latestInnings = inningsList.last;
      final latestId = latestInnings['id'] as String;

      // If the latest innings is different from what we're showing, navigate
      if (latestId != widget.inningsId && mounted) {
        debugPrint('Realtime: new innings detected ($latestId), navigating...');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ScoringScreen(
              matchId: widget.matchId,
              inningsId: latestId,
              battingTeamId: latestInnings['batting_team_id'] as String,
              bowlingTeamId: latestInnings['bowling_team_id'] as String,
              isWatchOnly: true,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Check innings change error: $e');
    }
  }

  /// Auto-detect current striker, non-striker and bowler from ball data (watch mode)
  void _autoDetectPlayers() {
    if (_balls.isEmpty) return;

    // Find the last ball to identify current bowler and batsmen
    final lastBall = _balls.last;
    final nameMap = _playerNameLookup;

    // Current bowler from last ball
    if (lastBall.bowlerId != null) {
      _currentBowler = lastBall.bowlerId;
      _bowlerName = lastBall.bowlerName ?? nameMap[lastBall.bowlerId] ?? 'Bowler';
    }

    // Find active batsmen (not dismissed) from recent balls
    final dismissedIds = <String>{};
    for (final b in _balls) {
      if (b.isWicket && b.batsmanId != null) {
        dismissedIds.add(b.batsmanId!);
      }
    }

    // Get the two most recent active batsmen from balls
    String? lastBatsman;
    String? secondBatsman;
    for (int i = _balls.length - 1; i >= 0; i--) {
      final b = _balls[i];
      if (b.batsmanId == null || dismissedIds.contains(b.batsmanId)) continue;
      if (lastBatsman == null) {
        lastBatsman = b.batsmanId;
      } else if (b.batsmanId != lastBatsman && secondBatsman == null) {
        secondBatsman = b.batsmanId;
        break;
      }
    }

    if (lastBatsman != null && secondBatsman != null) {
      // Determine if strike rotated after the last ball
      final lastBall = _balls.last;
      final legalBalls =
          _balls.where((b) => !b.isWide && !b.isNoBall).length;
      final isEndOfOver = legalBalls > 0 && legalBalls % 6 == 0;

      // Odd runs → batsmen swap ends; End of over → batsmen swap ends
      // Both together → cancel out (double swap = no swap)
      final oddRuns = lastBall.runs % 2 == 1 && !lastBall.isWide;
      final shouldSwap = oddRuns ^ isEndOfOver; // XOR: swap if only one is true

      if (shouldSwap) {
        _striker = secondBatsman;
        _strikerName = nameMap[secondBatsman] ?? secondBatsman;
        _nonStriker = lastBatsman;
        _nonStrikerName = nameMap[lastBatsman] ?? lastBatsman;
      } else {
        _striker = lastBatsman;
        _strikerName = nameMap[lastBatsman] ?? lastBatsman;
        _nonStriker = secondBatsman;
        _nonStrikerName = nameMap[secondBatsman] ?? secondBatsman;
      }
    } else if (lastBatsman != null) {
      _striker = lastBatsman;
      _strikerName = nameMap[lastBatsman] ?? lastBatsman;
    }
  }

  // ─── Data loading ─────────────────────────────────────────────────

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      _match = await _scoringService.getMatch(widget.matchId);
      await _loadInnings();
      await _loadPlayers();
      await _loadFirstInningsScore();
    } catch (e, stack) {
      debugPrint(e.toString());
      ErrorLogService.logError(
        errorType: 'scoring_load_data',
        message: e.toString(),
        stackTrace: stack.toString(),
        screen: 'ScoringScreen',
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        // Only prompt for player selection if scoring (not watch-only)
        if (!widget.isWatchOnly &&
            _battingPlayers.isNotEmpty &&
            _bowlingPlayers.isNotEmpty) {
          final restored = await _restorePlayerState();
          if (!restored) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _selectPlayers();
            });
          }
        }
        // Start realtime subscriptions for watch mode after first load
        if (widget.isWatchOnly) {
          _autoDetectPlayers();
          if (_ballsChannel == null) _subscribeToRealtime();
        }
      }
    }
  }

  Future<void> _loadInnings() async {
    final balls = await _scoringService.getInningsBalls(widget.inningsId);
    final innings = await _scoringService.getInnings(widget.inningsId);

    final legalBalls = balls.where((b) => !b.isWide && !b.isNoBall).length;
    final overNum = (legalBalls ~/ 6) + 1;
    final ballNum = (legalBalls % 6) + 1;

    setState(() {
      _balls = balls;
      _innings = innings;
      _currentOver = overNum;
      _currentBall = ballNum;
    });
  }

  Future<void> _loadFirstInningsScore() async {
    try {
      final inningsNumber = _innings?['innings_number'] ?? 1;
      if (inningsNumber != 2) return;
      final result = await supabase
          .from('innings')
          .select('total_runs, total_wickets, total_overs, batting_team_id')
          .eq('match_id', widget.matchId)
          .eq('innings_number', 1)
          .maybeSingle();
      if (result != null) {
        setState(() {
          _firstInningsScore = (result['total_runs'] as num?)?.toInt() ?? 0;
          _firstInningsData = result;
        });
      }
    } catch (e) {
      debugPrint('Error loading 1st innings score: $e');
    }
  }

  Future<void> _loadPlayers() async {
    try {
      // Check if the admin set a custom squad for this match
      final battingSquadFuture = _teamService.getMatchSquadUserIds(
        matchId: widget.matchId,
        teamId: widget.battingTeamId,
      );
      final bowlingSquadFuture = _teamService.getMatchSquadUserIds(
        matchId: widget.matchId,
        teamId: widget.bowlingTeamId,
      );

      final battingRes = await supabase
          .from('team_players')
          .select('id, user_id, role, jersey_number')
          .eq('team_id', widget.battingTeamId);

      final bowlingRes = await supabase
          .from('team_players')
          .select('id, user_id, role, jersey_number')
          .eq('team_id', widget.bowlingTeamId);

      // Await squad selections (may be empty if none saved)
      final battingSquadIds = await battingSquadFuture;
      final bowlingSquadIds = await bowlingSquadFuture;

      var battingList = (battingRes as List).cast<Map<String, dynamic>>();
      var bowlingList = (bowlingRes as List).cast<Map<String, dynamic>>();

      // Filter to selected squad members if a squad was saved
      if (battingSquadIds.isNotEmpty) {
        battingList = battingList
            .where((p) => battingSquadIds.contains(p['user_id'] as String))
            .toList();
      }
      if (bowlingSquadIds.isNotEmpty) {
        bowlingList = bowlingList
            .where((p) => bowlingSquadIds.contains(p['user_id'] as String))
            .toList();
      }

      final allUserIds = {
        ...battingList.map((p) => p['user_id'] as String),
        ...bowlingList.map((p) => p['user_id'] as String),
      }.toList();

      final profileMap = <String, Map<String, dynamic>>{};
      if (allUserIds.isNotEmpty) {
        final profilesRes = await supabase
            .from('profiles')
            .select('id, full_name')
            .inFilter('id', allUserIds);
        for (final p
            in (profilesRes as List).cast<Map<String, dynamic>>()) {
          profileMap[p['id'] as String] = p;
        }
      }

      List<Map<String, dynamic>> enrich(
              List<Map<String, dynamic>> players) =>
          players
              .map((p) =>
                  {...p, 'profiles': profileMap[p['user_id'] as String]})
              .where((p) => p['profiles'] != null)
              .toList();

      setState(() {
        _battingPlayers = enrich(battingList);
        _bowlingPlayers = enrich(bowlingList);
      });

      if (_battingPlayers.isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'No players found in batting team! Please add players to the team first.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e, stack) {
      debugPrint('Error loading players: $e');
      ErrorLogService.logError(
        errorType: 'scoring_load_players',
        message: e.toString(),
        stackTrace: stack.toString(),
        screen: 'ScoringScreen',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  // ─── Player state persistence ─────────────────────────────────────

  Future<void> _savePlayerState() async {
    final prefs = await SharedPreferences.getInstance();
    final key = widget.inningsId;
    if (_striker != null) await prefs.setString('${key}_striker_id', _striker!);
    if (_strikerName != null) await prefs.setString('${key}_striker_name', _strikerName!);
    if (_nonStriker != null) await prefs.setString('${key}_non_striker_id', _nonStriker!);
    if (_nonStrikerName != null) await prefs.setString('${key}_non_striker_name', _nonStrikerName!);
    if (_currentBowler != null) await prefs.setString('${key}_bowler_id', _currentBowler!);
    if (_bowlerName != null) await prefs.setString('${key}_bowler_name', _bowlerName!);
  }

  Future<bool> _restorePlayerState() async {
    final prefs = await SharedPreferences.getInstance();
    final key = widget.inningsId;
    final strikerId = prefs.getString('${key}_striker_id');
    final bowlerId = prefs.getString('${key}_bowler_id');
    if (strikerId == null || bowlerId == null) return false;

    setState(() {
      _striker = strikerId;
      _strikerName = prefs.getString('${key}_striker_name');
      _nonStriker = prefs.getString('${key}_non_striker_id');
      _nonStrikerName = prefs.getString('${key}_non_striker_name');
      _currentBowler = bowlerId;
      _bowlerName = prefs.getString('${key}_bowler_name');
    });
    return true;
  }

  // ─── Player selection ────────────────────────────────────────────

  Future<void> _selectPlayers() async {
    if (_battingPlayers.isEmpty || _bowlingPlayers.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please add players to both teams before scoring!'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    // ── County mode: auto-select single players ──
    if (_isCountyMode) {
      if (_battingPlayers.length == 1) {
        final p = _battingPlayers.first['profiles'];
        if (p != null) {
          setState(() {
            _striker = p['id'] as String;
            _strikerName = (p['full_name'] as String?) ?? 'Batsman';
            // Non-striker = same player (single player team)
            _nonStriker = _striker;
            _nonStrikerName = _strikerName;
          });
        }
      }
      if (_bowlingPlayers.length == 1) {
        final p = _bowlingPlayers.first['profiles'];
        if (p != null) {
          setState(() {
            _currentBowler = p['id'] as String;
            _bowlerName = (p['full_name'] as String?) ?? 'Bowler';
          });
        }
      }
      // If we auto-selected all, skip pickers entirely
      if (_striker != null && _currentBowler != null) {
        await _savePlayerState();
        return;
      }
    }

    // ── Normal mode: show pickers ──
    await _showPlayerPicker(
      title: 'Select Striker (Batsman)',
      players: _battingPlayers,
      onSelected: (id, name) => setState(() {
        _striker = id;
        _strikerName = name;
      }),
    );

    if (_striker == null) return;

    final nonStrikerList = _battingPlayers
        .where((p) =>
            p['profiles']['id'] != _striker &&
            !_dismissedBatsmen.contains(p['profiles']['id']))
        .toList();

    if (nonStrikerList.isNotEmpty) {
      await _showPlayerPicker(
        title: 'Select Non-Striker',
        players: nonStrikerList,
        onSelected: (id, name) => setState(() {
          _nonStriker = id;
          _nonStrikerName = name;
        }),
      );
    }

    await _showPlayerPicker(
      title: 'Select Bowler',
      players: _bowlingPlayers,
      onSelected: (id, name) => setState(() {
        _currentBowler = id;
        _bowlerName = name;
      }),
    );

    await _savePlayerState();
  }

  /// Instantly swaps striker ↔ non-striker (rotate strike without a picker).
  /// Used by the inline header button.
  void _swapStrike() {
    if (_striker == null && _nonStriker == null) return;
    final tempId = _striker;
    final tempName = _strikerName;
    setState(() {
      _striker = _nonStriker;
      _strikerName = _nonStrikerName;
      _nonStriker = tempId;
      _nonStrikerName = tempName;
    });
    _savePlayerState();
  }

  /// Opens a full picker to choose a different player as striker.
  /// Used by the ⋮ overflow menu.
  Future<void> _changeStriker() async {
    final available = _battingPlayers.where((p) {
      final pid = p['profiles']?['id'] as String?;
      return pid != null && !_dismissedBatsmen.contains(pid);
    }).toList();

    await _showPlayerPicker(
      title: 'Select New Striker',
      players: available,
      canDismiss: true,
      onSelected: (id, name) {
        setState(() {
          if (id == _nonStriker) {
            // Tapped the non-striker → just swap
            _swapStrike();
          } else {
            _striker = id;
            _strikerName = name;
          }
        });
        _savePlayerState();
      },
    );
  }

  Future<void> _changeBowler() async {
    await _showPlayerPicker(
      title: 'Select New Bowler',
      players: _bowlingPlayers,
      canDismiss: true,
      onSelected: (id, name) {
        setState(() {
          _currentBowler = id;
          _bowlerName = name;
        });
        _savePlayerState();
      },
    );
  }

  Future<void> _changeScorer() async {
    final allPlayers = [..._battingPlayers, ..._bowlingPlayers];
    String? newScorerId;
    String? newScorerName;

    await _showPlayerPicker(
      title: 'Select New Scorer',
      players: allPlayers,
      canDismiss: true,
      onSelected: (id, name) {
        newScorerId = id;
        newScorerName = name;
      },
    );

    if (newScorerId != null && newScorerName != null && mounted) {
      try {
        await _scoringService.changeScorer(
          matchId: widget.matchId,
          newScorerId: newScorerId!,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Scorer changed to $newScorerName. You will be switched to watch mode.'),
              backgroundColor: AppColors.navyCardLight,
              duration: const Duration(seconds: 3),
            ),
          );

          // After changing scorer, current user is no longer the scorer
          // Navigate back and re-enter in watch mode
          await Future.delayed(const Duration(seconds: 1));
          if (mounted) {
            Navigator.of(context).pop();
          }
        }
      } catch (e, stack) {
        ErrorLogService.logError(
          errorType: 'scoring_change_scorer',
          message: e.toString(),
          stackTrace: stack.toString(),
          screen: 'ScoringScreen',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to change scorer: $e'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  /// Returns a map of bowlerId → overs bowled string (e.g. "2.3" for 2 overs 3 balls).
  Map<String, String> _getBowlerOversMap() {
    final Map<String, int> legalBallsPerBowler = {};
    for (final ball in _balls) {
      if (ball.bowlerId == null) continue;
      if (!ball.isWide && !ball.isNoBall) {
        legalBallsPerBowler[ball.bowlerId!] =
            (legalBallsPerBowler[ball.bowlerId!] ?? 0) + 1;
      }
    }
    // Include all bowling players so everyone shows overs (even 0)
    final Map<String, String> result = {};
    for (final p in _bowlingPlayers) {
      final id = p['profiles']?['id'] as String?;
      if (id == null) continue;
      final count = legalBallsPerBowler[id] ?? 0;
      final overs = count ~/ 6;
      final remainingBalls = count % 6;
      result[id] = remainingBalls == 0 ? '$overs' : '$overs.$remainingBalls';
    }
    return result;
  }

  Future<void> _showPlayerPicker({
    required String title,
    required List<Map<String, dynamic>> players,
    required Function(String id, String name) onSelected,
    bool canDismiss = false,
    Map<String, String>? bowlerOvers,
  }) async {
    if (players.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No players available for: $title'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.scoringBg,
      isDismissible: canDismiss,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (canDismiss)
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54),
                      onPressed: () => Navigator.pop(context),
                    ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: players.length,
                itemBuilder: (_, i) {
                  final profile = players[i]['profiles'];
                  if (profile == null) return const SizedBox.shrink();
                  final name = (profile['full_name'] as String?) ?? 'Unknown';
                  final initial =
                      name.isNotEmpty ? name[0].toUpperCase() : '?';
                  final jerseyNumber = players[i]['jersey_number'];
                  final playerId = profile['id'] as String?;
                  final oversText = bowlerOvers != null && playerId != null
                      ? bowlerOvers[playerId]
                      : null;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.primary.withOpacity(0.2),
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    title: Text(name,
                        style: const TextStyle(color: Colors.white)),
                    subtitle: Text(
                      [
                        if (jerseyNumber != null) '#$jerseyNumber',
                        if (oversText != null) '$oversText ov',
                      ].join(' · '),
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 12),
                    ),
                    trailing: oversText != null
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: AppColors.primary.withOpacity(0.15),
                            ),
                            child: Text(
                              '$oversText ov',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        : null,
                    onTap: () {
                      onSelected(profile['id'] as String, name);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // ─── Ball recording ───────────────────────────────────────────────

  Future<void> _addBall({
    required int runs,
    bool isWicket = false,
    String? wicketType,
    bool isWide = false,
    bool isNoBall = false,
    bool isBye = false,
    bool isLegBye = false,
  }) async {
    if (_striker == null || _currentBowler == null) {
      await _selectPlayers();
      return;
    }

    // Wagon wheel: ask for shot direction if enabled and runs > 0
    double? shotDirection;
    if (_wagonWheelEnabled && runs > 0 && !isWide && !isNoBall && !isBye && !isLegBye && !isWicket && mounted) {
      shotDirection = await showShotDirectionPicker(context, runs);
    }

    final outBatsmanId = _striker;

    try {
      await _scoringService.addBall(
        inningsId: widget.inningsId,
        overNumber: _currentOver,
        ballNumber: _currentBall,
        batsmanId: _striker!,
        bowlerId: _currentBowler!,
        runs: runs,
        isWicket: isWicket,
        wicketType: wicketType,
        isWide: isWide,
        isNoBall: isNoBall,
        isBye: isBye,
        isLegBye: isLegBye,
        shotDirection: shotDirection,
      );

      // Trigger celebration for boundaries (4s and 6s)
      if ((runs == 4 || runs == 6) && !isWide && !isNoBall && !isBye && !isLegBye && !isWicket && mounted) {
        setState(() => _celebrationRuns = runs);
      }

      final strikeWillRotate = !isWide && !isNoBall && runs % 2 != 0;

      if (strikeWillRotate) {
        final tempId = _striker;
        final tempName = _strikerName;
        setState(() {
          _striker = _nonStriker;
          _strikerName = _nonStrikerName;
          _nonStriker = tempId;
          _nonStrikerName = tempName;
        });
      }

      if (isWicket && _battingPlayers.isNotEmpty) {
        // ── County mode: lives system ──
        if (_isCountyMode) {
          // Count total wickets (including this one)
          final totalWickets = _balls.where((b) => b.isWicket).length + 1;
          if (totalWickets >= _maxLives) {
            // All lives used — innings over
            if (mounted) {
              await _loadInnings();
              _showInningsCompleteDialog();
              return;
            }
          }
          // Lives remain — batsman continues (no dismiss, no new batsman)
        } else {
          // ── Normal mode: dismiss and pick new batsman ──
          if (outBatsmanId != null) {
            setState(() => _dismissedBatsmen.add(outBatsmanId));
          }

          final activeBatsmen = <String>{
            if (_striker != null) _striker!,
            if (_nonStriker != null) _nonStriker!,
          };
          final availableBatsmen = _battingPlayers.where((p) {
            final pid = p['profiles']?['id'] as String?;
            return pid != null &&
                !activeBatsmen.contains(pid) &&
                !_dismissedBatsmen.contains(pid);
          }).toList();

          if (availableBatsmen.isNotEmpty) {
            await _showPlayerPicker(
              title: 'Select New Batsman',
              players: availableBatsmen,
              onSelected: (id, name) => setState(() {
                if (strikeWillRotate) {
                  _nonStriker = id;
                  _nonStrikerName = name;
                } else {
                  _striker = id;
                  _strikerName = name;
                }
              }),
            );
          } else {
            // All out — show innings complete dialog with undo option
            if (mounted) {
              await _loadInnings();
              _showInningsCompleteDialog();
              return;
            }
          }
        }
      }

      final matchOvers = _match?['overs'] ?? 20;
      final legalBalls =
          _balls.where((b) => !b.isWide && !b.isNoBall).length + 1;
      final isLastBallOfInnings =
          !isWide && !isNoBall && legalBalls >= matchOvers * 6;

      if (!isWide && !isNoBall && legalBalls % 6 == 0 && !isLastBallOfInnings) {
        // Skip bowler picker if only 1 bowler (county mode)
        if (_bowlingPlayers.length > 1) {
          await _showPlayerPicker(
            title: 'Select Bowler for Next Over',
            players: _bowlingPlayers
                .where((p) => p['profiles']['id'] != _currentBowler)
                .toList(),
            canDismiss: true,
            bowlerOvers: _getBowlerOversMap(),
            onSelected: (id, name) => setState(() {
              _currentBowler = id;
              _bowlerName = name;
            }),
          );
        }
        // Rotate strike at end of over (no-op in county since striker == nonStriker)
        final tempId = _striker;
        final tempName = _strikerName;
        setState(() {
          _striker = _nonStriker;
          _strikerName = _nonStrikerName;
          _nonStriker = tempId;
          _nonStrikerName = tempName;
        });
      }

      await _loadInnings();
      await _savePlayerState();

      // 2nd innings: check if target has been reached
      final inningsNumber = _innings?['innings_number'] ?? 1;
      if (inningsNumber == 2 && _firstInningsScore != null) {
        final currentRuns = _innings?['total_runs'] ?? 0;
        final target = _firstInningsScore! + 1;
        if (currentRuns >= target && mounted) {
          _showTargetAchievedDialog(currentRuns);
          return;
        }
      }

      if (isLastBallOfInnings && mounted) {
        _showInningsCompleteDialog();
      }
    } catch (e, stack) {
      ErrorLogService.logError(
        errorType: 'scoring_add_ball',
        message: e.toString(),
        stackTrace: stack.toString(),
        screen: 'ScoringScreen',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
        );
      }
    }
  }

  // ─── Dialog delegates ─────────────────────────────────────────────

  void _showWidePicker() =>
      showWidePicker(context, (r) => _addBall(runs: r, isWide: true));

  void _showNoBallPicker() =>
      showNoBallPicker(context, (r) => _addBall(runs: r, isNoBall: true));

  void _showOtherRunsPicker() =>
      showOtherRunsPicker(context, (r) => _addBall(runs: r));

  void _showWicketDialog() => showWicketDialog(
      context, (type) => _addBall(runs: 0, isWicket: true, wicketType: type));

  void _showTargetAchievedDialog(int currentRuns) {
    showTargetAchievedDialog(
      context: context,
      matchId: widget.matchId,
      currentRuns: currentRuns,
      totalWickets: _innings?['total_wickets'] ?? 0,
      totalBatters: _battingPlayers.length,
      firstInningsScore: _firstInningsScore ?? 0,
      onCompleteMatch: () => _completeMatchAndUpdateCounty(),
      onUndoLastBall: _undoLastBall,
    );
  }

  void _showInningsCompleteDialog() {
    showInningsCompleteDialog(
      context: context,
      matchId: widget.matchId,
      totalRuns: _innings?['total_runs'] ?? 0,
      totalWickets: _innings?['total_wickets'] ?? 0,
      matchOvers: _match?['overs'] ?? 20,
      inningsNumber: _innings?['innings_number'] ?? 1,
      onStartSecondInnings: _startSecondInnings,
      onCompleteMatch: () => _completeMatchAndUpdateCounty(),
      onUndoLastBall: _undoLastBall,
    );
  }

  /// Completes the match and, if county mode, updates county points.
  Future<void> _completeMatchAndUpdateCounty() async {
    try {
      await _scoringService.completeMatch(widget.matchId);
    } catch (e, stack) {
      ErrorLogService.logError(
        errorType: 'scoring_complete_match',
        message: e.toString(),
        stackTrace: stack.toString(),
        screen: 'ScoringScreen',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to complete match: $e'),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      rethrow; // Let the dialog know it failed
    }

    // ── County mode: update county points ──
    if (_isCountyMode) {
      try {
        final countyMatchId = _match?['county_match_id'] as String?;
        if (countyMatchId != null) {
          // Get the county match record to find challenger/opponent IDs
          final countyMatch = await supabase
              .from('county_matches')
              .select()
              .eq('id', countyMatchId)
              .maybeSingle();

          if (countyMatch != null && countyMatch['status'] == 'live') {
            final challengerId = countyMatch['challenger_id'] as String;
            final opponentId = countyMatch['opponent_id'] as String;

            // Look up innings to determine winner
            final allInnings = await supabase
                .from('innings')
                .select('innings_number, total_runs, batting_team_id')
                .eq('match_id', widget.matchId)
                .order('innings_number');

            if (allInnings.length >= 2) {
              final inn1 = allInnings[0];
              final inn2 = allInnings[1];
              final inn1Runs = (inn1['total_runs'] as num?)?.toInt() ?? 0;
              final inn2Runs = (inn2['total_runs'] as num?)?.toInt() ?? 0;

              // 'team1' = challenger, 'team2' = opponent (virtual IDs from toss)
              String? winnerId;
              bool isDraw = false;
              if (inn1Runs > inn2Runs) {
                final winSide = inn1['batting_team_id'] as String;
                winnerId = winSide == 'team1' ? challengerId : opponentId;
              } else if (inn2Runs > inn1Runs) {
                final winSide = inn2['batting_team_id'] as String;
                winnerId = winSide == 'team1' ? challengerId : opponentId;
              } else {
                isDraw = true;
              }

              await _countyService.completeMatch(
                matchId: countyMatchId,
                winnerId: winnerId,
                challengerId: challengerId,
                opponentId: opponentId,
                isDraw: isDraw,
              );
            }
          }
        }
      } catch (e) {
        debugPrint('County points update error: $e');
      }
    }
  }

  // ─── Innings management ───────────────────────────────────────────

  Future<void> _startSecondInnings() async {
    try {
      final secondInnings = await _scoringService.createInnings(
        matchId: widget.matchId,
        battingTeamId: widget.bowlingTeamId,
        bowlingTeamId: widget.battingTeamId,
        inningsNumber: 2,
      );
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ScoringScreen(
              matchId: widget.matchId,
              inningsId: secondInnings['id'],
              battingTeamId: widget.bowlingTeamId,
              bowlingTeamId: widget.battingTeamId,
              isWatchOnly: widget.isWatchOnly,
            ),
          ),
        );
      }
    } catch (e, stack) {
      ErrorLogService.logError(
        errorType: 'scoring_second_innings',
        message: e.toString(),
        stackTrace: stack.toString(),
        screen: 'ScoringScreen',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _undoLastBall() async {
    if (_balls.isEmpty) return;
    await _scoringService.undoLastBall(widget.inningsId);
    await _loadInnings();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Last ball undone ↩️'),
          backgroundColor: AppColors.navyCardLight,
        ),
      );
    }
  }

  Future<void> _editBall(BallModel ball) async {
    // Remember if this is the last ball BEFORE we open the sheet,
    // so we can recalculate striker if its parity changes.
    final isLastBall =
        _balls.isNotEmpty && _balls.last.id == ball.id;

    // Capture original parity for the last-ball striker recalculation.
    final wasLegalOdd =
        !ball.isWide && !ball.isNoBall && ball.runs.isOdd;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.scoringBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => EditBallSheet(
        ball: ball,
        onEdit: (runs, isWicket, wicketType, isWide, isNoBall, reason) async {
          await _scoringService.editBall(
            ballId: ball.id,
            inningsId: widget.inningsId,
            runs: runs,
            isWicket: isWicket,
            wicketType: wicketType,
            isWide: isWide,
            isNoBall: isNoBall,
            editReason: reason,
          );
          await _loadInnings();

          // ── Recalculate striker after last-ball edit ──────────────
          // If the edit changed whether the last ball was an odd-run
          // legal delivery, the striker and non-striker must be swapped
          // to keep the correct batsman facing.
          if (isLastBall && mounted) {
            final isNowLegalOdd = !isWide && !isNoBall && runs.isOdd;
            if (wasLegalOdd != isNowLegalOdd) {
              final tempId = _striker;
              final tempName = _strikerName;
              setState(() {
                _striker = _nonStriker;
                _strikerName = _nonStrikerName;
                _nonStriker = tempId;
                _nonStrikerName = tempName;
              });
              await _savePlayerState();
            }
          }

          if (mounted) Navigator.pop(context);
        },
      ),
    );
  }

  // ─── Computed helpers ─────────────────────────────────────────────

  String _teamName(String? id) {
    if (id == null || _match == null) return 'Team';
    // County matches use virtual IDs 'team1'/'team2' and player names
    if (id == 'team1') return _match!['player1_name'] ?? 'Player 1';
    if (id == 'team2') return _match!['player2_name'] ?? 'Player 2';
    final t1 = _match!['team1'];
    final t2 = _match!['team2'];
    if (t1 != null && (t1['id'] as String?) == id) return t1['name'] ?? 'Team 1';
    if (t2 != null && (t2['id'] as String?) == id) return t2['name'] ?? 'Team 2';
    return 'Team';
  }

  List<BallModel> _getCurrentOverBalls() =>
      _balls.where((b) => b.overNumber == _currentOver).toList();

  Color _getBallColor(BallModel ball) {
    if (ball.isWicket) return AppColors.wagonWheelWicket;
    if (ball.isWide || ball.isNoBall) return AppColors.wagonWheelExtra;
    if (ball.runs == 4) return AppColors.wagonWheelFour;
    if (ball.runs == 6) return AppColors.wagonWheelSix;
    return Colors.white24;
  }

  Color _historyBallColor(BallModel ball) {
    if (ball.isWicket) return AppColors.wagonWheelWicket;
    if (ball.isWide || ball.isNoBall) return AppColors.wagonWheelExtra;
    if (ball.runs == 4) return AppColors.wagonWheelFour;
    if (ball.runs == 6) return AppColors.wagonWheelSix;
    return AppColors.neutralDot;
  }

  Map<int, List<BallModel>> get _ballsByOver {
    final Map<int, List<BallModel>> grouped = {};
    for (final ball in _balls) {
      grouped.putIfAbsent(ball.overNumber, () => []).add(ball);
    }
    return grouped;
  }

  Map<String, String> get _playerNameLookup {
    final map = <String, String>{};
    for (final p in [..._battingPlayers, ..._bowlingPlayers]) {
      final profile = p['profiles'];
      if (profile == null) continue;
      final id = profile['id'] as String?;
      final name = profile['full_name'] as String?;
      if (id != null && name != null) map[id] = name;
    }
    return map;
  }

  Map<String, Map<String, int>> get _batsmanStats {
    final Map<String, Map<String, int>> stats = {};
    final nameMap = _playerNameLookup;
    for (final ball in _balls) {
      if (ball.batsmanId == null || ball.isWide) continue;
      final name =
          ball.batsmanName ?? nameMap[ball.batsmanId] ?? ball.batsmanId!;
      stats.putIfAbsent(
          name, () => {'runs': 0, 'balls': 0, 'fours': 0, 'sixes': 0});
      if (!ball.isBye && !ball.isLegBye) {
        stats[name]!['runs'] = stats[name]!['runs']! + ball.runs;
      }
      stats[name]!['balls'] = stats[name]!['balls']! + 1;
      if (ball.runs == 4) stats[name]!['fours'] = stats[name]!['fours']! + 1;
      if (ball.runs == 6) stats[name]!['sixes'] = stats[name]!['sixes']! + 1;
    }
    return stats;
  }

  Map<String, Map<String, int>> get _bowlerStats {
    final Map<String, Map<String, int>> stats = {};
    final nameMap = _playerNameLookup;
    for (final ball in _balls) {
      if (ball.bowlerId == null) continue;
      final name =
          ball.bowlerName ?? nameMap[ball.bowlerId] ?? ball.bowlerId!;
      stats.putIfAbsent(
          name,
          () =>
              {'runs': 0, 'balls': 0, 'wickets': 0, 'wides': 0, 'noballs': 0});
      stats[name]!['runs'] = stats[name]!['runs']! + ball.runs;
      if (!ball.isWide && !ball.isNoBall) {
        stats[name]!['balls'] = stats[name]!['balls']! + 1;
      }
      if (ball.isWicket)
        stats[name]!['wickets'] = stats[name]!['wickets']! + 1;
      if (ball.isWide) stats[name]!['wides'] = stats[name]!['wides']! + 1;
      if (ball.isNoBall)
        stats[name]!['noballs'] = stats[name]!['noballs']! + 1;
    }
    return stats;
  }

  // ─── Share ───────────────────────────────────────────────────────

  void _shareMatchScore() {
    final team1 = _match?['team1']?['name'] ?? _match?['player1_name'] ?? 'Team 1';
    final team2 = _match?['team2']?['name'] ?? _match?['player2_name'] ?? 'Team 2';
    final totalRuns = (_innings?['total_runs'] as num?)?.toInt() ?? 0;
    final totalWickets = (_innings?['total_wickets'] as num?)?.toInt() ?? 0;
    final totalOvers = _innings?['total_overs'] ?? 0;
    final inningsNumber = (_innings?['innings_number'] as num?)?.toInt() ?? 1;
    final matchOvers = (_match?['overs'] as num?)?.toInt() ?? 20;
    final isCompleted = _match?['status'] == 'completed';

    final battingName = _teamName(widget.battingTeamId);
    final bowlingName = _teamName(widget.bowlingTeamId);

    final shareUrl = '${SupabaseConfig.matchShareBaseUrl}#${widget.matchId}';

    final buf = StringBuffer();
    buf.writeln('🏏 *$team1 vs $team2*');
    buf.writeln('─────────────────');

    if (inningsNumber == 2 && _firstInningsData != null) {
      final inn1Runs = (_firstInningsData?['total_runs'] as num?)?.toInt() ?? 0;
      final inn1Wickets = (_firstInningsData?['total_wickets'] as num?)?.toInt() ?? 0;
      final inn1OverRaw = _firstInningsData?['total_overs'];
      final inn1Overs = inn1OverRaw is num ? inn1OverRaw.toStringAsFixed(1) : '--';
      final inn1TeamId = _firstInningsData?['batting_team_id'] as String?;
      final inn1TeamName = inn1TeamId != null ? _teamName(inn1TeamId) : bowlingName;
      buf.writeln('$inn1TeamName: $inn1Runs/$inn1Wickets ($inn1Overs ov)');
    }

    buf.writeln('$battingName: $totalRuns/$totalWickets ($totalOvers/$matchOvers ov)');

    if (inningsNumber == 2 && _firstInningsScore != null && !isCompleted) {
      final target = _firstInningsScore! + 1;
      final need = target - totalRuns;
      if (need > 0) {
        buf.writeln('Need $need runs to win');
      } else {
        buf.writeln('🎉 $battingName won!');
      }
    }

    if (isCompleted && _firstInningsData != null) {
      final inn1Runs = (_firstInningsData?['total_runs'] as num?)?.toInt() ?? 0;
      if (totalRuns > inn1Runs) {
        final wktsLeft = _battingPlayers.length - totalWickets - 1;
        buf.writeln('✅ $battingName won by $wktsLeft wicket${wktsLeft != 1 ? "s" : ""}');
      } else if (inn1Runs > totalRuns) {
        final diff = inn1Runs - totalRuns;
        final inn1TeamId = _firstInningsData?['batting_team_id'] as String?;
        final inn1TeamName = inn1TeamId != null ? _teamName(inn1TeamId) : bowlingName;
        buf.writeln('✅ $inn1TeamName won by $diff run${diff != 1 ? "s" : ""}');
      } else {
        buf.writeln('🤝 Match tied!');
      }
    }

    // Current players info
    if (_strikerName != null && !isCompleted) {
      final batStats = _batsmanStats;
      final bowlStats = _bowlerStats;
      final sStat = batStats[_strikerName];
      final nsStat = _nonStrikerName != null ? batStats[_nonStrikerName] : null;
      final bStat = _bowlerName != null ? bowlStats[_bowlerName] : null;

      buf.writeln('');
      buf.writeln('🏏 Batting:');
      if (sStat != null) {
        buf.writeln('  $_strikerName* ${sStat['runs']}(${sStat['balls']})');
      }
      if (nsStat != null) {
        buf.writeln('  $_nonStrikerName ${nsStat['runs']}(${nsStat['balls']})');
      }
      if (bStat != null) {
        final bBalls = (bStat['balls'] as num?)?.toInt() ?? 0;
        buf.writeln('🎳 Bowling:');
        buf.writeln('  $_bowlerName ${bBalls ~/ 6}.${bBalls % 6}-${bStat['runs']}-${bStat['wickets']}');
      }
    }

    buf.writeln('');
    buf.writeln('📊 View full scorecard:');
    buf.writeln(shareUrl);

    Share.share(buf.toString());
  }

  // ─── Build ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.navyCard,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final totalRuns = (_innings?['total_runs'] as num?)?.toInt() ?? 0;
    final totalWickets = (_innings?['total_wickets'] as num?)?.toInt() ?? 0;
    final totalOvers = (_innings?['total_overs'] as num?)?.toDouble() ?? 0.0;
    final matchOvers = (_match?['overs'] as num?)?.toInt() ?? 20;
    final inningsNumber = (_innings?['innings_number'] as num?)?.toInt() ?? 1;
    final isCompleted = _match?['status'] == 'completed';
    final isReadOnly = isCompleted || widget.isWatchOnly;

    // Team names
    final battingName = _teamName(widget.battingTeamId);
    final bowlingName = _teamName(widget.bowlingTeamId);

    // 1st innings data (shown in 2nd innings header)
    final inn1Runs = (_firstInningsData?['total_runs'] as num?)?.toInt() ?? _firstInningsScore ?? 0;
    final inn1Wickets = (_firstInningsData?['total_wickets'] as num?)?.toInt() ?? 0;
    final inn1OverRaw = _firstInningsData?['total_overs'];
    final inn1Overs = inn1OverRaw is num ? inn1OverRaw.toStringAsFixed(1) : '--';
    final inn1TeamId = _firstInningsData?['batting_team_id'] as String?;
    final inn1TeamName = inn1TeamId != null ? _teamName(inn1TeamId) : bowlingName;

    // Target info
    final target = _firstInningsScore != null ? _firstInningsScore! + 1 : null;
    final needRuns = target != null ? (target - totalRuns) : null;

    // Result text (shown when completed)
    String resultText = '';
    if (isCompleted && _firstInningsData != null) {
      if (totalRuns > inn1Runs) {
        final wktsLeft = _battingPlayers.length - totalWickets - 1;
        resultText =
            '$battingName won by $wktsLeft wicket${wktsLeft != 1 ? "s" : ""}';
      } else if (inn1Runs > totalRuns) {
        final diff = inn1Runs - totalRuns;
        resultText = '$inn1TeamName won by $diff run${diff != 1 ? "s" : ""}';
      } else {
        resultText = 'Match tied!';
      }
    }

    // Individual player stats for the live header
    final batStats = _batsmanStats;
    final bowlStats = _bowlerStats;
    final strikerStat = _strikerName != null ? batStats[_strikerName] : null;
    final nonStrikerStat = _nonStrikerName != null ? batStats[_nonStrikerName] : null;
    final bowlerStat = _bowlerName != null ? bowlStats[_bowlerName] : null;

    // Pre-build the live header for the scoring tab
    final liveHeader = LiveHeader(
      totalRuns: totalRuns,
      totalWickets: totalWickets,
      totalOvers: totalOvers,
      matchOvers: matchOvers,
      currentOverBalls: _getCurrentOverBalls(),
      inningsNumber: inningsNumber,
      battingName: battingName,
      bowlingName: bowlingName,
      inn1TeamName: inn1TeamName,
      inn1Runs: inn1Runs,
      inn1Wickets: inn1Wickets,
      inn1Overs: inn1Overs,
      isCompleted: isCompleted,
      target: target,
      needRuns: needRuns,
      resultText: resultText,
      striker: _striker,
      strikerName: _strikerName,
      nonStrikerName: _nonStrikerName,
      bowlerName: _bowlerName,
      strikerRuns: strikerStat?['runs'] ?? 0,
      strikerBalls: strikerStat?['balls'] ?? 0,
      nonStrikerRuns: nonStrikerStat?['runs'] ?? 0,
      nonStrikerBalls: nonStrikerStat?['balls'] ?? 0,
      bowlerWickets: bowlerStat?['wickets'] ?? 0,
      bowlerRunsConceded: bowlerStat?['runs'] ?? 0,
      bowlerBallsBowled: bowlerStat?['balls'] ?? 0,
      hasBattingPlayers: _battingPlayers.isNotEmpty,
      hasBowlingPlayers: _bowlingPlayers.isNotEmpty,
      onSelectPlayers: isReadOnly ? () {} : _selectPlayers,
      // Inline swap button — swaps the two batsmen without a picker
      onChangeStriker: isReadOnly ? null : _swapStrike,
      onChangeBowler: isReadOnly ? null : _changeBowler,
      getBallColor: _getBallColor,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final shouldLeave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.scoringBg,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            title: const Text(
              'Leave match?',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18),
            ),
            content: const Text(
              'Your scoring progress is saved. You can resume from the Matches screen anytime.',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Stay',
                    style: TextStyle(
                        color: Colors.white54,
                        fontWeight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Leave',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        );
        if (shouldLeave == true && mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.navyCard,
        appBar: AppBar(
          backgroundColor: AppColors.navyCard,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.navyCard, AppColors.navyCardLight],
              ),
            ),
          ),
          title: Text(
            '${_match?['team1']?['name'] ?? _match?['player1_name'] ?? 'Team 1'} vs ${_match?['team2']?['name'] ?? _match?['player2_name'] ?? 'Team 2'}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            // Watch mode indicator
            if (widget.isWatchOnly && !isCompleted)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.orange.withOpacity(0.2),
                  border: Border.all(color: Colors.orange.withOpacity(0.5)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.visibility, color: Colors.orange, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'WATCHING',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            // Refresh button for watch mode
            if (widget.isWatchOnly)
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: () async {
                  await _refreshWatchData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Score refreshed'),
                        duration: Duration(seconds: 1),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                },
                tooltip: 'Refresh score',
              ),
            if (_balls.isNotEmpty && !isReadOnly)
              IconButton(
                icon: const Icon(Icons.undo, color: Colors.white),
                onPressed: _undoLastBall,
                tooltip: 'Undo last ball',
              ),
            if (!isReadOnly)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white70),
                color: AppColors.scoringBg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  switch (value) {
                    case 'change_striker':
                      _changeStriker();
                      break;
                    case 'change_bowler':
                      _changeBowler();
                      break;
                    case 'change_scorer':
                      _changeScorer();
                      break;
                    case 'toggle_wagon_wheel':
                      setState(() => _wagonWheelEnabled = !_wagonWheelEnabled);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            _wagonWheelEnabled
                                ? '🎯 Wagon Wheel enabled — tap direction after each shot'
                                : '🎯 Wagon Wheel disabled',
                          ),
                          duration: const Duration(seconds: 2),
                          backgroundColor: _wagonWheelEnabled
                              ? AppColors.county
                              : Colors.grey.shade700,
                        ),
                      );
                      break;
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'change_striker',
                    child: Row(children: [
                      Icon(Icons.swap_vert,
                          color: AppColors.tournament, size: 20),
                      SizedBox(width: 10),
                      Text('Change Striker',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'change_bowler',
                    child: Row(children: [
                      Icon(Icons.sports_cricket,
                          color: AppColors.tournament, size: 20),
                      SizedBox(width: 10),
                      Text('Change Bowler',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'change_scorer',
                    child: Row(children: [
                      Icon(Icons.edit_note,
                          color: AppColors.tournament, size: 20),
                      SizedBox(width: 10),
                      Text('Change Scorer',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'toggle_wagon_wheel',
                    child: Row(children: [
                      Icon(
                        _wagonWheelEnabled ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: _wagonWheelEnabled ? AppColors.chartInn1 : AppColors.tournament,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _wagonWheelEnabled ? 'Wagon Wheel: ON' : 'Wagon Wheel: OFF',
                        style: TextStyle(
                          color: _wagonWheelEnabled ? AppColors.chartInn1 : Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ]),
                  ),
                ],
              ),
            // Share button — always visible
            IconButton(
              icon: const Icon(Icons.share, color: Colors.white70, size: 20),
              onPressed: _shareMatchScore,
              tooltip: 'Share score',
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.primary,
            labelColor: AppColors.primary,
            unselectedLabelColor: Colors.white38,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
            tabs: const [
              Tab(text: 'LIVE'),
              Tab(text: 'SCORECARD'),
              Tab(text: 'OVERS'),
              Tab(text: 'SQUADS'),
            ],
          ),
        ),
        body: Stack(
          children: [
            TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Live scoring
                ScoringTab(
                  totalRuns: totalRuns,
                  totalWickets: totalWickets,
                  matchOvers: matchOvers,
                  isCompleted: isCompleted,
                  isWatchOnly: widget.isWatchOnly,
                  liveHeader: liveHeader,
                  balls: _balls,
                  onAddRuns: (runs) => _addBall(runs: runs),
                  onShowWidePicker: _showWidePicker,
                  onShowNoBallPicker: _showNoBallPicker,
                  onBye: () => _addBall(runs: 1, isBye: true),
                  onLegBye: () => _addBall(runs: 1, isLegBye: true),
                  onShowWicketDialog: _showWicketDialog,
                  onEditBall: _editBall,
                  getHistoryBallColor: _historyBallColor,
                  onUndo: _undoLastBall,
                  onShowOtherRunsPicker: _showOtherRunsPicker,
                  canUndo: _balls.isNotEmpty && !widget.isWatchOnly,
                ),

                // Tab 2: Scorecard
                ScorecardTab(
                  totalRuns: totalRuns,
                  totalWickets: totalWickets,
                  totalOvers: totalOvers,
                  matchOvers: matchOvers,
                  batsmanStats: _batsmanStats,
                  bowlerStats: _bowlerStats,
                  ballsByOver: _ballsByOver,
                  isCompleted: isCompleted,
                  battingTeamName: battingName,
                  getBallColor: _getBallColor,
                ),

                // Tab 3: Overs
                OversTab(
                  balls: _balls,
                  ballsByOver: _ballsByOver,
                  totalRuns: totalRuns,
                  totalWickets: totalWickets,
                  totalOvers: totalOvers,
                  battingTeamName: battingName,
                  firstInningsScore: _firstInningsScore,
                  inningsNumber: inningsNumber,
                  playerNameLookup: _playerNameLookup,
                  getBallColor: _getBallColor,
                ),

                // Tab 4: Squads
                SquadsTab(
                  battingTeamId: widget.battingTeamId,
                  bowlingTeamId: widget.bowlingTeamId,
                  match: _match,
                ),
              ],
            ),
            // Celebration overlay for boundaries
            if (_celebrationRuns != null)
              Positioned.fill(
                child: BoundaryCelebration(
                  runs: _celebrationRuns!,
                  onComplete: () {
                    if (mounted) setState(() => _celebrationRuns = null);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
