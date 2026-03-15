import 'dart:async';
import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import 'package:share_plus/share_plus.dart';
import '../../main.dart';
import '../../config/supabase_config.dart';
import '../../services/team_service.dart';
import '../search/user_status_screen.dart';
import '../home/home_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// import 'widgets/match_charts.dart';
// import '../scoring/widgets/wagon_wheel.dart';

/// Cricbuzz-style match result screen with tabs: Info, Live, Scorecard, Squads, Overs.
class MatchResultScreen extends StatefulWidget {
  final String matchId;

  const MatchResultScreen({super.key, required this.matchId});

  @override
  State<MatchResultScreen> createState() => _MatchResultScreenState();
}

class _MatchResultScreenState extends State<MatchResultScreen>
    with SingleTickerProviderStateMixin {
  // ── Data ──────────────────────────────────────────────────────────
  Map<String, dynamic>? _match;
  List<Map<String, dynamic>> _innings = [];
  Map<String, List<Map<String, dynamic>>> _ballsByInnings = {};
  Map<String, String> _playerNames = {};
  bool _loading = true;

  // Squad data
  final _teamService = TeamService();
  Map<String, List<Map<String, dynamic>>> _squads = {};

  late TabController _tabController;

  // ── Realtime subscriptions ──────────────────────────────────────
  RealtimeChannel? _ballsChannel;
  RealtimeChannel? _inningsChannel;
  Timer? _debounceTimer;
  Timer? _pollingTimer; // Fallback polling when realtime fails

  // ── Colours ───────────────────────────────────────────────────────
  // ── Dark Cricket Theme ───────────────────────────────────────────
  static const _navy = AppColors.navyCard;        // Deep navy background
  static const _navyLight = AppColors.navyCardLight;    // Lighter navy for cards
  static const _orange = AppColors.primary;       // Orange accent
  static const _orangeDark = AppColors.orangeDark;   // Darker orange
  static const _gold = AppColors.goldHighlight;         // Gold highlights
  static const _white = Colors.white;
  static const _white70 = Colors.white70;
  static const _greenAccent = AppColors.chartInn1;  // Win/result text

  void _openPlayerProfile(String? playerId) {
    if (playerId == null || playerId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserStatusScreen(userId: playerId),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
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

  /// Debounced reload — prevents rapid-fire reloads when scorer adds balls quickly.
  void _debouncedReload() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _load(isRealtimeRefresh: true);
    });
  }

  /// Subscribe to realtime changes on balls & innings for this match.
  void _subscribeToRealtime() {
    final inningsIds = _innings.map((i) => i['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
    if (inningsIds.isEmpty) return;

    // Remove old channels first to avoid stale/duplicate subscriptions
    _removeChannels();

    // Subscribe to balls table — reload when any ball changes
    _ballsChannel = supabase
        .channel('match-balls-${widget.matchId}-${DateTime.now().millisecondsSinceEpoch}')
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
            _startPollingFallback();
          } else if (status == RealtimeSubscribeStatus.subscribed) {
            _pollingTimer?.cancel();
          }
        });

    // Subscribe to innings table — reload when innings totals update
    _inningsChannel = supabase
        .channel('match-innings-${widget.matchId}-${DateTime.now().millisecondsSinceEpoch}')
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

    debugPrint('Realtime: subscribed to balls & innings channels');

    // Start polling as fallback — realtime can silently disconnect on mobile
    _startPollingFallback();
  }

  /// Polling fallback: refresh every 10 seconds in case realtime drops
  void _startPollingFallback() {
    _pollingTimer?.cancel();
    final isLive = _match?['status'] == 'live';
    if (!isLive) return; // Only poll for live matches
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _load(isRealtimeRefresh: true);
    });
  }

  // ── Data loading ──────────────────────────────────────────────────
  Future<void> _load({bool isRealtimeRefresh = false}) async {
    debugPrint('MatchResultScreen: loading matchId=${widget.matchId} (realtime=$isRealtimeRefresh)');

    // Step 1: Load match
    Map<String, dynamic>? matchRes;
    try {
      matchRes = await supabase
          .from('matches')
          .select('*, team1:team1_id(id, name), team2:team2_id(id, name)')
          .eq('id', widget.matchId)
          .single();
      debugPrint('MatchResultScreen: match loaded OK');
    } catch (e) {
      debugPrint('MatchResultScreen: MATCH LOAD FAILED: $e');
      if (mounted) setState(() => _loading = false);
      return;
    }

    // Step 2: Load innings
    List<Map<String, dynamic>> innings = [];
    try {
      final inningsRes = await supabase
          .from('innings')
          .select(
              'id, innings_number, batting_team_id, bowling_team_id, total_runs, total_wickets, total_overs')
          .eq('match_id', widget.matchId)
          .order('innings_number', ascending: true);
      innings = (inningsRes as List).cast<Map<String, dynamic>>();
      innings.sort((a, b) =>
          ((a['innings_number'] as num?)?.toInt() ?? 0).compareTo((b['innings_number'] as num?)?.toInt() ?? 0));
      debugPrint('MatchResultScreen: ${innings.length} innings loaded');
    } catch (e) {
      debugPrint('MatchResultScreen: INNINGS LOAD FAILED: $e');
    }

    // Step 3: Load balls per innings
    final Map<String, List<Map<String, dynamic>>> ballsByInnings = {};
    final Set<String> allPlayerIds = {};
    for (final inn in innings) {
      try {
        final innId = inn['id']?.toString() ?? '';
        if (innId.isEmpty) {
          debugPrint('MatchResultScreen: innings has null/empty id, skipping');
          continue;
        }
        final ballsRes = await supabase
            .from('balls')
            .select()
            .eq('innings_id', innId);
        final balls = (ballsRes as List).cast<Map<String, dynamic>>();
        // Sort in Dart for reliability
        balls.sort((a, b) {
          final oa = (a['over_number'] as num?)?.toInt() ?? 0;
          final ob = (b['over_number'] as num?)?.toInt() ?? 0;
          if (oa != ob) return oa.compareTo(ob);
          final ba2 = (a['ball_number'] as num?)?.toInt() ?? 0;
          final bb2 = (b['ball_number'] as num?)?.toInt() ?? 0;
          return ba2.compareTo(bb2);
        });
        ballsByInnings[innId] = balls;
        for (final b in balls) {
          final batId = b['batsman_id'];
          final bowlId = b['bowler_id'];
          if (batId != null) allPlayerIds.add(batId.toString());
          if (bowlId != null) allPlayerIds.add(bowlId.toString());
        }
        debugPrint('MatchResultScreen: innings $innId has ${balls.length} balls');
      } catch (e, stack) {
        debugPrint('MatchResultScreen: BALLS LOAD FAILED for innings: $e');
        debugPrint('Stack: $stack');
      }
    }

    // Step 4: Load player names
    final Map<String, String> playerNames = {};
    if (allPlayerIds.isNotEmpty) {
      try {
        final profilesRes = await supabase
            .from('profiles')
            .select('id, full_name')
            .inFilter('id', allPlayerIds.toList());
        for (final p in (profilesRes as List).cast<Map<String, dynamic>>()) {
          playerNames[p['id'] as String] = p['full_name'] as String? ?? 'Unknown';
        }
        debugPrint('MatchResultScreen: ${playerNames.length} player names loaded');
      } catch (e) {
        debugPrint('MatchResultScreen: PLAYER NAMES LOAD FAILED: $e');
      }
    }

    // Set core data
    if (mounted) {
      setState(() {
        _match = matchRes;
        _innings = innings;
        _ballsByInnings = ballsByInnings;
        _playerNames = playerNames;
        _loading = false;
      });
    }

    // Start realtime subscriptions after first load (only once)
    if (!isRealtimeRefresh && _ballsChannel == null) {
      _subscribeToRealtime();
    }

    // Step 5: Load squads (non-blocking)
    try {
      final squads = <String, List<Map<String, dynamic>>>{};
      final team1Id = matchRes?['team1']?['id'] as String?;
      final team2Id = matchRes?['team2']?['id'] as String?;
      for (final teamId in [team1Id, team2Id]) {
        if (teamId == null) continue;
        final userIds = await _teamService.getMatchSquadUserIds(
          matchId: widget.matchId,
          teamId: teamId,
        );
        if (userIds.isNotEmpty) {
          final profiles = await supabase
              .from('profiles')
              .select('id, full_name')
              .inFilter('id', userIds);
          squads[teamId] = (profiles as List).cast<Map<String, dynamic>>();
        }
      }
      if (mounted && squads.isNotEmpty) {
        setState(() => _squads = squads);
        debugPrint('MatchResultScreen: squads loaded');
      }
    } catch (e) {
      debugPrint('Squad load error (non-fatal): $e');
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────
  String _teamName(String? teamId) {
    if (teamId == null || _match == null) return 'Team';
    // County matches use virtual IDs 'team1'/'team2'
    if (teamId == 'team1') return _match!['player1_name'] as String? ?? 'Player 1';
    if (teamId == 'team2') return _match!['player2_name'] as String? ?? 'Player 2';
    final t1 = _match!['team1'];
    final t2 = _match!['team2'];
    if (t1 != null && (t1['id'] as String?) == teamId) return t1['name'] as String? ?? 'Team 1';
    if (t2 != null && (t2['id'] as String?) == teamId) return t2['name'] as String? ?? 'Team 2';
    return 'Team';
  }

  String _teamShort(String? teamId) {
    final name = _teamName(teamId);
    if (name.length <= 16) return name;
    return name.substring(0, 16);
  }

  String _resultText() {
    if (_innings.length < 2) return '';
    final inn1 = _innings[0];
    final inn2 = _innings[1];
    final score1 = (inn1['total_runs'] as num?)?.toInt() ?? 0;
    final score2 = (inn2['total_runs'] as num?)?.toInt() ?? 0;
    final wkts2 = (inn2['total_wickets'] as num?)?.toInt() ?? 0;
    final firstTeam = _teamName(inn1['batting_team_id'] as String?);
    final secondTeam = _teamName(inn2['batting_team_id'] as String?);

    if (score2 > score1) {
      final wicketsLeft = 10 - wkts2;
      return '$secondTeam won by $wicketsLeft wicket${wicketsLeft != 1 ? 's' : ''}';
    } else if (score1 > score2) {
      final diff = score1 - score2;
      return '$firstTeam won by $diff run${diff != 1 ? 's' : ''}';
    } else {
      return 'Match Tied';
    }
  }

  void _shareMatchResult() {
    if (_match == null) return;
    final team1 = _match!['team1']?['name'] ?? _match!['player1_name'] ?? 'Team 1';
    final team2 = _match!['team2']?['name'] ?? _match!['player2_name'] ?? 'Team 2';
    final shareUrl = '${SupabaseConfig.matchShareBaseUrl}#${widget.matchId}';

    final buf = StringBuffer();
    buf.writeln('🏏 *$team1 vs $team2*');
    buf.writeln('─────────────────');
    for (final inn in _innings) {
      final tn = _teamName(inn['batting_team_id'] as String?);
      buf.writeln('$tn: ${inn['total_runs'] ?? 0}/${inn['total_wickets'] ?? 0} (${inn['total_overs'] ?? 0} ov)');
    }
    final result = _resultText();
    if (result.isNotEmpty) {
      buf.writeln('');
      buf.writeln('✅ $result');
    }
    buf.writeln('');
    buf.writeln('📊 View full scorecard:');
    buf.writeln(shareUrl);
    Share.share(buf.toString());
  }

  List<Map<String, dynamic>> get _allBalls {
    final all = <Map<String, dynamic>>[];
    for (final balls in _ballsByInnings.values) all.addAll(balls);
    return all;
  }

  Map<String, dynamic>? _manOfTheMatch() {
    final playerScores = <String, Map<String, dynamic>>{};
    for (final ball in _allBalls) {
      final batId = ball['batsman_id']?.toString();
      if (batId != null && ball['is_wide'] != true) {
        playerScores.putIfAbsent(batId,
            () => {'id': batId, 'name': _playerNames[batId] ?? 'Unknown', 'runs': 0, 'wickets': 0, 'score': 0.0});
        if (ball['is_bye'] != true && ball['is_leg_bye'] != true) {
          playerScores[batId]!['runs'] = (playerScores[batId]!['runs'] as int) + ((ball['runs'] as num?)?.toInt() ?? 0);
        }
      }
      final bowlId = ball['bowler_id']?.toString();
      if (bowlId != null) {
        playerScores.putIfAbsent(bowlId,
            () => {'id': bowlId, 'name': _playerNames[bowlId] ?? 'Unknown', 'runs': 0, 'wickets': 0, 'score': 0.0});
        if (ball['is_wicket'] == true) {
          playerScores[bowlId]!['wickets'] = (playerScores[bowlId]!['wickets'] as int) + 1;
        }
      }
    }
    for (final e in playerScores.values) {
      e['score'] = (e['runs'] as int).toDouble() + (e['wickets'] as int) * 25.0;
    }
    if (playerScores.isEmpty) return null;
    final sorted = playerScores.values.toList()
      ..sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
    return sorted.first;
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: _navy,
        body: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: _orange)),
      );
    }

    return Scaffold(
      backgroundColor: _navy,
      body: Column(
        children: [
          // ── Score header ──
          _buildScoreHeader(),
          // ── Tabs ──
          Container(
            color: _navyLight,
            child: TabBar(
              controller: _tabController,
              isScrollable: false,
              indicatorColor: _orange,
              indicatorWeight: 3,
              labelColor: _orange,
              unselectedLabelColor: _white70,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              tabs: const [
                Tab(text: 'Info'),
                Tab(text: 'Live'),
                Tab(text: 'Scorecard'),
                Tab(text: 'Squads'),
                Tab(text: 'Overs'),
              ],
            ),
          ),
          // ── Tab content ──
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _safeTab(_buildInfoTab),
                _safeTab(_buildLiveTab),
                _safeTab(_buildScorecardTab),
                _safeTab(_buildSquadsTab),
                _safeTab(_buildOversTab),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Wraps a tab builder in try-catch so a rendering error in one tab
  /// shows the error text instead of crashing the whole screen.
  Widget _safeTab(Widget Function() builder) {
    try {
      return builder();
    } catch (e, stack) {
      debugPrint('Tab render error: $e\n$stack');
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 12),
            const Text('Error rendering tab', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _white)),
            const SizedBox(height: 8),
            Text('$e', style: TextStyle(fontSize: 12, color: Colors.red.shade300)),
            const SizedBox(height: 16),
            Text('Debug info:', style: const TextStyle(fontWeight: FontWeight.w700, color: _white70)),
            Text('Match loaded: ${_match != null}', style: const TextStyle(fontSize: 12, color: _white70)),
            Text('Innings: ${_innings.length}', style: const TextStyle(fontSize: 12, color: _white70)),
            Text('BallsByInnings keys: ${_ballsByInnings.keys.toList()}', style: const TextStyle(fontSize: 12, color: _white70)),
            Text('Player names: ${_playerNames.length}', style: const TextStyle(fontSize: 12, color: _white70)),
          ],
        ),
      );
    }
  }

  // ══════════════════════════════════════════════════════════════════
  // SCORE HEADER
  // ══════════════════════════════════════════════════════════════════
  Widget _buildScoreHeader() {
    final result = _resultText();
    return Container(
      color: _navy,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Column(
            children: [
              // Back + title + share
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 22),
                    onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                      (route) => false,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${_match?['team1']?['name'] ?? 'Team 1'} vs ${_match?['team2']?['name'] ?? 'Team 2'}',
                      style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.share, color: Colors.white54, size: 20),
                    onPressed: _shareMatchResult,
                  ),
                ],
              ),
              // Result text
              if (result.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    result,
                    style: const TextStyle(color: AppColors.winGreen, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              // Score lines
              ..._innings.map((inn) => _buildHeaderScoreLine(inn)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderScoreLine(Map<String, dynamic> inn) {
    final short = _teamShort(inn['batting_team_id'] as String?);
    final runs = (inn['total_runs'] as num?)?.toInt() ?? 0;
    final wkts = (inn['total_wickets'] as num?)?.toInt() ?? 0;
    final overs = (inn['total_overs'] as num? ?? 0).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Row(
        children: [
          Text(short, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(width: 12),
          Text('$runs/$wkts', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(width: 6),
          Text('($overs)', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 14)),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // INFO TAB
  // ══════════════════════════════════════════════════════════════════
  Widget _buildInfoTab() {
    final tossWinnerId = _match?['toss_winner_id'] as String?;
    final tossDecision = _match?['toss_decision'] as String?;
    final venue = _match?['venue'] ?? _match?['city'] ?? '';
    final overs = _match?['overs'] ?? 0;

    String dateStr = '';
    final dateRaw = _match?['match_date'] ?? _match?['created_at'];
    if (dateRaw != null) {
      try {
        final dt = DateTime.parse(dateRaw as String).toLocal();
        const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        dateStr = '${days[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}';
      } catch (_) {}
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // INFO header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: _orange,
            child: const Text('INFO', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          // Info rows
          _infoRow('Match', '${_match?['team1']?['name'] ?? ''} vs ${_match?['team2']?['name'] ?? ''} • $overs Overs'),
          _infoRow('Date', dateStr.isNotEmpty ? dateStr : 'N/A'),
          if (tossWinnerId != null)
            _infoRow('Toss', '${_teamName(tossWinnerId)} won the toss and opt to ${tossDecision ?? 'bat'}'),
          _infoRow('Venue', venue.toString().isNotEmpty ? venue.toString() : 'N/A'),

          const SizedBox(height: 16),

          // Squads in Info tab
          ..._buildInfoSquads(),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _navyLight,
        border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _white70)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value, style: const TextStyle(color: _white, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildInfoSquads() {
    final widgets = <Widget>[];
    final team1Id = _match?['team1']?['id'] as String?;
    final team2Id = _match?['team2']?['id'] as String?;

    for (final teamId in [team1Id, team2Id]) {
      if (teamId == null) continue;
      final squad = _squads[teamId];
      if (squad == null || squad.isEmpty) continue;
      final teamName = _teamName(teamId);
      final names = squad.map((p) => p['full_name'] as String? ?? 'Unknown').join(', ');
      widgets.add(
        _infoRow('$teamName squad', 'Players\n$names'),
      );
    }
    return widgets;
  }

  // ══════════════════════════════════════════════════════════════════
  // LIVE TAB (Cricbuzz-style: result + bold scores + POTM)
  // ══════════════════════════════════════════════════════════════════
  Widget _buildLiveTab() {
    final mom = _manOfTheMatch();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          // Result text
          if (_innings.length >= 2)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _resultText(),
                style: const TextStyle(color: _greenAccent, fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),

          if (_innings.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('No innings data available yet', style: const TextStyle(color: _white70)),
            ),

          const SizedBox(height: 12),

          // Score lines (Cricbuzz bold style)
          ..._innings.map((inn) {
            final teamName = _teamShort(inn['batting_team_id'] as String?);
            final runs = (inn['total_runs'] as num?)?.toInt() ?? 0;
            final wkts = (inn['total_wickets'] as num?)?.toInt() ?? 0;
            final overs = (inn['total_overs'] as num? ?? 0).toStringAsFixed(1);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _white),
                  children: [
                    TextSpan(text: '$teamName  '),
                    TextSpan(text: '$runs/$wkts '),
                    TextSpan(
                      text: '($overs)',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: _white70),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 24),

          // Player of the Match
          if (mom != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'PLAYER OF THE MATCH',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _orange, letterSpacing: 0.5),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  // Avatar
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _navyLight,
                      border: Border.all(color: _orange, width: 2),
                    ),
                    child: Center(
                      child: Text(
                        (mom['name'] as String? ?? '?')[0].toUpperCase(),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: _orange),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => _openPlayerProfile(mom['id'] as String?),
                        child: Text(
                          mom['name'] as String? ?? 'Unknown',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _orange),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${(mom['runs'] as int? ?? 0) > 0 ? '${mom['runs']} runs' : ''}${(mom['runs'] as int? ?? 0) > 0 && (mom['wickets'] as int? ?? 0) > 0 ? ' & ' : ''}${(mom['wickets'] as int? ?? 0) > 0 ? '${mom['wickets']} wickets' : ''}',
                        style: const TextStyle(fontSize: 12, color: _white70),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // SCORECARD TAB (Cricbuzz-style with extras, total, FOW)
  // ══════════════════════════════════════════════════════════════════
  Widget _buildScorecardTab() {
    if (_innings.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sports_cricket, color: _white70, size: 48),
            const SizedBox(height: 12),
            Text('No scorecard data', style: const TextStyle(color: _white70, fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Innings: ${_innings.length}, Balls: ${_ballsByInnings.values.fold<int>(0, (sum, b) => sum + b.length)}',
                style: const TextStyle(color: _white70, fontSize: 12)),
          ],
        ),
      );
    }

    // Result at top
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_innings.length >= 2)
            Container(
              width: double.infinity,
              color: _navyLight,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                _resultText(),
                style: const TextStyle(color: _greenAccent, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ..._innings.asMap().entries.map((entry) {
            return _buildScorecardInnings(entry.value, entry.key);
          }),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildScorecardInnings(Map<String, dynamic> inn, int index) {
    final innId = inn['id']?.toString() ?? '';
    final balls = _ballsByInnings[innId] ?? [];
    final battingTeam = _teamName(inn['batting_team_id'] as String?);
    final runs = (inn['total_runs'] as num?)?.toInt() ?? 0;
    final wkts = (inn['total_wickets'] as num?)?.toInt() ?? 0;
    final overs = (inn['total_overs'] as num? ?? 0).toStringAsFixed(1);

    // Build batting stats
    final batStats = <String, Map<String, dynamic>>{};
    final batOrder = <String>[]; // preserve batting order
    for (final b in balls) {
      final id = b['batsman_id']?.toString();
      if (id == null || b['is_wide'] == true) continue;
      if (!batStats.containsKey(id)) {
        batOrder.add(id);
        batStats[id] = {
          'id': id,
          'name': _playerNames[id] ?? 'Unknown',
          'runs': 0,
          'balls': 0,
          'fours': 0,
          'sixes': 0,
          'dismissed': false,
          'wicket_type': null,
          'bowler_id': null,
        };
      }
      if (b['is_bye'] != true && b['is_leg_bye'] != true) {
        final bRuns = (b['runs'] as num?)?.toInt() ?? 0;
        batStats[id]!['runs'] = (batStats[id]!['runs'] as int) + bRuns;
        if (bRuns == 4) batStats[id]!['fours'] = (batStats[id]!['fours'] as int) + 1;
        if (bRuns == 6) batStats[id]!['sixes'] = (batStats[id]!['sixes'] as int) + 1;
      }
      batStats[id]!['balls'] = (batStats[id]!['balls'] as int) + 1;
      if (b['is_wicket'] == true) {
        batStats[id]!['dismissed'] = true;
        batStats[id]!['wicket_type'] = b['wicket_type'];
        batStats[id]!['bowler_id'] = b['bowler_id']?.toString();
      }
    }

    // Build bowling stats
    final bowlStats = <String, Map<String, dynamic>>{};
    final bowlOrder = <String>[];
    for (final b in balls) {
      final id = b['bowler_id']?.toString();
      if (id == null) continue;
      if (!bowlStats.containsKey(id)) {
        bowlOrder.add(id);
        bowlStats[id] = {
          'id': id,
          'name': _playerNames[id] ?? 'Unknown',
          'runs': 0,
          'balls': 0,
          'wickets': 0,
          'wides': 0,
          'noballs': 0,
          'maidens': 0,
          'overs_balls': <int, int>{}, // overNum -> legal balls for maiden calc
        };
      }
      bowlStats[id]!['runs'] = (bowlStats[id]!['runs'] as int) + ((b['runs'] as num?)?.toInt() ?? 0);
      if (b['is_wide'] != true && b['is_no_ball'] != true) {
        bowlStats[id]!['balls'] = (bowlStats[id]!['balls'] as int) + 1;
      }
      if (b['is_wicket'] == true) bowlStats[id]!['wickets'] = (bowlStats[id]!['wickets'] as int) + 1;
      if (b['is_wide'] == true) bowlStats[id]!['wides'] = (bowlStats[id]!['wides'] as int) + 1;
      if (b['is_no_ball'] == true) bowlStats[id]!['noballs'] = (bowlStats[id]!['noballs'] as int) + 1;
    }

    // Extras calculation
    int wideRuns = 0, noBallRuns = 0, byeRuns = 0, legByeRuns = 0;
    for (final b in balls) {
      final bRuns = (b['runs'] as num?)?.toInt() ?? 0;
      if (b['is_wide'] == true) wideRuns += 1 + bRuns;
      if (b['is_no_ball'] == true) noBallRuns += 1;
      if (b['is_bye'] == true) byeRuns += bRuns;
      if (b['is_leg_bye'] == true) legByeRuns += bRuns;
    }
    final totalExtras = wideRuns + noBallRuns + byeRuns + legByeRuns;

    // Fall of wickets
    final fow = <Map<String, dynamic>>[];
    int cumRuns = 0;
    int cumOvers = 0;
    int cumBalls = 0;
    for (final b in balls) {
      if (b['is_wide'] != true && b['is_no_ball'] != true) {
        cumBalls++;
        if (cumBalls >= 6) {
          cumOvers++;
          cumBalls = 0;
        }
      }
      cumRuns += (b['runs'] as num?)?.toInt() ?? 0;
      if (b['is_wide'] == true || b['is_no_ball'] == true) cumRuns += 1;
      if (b['is_wicket'] == true) {
        final batId = b['batsman_id']?.toString();
        fow.add({
          'name': _playerNames[batId ?? ''] ?? 'Unknown',
          'runs': cumRuns,
          'overs': '$cumOvers.$cumBalls',
        });
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Innings header (green bar)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: _orange,
          child: Row(
            children: [
              Expanded(
                child: Text(battingTeam, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              Text('$runs/$wkts ($overs Ov)', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
            ],
          ),
        ),

        // ── Batting table ──
        Container(
          color: _navyLight,
          child: Column(
            children: [
              // Header
              _scorecardHeader(['Batter', '', 'R', 'B', '4s', '6s', 'SR']),
              // Rows
              ...batOrder.map((id) {
                final s = batStats[id]!;
                return _buildBatsmanRow(s);
              }),
              // Extras
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08)))),
                child: Row(
                  children: [
                    const Text('Extras', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _white70)),
                    const Spacer(),
                    Text(
                      '$totalExtras (b $byeRuns, lb $legByeRuns, w $wideRuns, nb $noBallRuns)',
                      style: const TextStyle(fontSize: 12, color: _white70),
                    ),
                  ],
                ),
              ),
              // Total
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _navy,
                  border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
                ),
                child: Row(
                  children: [
                    const Text('Total', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _white)),
                    const Spacer(),
                    Text(
                      '$runs/$wkts ($overs Overs, RR: ${_calcRR(runs, overs)})',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 2),

        // ── Bowling table ──
        Container(
          color: _navyLight,
          child: Column(
            children: [
              _scorecardHeader(['Bowler', 'O', 'M', 'R', 'W', 'NB', 'WD', 'ECO']),
              ...bowlOrder.map((id) {
                final s = bowlStats[id]!;
                return _buildBowlerRow(s);
              }),
            ],
          ),
        ),

        const SizedBox(height: 2),

        // ── Fall of Wickets ──
        if (fow.isNotEmpty)
          Container(
            width: double.infinity,
            color: _navyLight,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Fall of Wickets', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _orange)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: fow.asMap().entries.map((e) {
                    final idx = e.key + 1;
                    final f = e.value;
                    return RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 12, color: _white),
                        children: [
                          TextSpan(text: '${f['runs']}/$idx ', style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: '(${f['name']}, ${f['overs']})', style: const TextStyle(color: _white70)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),
      ],
    );
  }

  String _calcRR(int runs, String oversStr) {
    try {
      final parts = oversStr.split('.');
      final o = int.parse(parts[0]);
      final b = parts.length > 1 ? int.parse(parts[1]) : 0;
      final totalBalls = o * 6 + b;
      if (totalBalls == 0) return '0.00';
      return (runs / (totalBalls / 6)).toStringAsFixed(2);
    } catch (_) {
      return '0.00';
    }
  }

  Widget _scorecardHeader(List<String> cols) {
    final isBatting = cols[0] == 'Batter';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _navy,
        border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: isBatting ? 4 : 3,
            child: Text(cols[0], style: _headerStyle),
          ),
          if (isBatting) Expanded(flex: 3, child: Text(cols[1], style: _headerStyle)),
          ...cols.skip(isBatting ? 2 : 1).map((c) => SizedBox(
                width: isBatting ? 34 : 32,
                child: Text(c, textAlign: TextAlign.center, style: _headerStyle),
              )),
        ],
      ),
    );
  }

  TextStyle get _headerStyle =>
      const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _white70);

  Widget _buildBatsmanRow(Map<String, dynamic> s) {
    final name = s['name'] as String;
    final playerId = s['id'] as String?;
    final runsVal = s['runs'] as int;
    final ballsVal = s['balls'] as int;
    final fours = s['fours'] as int;
    final sixes = s['sixes'] as int;
    final dismissed = s['dismissed'] as bool;
    final sr = ballsVal > 0 ? (runsVal / ballsVal * 100).toStringAsFixed(2) : '0.00';

    // Dismissal text
    String dismissalText = dismissed ? '' : 'not out';
    if (dismissed) {
      final wType = s['wicket_type'] as String?;
      final bowlerId = s['bowler_id'] as String?;
      final bowlerName = bowlerId != null ? (_playerNames[bowlerId] ?? '') : '';
      if (wType == 'bowled') {
        dismissalText = 'b $bowlerName';
      } else if (wType == 'caught') {
        dismissalText = 'c & b $bowlerName';
      } else if (wType == 'lbw') {
        dismissalText = 'lbw b $bowlerName';
      } else if (wType == 'run_out') {
        dismissalText = 'run out';
      } else if (wType == 'stumped') {
        dismissalText = 'st b $bowlerName';
      } else if (wType == 'hit_wicket') {
        dismissalText = 'hit wicket b $bowlerName';
      } else {
        dismissalText = wType ?? 'out';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08)))),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _openPlayerProfile(playerId),
                  child: Text(name,
                      style: const TextStyle(color: _orange, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 2),
                Text(
                  dismissalText,
                  style: TextStyle(fontSize: 11, color: dismissed ? _white70 : _greenAccent, fontWeight: dismissed ? FontWeight.w400 : FontWeight.w600),
                ),
              ],
            ),
          ),
          Expanded(flex: 3, child: const SizedBox()),
          _scCell('$runsVal', bold: true),
          _scCell('$ballsVal'),
          _scCell('$fours'),
          _scCell('$sixes'),
          _scCell(sr),
        ],
      ),
    );
  }

  Widget _buildBowlerRow(Map<String, dynamic> s) {
    final name = s['name'] as String;
    final playerId = s['id'] as String?;
    final legalBalls = s['balls'] as int;
    final oversStr = '${legalBalls ~/ 6}.${legalBalls % 6}';
    final runsVal = s['runs'] as int;
    final wickets = s['wickets'] as int;
    final wides = s['wides'] as int;
    final noballs = s['noballs'] as int;
    final eco = legalBalls > 0 ? (runsVal / (legalBalls / 6)).toStringAsFixed(2) : '0.00';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08)))),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: GestureDetector(
              onTap: () => _openPlayerProfile(playerId),
              child: Text(name, style: const TextStyle(color: _orange, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ),
          _scCell32(oversStr),
          _scCell32('0'), // Maidens placeholder
          _scCell32('$runsVal'),
          _scCell32('$wickets', bold: true),
          _scCell32('$noballs'),
          _scCell32('$wides'),
          _scCell32(eco),
        ],
      ),
    );
  }

  Widget _scCell(String val, {bool bold = false}) {
    return SizedBox(
      width: 34,
      child: Text(val,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: bold ? _white : _white70)),
    );
  }

  Widget _scCell32(String val, {bool bold = false}) {
    return SizedBox(
      width: 32,
      child: Text(val,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: bold ? _white : _white70)),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // SQUADS TAB (Side-by-side Playing XI like Cricbuzz)
  // ══════════════════════════════════════════════════════════════════
  Widget _buildSquadsTab() {
    final team1Id = _match?['team1']?['id'] as String?;
    final team2Id = _match?['team2']?['id'] as String?;
    final team1Short = _teamShort(team1Id);
    final team2Short = _teamShort(team2Id);
    final squad1 = team1Id != null ? (_squads[team1Id] ?? []) : <Map<String, dynamic>>[];
    final squad2 = team2Id != null ? (_squads[team2Id] ?? []) : <Map<String, dynamic>>[];

    if (squad1.isEmpty && squad2.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.group_outlined, color: _white70, size: 56),
            const SizedBox(height: 12),
            Text('No squad data available', style: const TextStyle(color: _white70, fontSize: 15, fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }

    final maxLen = squad1.length > squad2.length ? squad1.length : squad2.length;

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 8),
          // Team header row
          Container(
            color: _navyLight,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Team 1
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: _orange.withOpacity(0.15)),
                  child: Center(child: Text(team1Short, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _orange))),
                ),
                const SizedBox(width: 8),
                Text(team1Short, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _orange)),
                const Spacer(),
                Text(team2Short, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _gold)),
                const SizedBox(width: 8),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: _gold.withOpacity(0.15)),
                  child: Center(child: Text(team2Short, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _gold))),
                ),
              ],
            ),
          ),

          // "Playing XI" header
          Container(
            width: double.infinity,
            color: _navyLight,
            padding: const EdgeInsets.only(bottom: 12),
            child: const Center(child: Text('Playing XI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _white))),
          ),

          // Player rows side by side
          ...List.generate(maxLen, (i) {
            final p1 = i < squad1.length ? squad1[i] : null;
            final p2 = i < squad2.length ? squad2[i] : null;
            return _buildSquadRow(p1, p2, i);
          }),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSquadRow(Map<String, dynamic>? p1, Map<String, dynamic>? p2, int index) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: _navyLight,
        border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08))),
      ),
      child: Row(
        children: [
          // Left player
          Expanded(
            child: p1 != null
                ? _squadPlayerTile(p1, isLeft: true)
                : const SizedBox(),
          ),
          // Divider
          Container(width: 1, height: 50, color: Colors.white.withOpacity(0.15)),
          // Right player
          Expanded(
            child: p2 != null
                ? _squadPlayerTile(p2, isLeft: false)
                : const SizedBox(),
          ),
        ],
      ),
    );
  }

  Widget _squadPlayerTile(Map<String, dynamic> player, {required bool isLeft}) {
    final name = player['full_name'] as String? ?? 'Unknown';
    final playerId = player['id'] as String?;

    return GestureDetector(
      onTap: () => _openPlayerProfile(playerId),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisAlignment: isLeft ? MainAxisAlignment.start : MainAxisAlignment.end,
          children: [
            if (isLeft) ...[
              _playerAvatar(name),
              const SizedBox(width: 10),
              Flexible(
                child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _white),
                    overflow: TextOverflow.ellipsis),
              ),
            ] else ...[
              Flexible(
                child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _white),
                    overflow: TextOverflow.ellipsis, textAlign: TextAlign.right),
              ),
              const SizedBox(width: 10),
              _playerAvatar(name),
            ],
          ],
        ),
      ),
    );
  }

  Widget _playerAvatar(String name) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _navy, border: Border.all(color: _orange.withOpacity(0.4))),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _orange),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // OVERS TAB (Cricbuzz-style: latest over first, bowler → batsman)
  // ══════════════════════════════════════════════════════════════════
  Widget _buildOversTab() {
    if (_innings.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sports, color: _white70, size: 48),
            const SizedBox(height: 12),
            Text('No overs data', style: const TextStyle(color: _white70, fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('Innings count: ${_innings.length}', style: const TextStyle(color: _white70, fontSize: 11)),
          ],
        ),
      );
    }

    // Check if any innings has ball data
    final totalBalls = _innings.fold<int>(0, (sum, inn) {
      final innId = inn['id']?.toString() ?? '';
      return sum + (_ballsByInnings[innId]?.length ?? 0);
    });

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Result
          if (_innings.length >= 2)
            Container(
              width: double.infinity,
              color: _navyLight,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(_resultText(), style: const TextStyle(color: _greenAccent, fontSize: 13, fontWeight: FontWeight.w600)),
            ),

          // If no ball data at all, show a message
          if (totalBalls == 0)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('No ball-by-ball data found', style: TextStyle(color: _white70, fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text('Innings: ${_innings.length}', style: const TextStyle(color: _white70, fontSize: 12)),
                  Text('BallsByInnings keys: ${_ballsByInnings.keys.toList()}', style: const TextStyle(color: _white70, fontSize: 11)),
                  ..._innings.map((inn) {
                    final innId = inn['id']?.toString() ?? 'null';
                    final ballCount = _ballsByInnings[innId]?.length ?? 0;
                    return Text('Innings $innId → $ballCount balls', style: const TextStyle(color: _white70, fontSize: 11));
                  }),
                ],
              ),
            ),

          // Build overs for each innings (2nd innings first for recent-first view)
          ..._innings.reversed.map((inn) => _buildOversForInnings(inn)),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildOversForInnings(Map<String, dynamic> inn) {
    final innId = inn['id']?.toString() ?? '';
    final balls = _ballsByInnings[innId] ?? [];
    final battingTeam = _teamShort(inn['batting_team_id'] as String?);
    if (balls.isEmpty) return const SizedBox.shrink();

    // Group balls by over
    final overs = <int, List<Map<String, dynamic>>>{};
    for (final b in balls) {
      final overNum = (b['over_number'] as num?)?.toInt() ?? 0;
      overs.putIfAbsent(overNum, () => []).add(b);
    }

    final sortedOvers = overs.keys.toList()..sort((a, b) => b.compareTo(a)); // reverse

    // Calculate cumulative score at end of each over
    int cumScore = 0;
    int cumWickets = 0;
    final overCumScores = <int, String>{};
    for (final overNum in overs.keys.toList()..sort()) {
      for (final b in overs[overNum]!) {
        cumScore += (b['runs'] as num?)?.toInt() ?? 0;
        if (b['is_wide'] == true || b['is_no_ball'] == true) cumScore += 1;
        if (b['is_wicket'] == true) cumWickets++;
      }
      overCumScores[overNum] = '$cumScore-$cumWickets';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sortedOvers.map((overNum) {
        final overBalls = overs[overNum]!;
        int overRuns = 0;
        for (final b in overBalls) {
          overRuns += (b['runs'] as num?)?.toInt() ?? 0;
          if (b['is_wide'] == true || b['is_no_ball'] == true) overRuns += 1;
        }

        // Get bowler and batsmen names
        final bowlerIds = overBalls.map((b) => b['bowler_id']?.toString()).where((id) => id != null).toSet();
        final batsmanIds = overBalls.map((b) => b['batsman_id']?.toString()).where((id) => id != null).toSet();
        final bowlerNames = bowlerIds.map((id) => _playerNames[id!] ?? 'Unknown').join(', ');
        final batsmanNames = batsmanIds.map((id) => _playerNames[id!] ?? 'Unknown').join(' & ');

        return Container(
          color: _navyLight,
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Over header
              Row(
                children: [
                  Text(
                    'Over $overNum',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _white),
                  ),
                  Text(
                    ' - $overRuns runs',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _white70),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // Bowler to Batsman
              Text(
                '$bowlerNames to $batsmanNames',
                style: const TextStyle(fontSize: 12, color: _white70),
              ),
              const SizedBox(height: 4),
              // Team score after this over
              Text(
                '$battingTeam\n${overCumScores[overNum] ?? ''}',
                style: const TextStyle(fontSize: 11, color: _orange, height: 1.3),
              ),
              const SizedBox(height: 10),
              // Ball chips
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: overBalls.map((b) => _overBallChip(b)).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _overBallChip(Map<String, dynamic> ball) {
    final runs = (ball['runs'] as num?)?.toInt() ?? 0;
    final isWicket = ball['is_wicket'] == true;
    final isWide = ball['is_wide'] == true;
    final isNoBall = ball['is_no_ball'] == true;

    String label;
    Color bgColor;
    Color textColor = Colors.white;

    if (isWicket) {
      label = isWide ? 'W${runs}' : 'W${runs > 0 ? runs : ''}';
      bgColor = AppColors.ballHistoryWicket;
    } else if (runs == 6) {
      label = '6';
      bgColor = AppColors.ballHistorySix;
    } else if (runs == 4) {
      label = '4';
      bgColor = AppColors.ballHistoryFour;
    } else if (isWide) {
      label = 'Wd';
      bgColor = AppColors.ballHistoryExtras;
    } else if (isNoBall) {
      label = 'Nb';
      bgColor = AppColors.ballHistoryExtras;
    } else if (runs == 0) {
      label = '0';
      bgColor = Colors.grey.shade700;
    } else {
      label = '$runs';
      bgColor = AppColors.ballHistoryOther;
    }

    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: bgColor,
      ),
      child: Center(
        child: Text(label, style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.w800)),
      ),
    );
  }
}
