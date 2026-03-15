import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../main.dart';
import '../../services/county_service.dart';
import '../../services/scoring_service.dart';
import '../scoring/toss_screen.dart';

class CountyHubScreen extends StatefulWidget {
  const CountyHubScreen({super.key});

  @override
  State<CountyHubScreen> createState() => _CountyHubScreenState();
}

class _CountyHubScreenState extends State<CountyHubScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _service = CountyService();
  late TabController _tab;

  Map<String, dynamic>? _myProfile;
  List<Map<String, dynamic>> _leaderboard = [];
  List<Map<String, dynamic>> _myMatches = [];
  bool _isLoading = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tab.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh data when app comes back to foreground
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load() async {
    // Only show full-screen spinner on initial load
    final isInitial = _myProfile == null && _leaderboard.isEmpty;
    if (isInitial) setState(() => _isLoading = true);
    try {
      _myProfile = await _service.getMyProfile();
      _leaderboard = await _service.getLeaderboard();
      if (_myProfile != null) {
        _myMatches = await _service.getMyMatches(_myProfile!['id']);
      }
      // Check admin status
      final uid = supabase.auth.currentUser?.id;
      if (uid != null) {
        final res = await supabase
            .from('profiles')
            .select('is_admin')
            .eq('id', uid)
            .maybeSingle();
        _isAdmin = res?['is_admin'] == true;
      }
    } catch (e) {
      debugPrint('County load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Registration ─────────────────────────────────────────────────────
  Future<void> _showRegistration() async {
    final ctrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navyCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 12),
            Text(
              'Join County Cricket',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              'Register to compete 1v1 and earn ranking points.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                color: AppColors.scaffoldBg,
              ),
              child: TextField(
                controller: ctrl,
                style: TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Your display name',
                  hintStyle:
                      TextStyle(color: AppColors.textHint),
                  prefixIcon:
                      Icon(Icons.person_outline, color: AppColors.textHint),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () async {
                  final name = ctrl.text.trim();
                  if (name.isEmpty) return;
                  try {
                    await _service.register(name);
                    if (mounted) Navigator.pop(context);
                    await _load();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(e.toString()),
                            backgroundColor: AppColors.error),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text(
                  'Register — Start Earning Points',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Challenge flow ───────────────────────────────────────────────────
  Future<void> _openChallenge() async {
    if (_myProfile == null) {
      await _showRegistration();
      return;
    }
    final players = await _service.getAllPlayers();
    if (!mounted) return;
    if (players.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No other county players yet!'),
        backgroundColor: AppColors.warning,
      ));
      return;
    }

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: AppColors.navyCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ChallengeSheet(
        myProfile: _myProfile!,
        players: players,
        countyService: _service,
      ),
    );

    // Navigate to TossScreen after bottom sheet closes with result
    if (result != null && mounted) {
      final matchId = result['matchId'] as String;
      final player1Name = result['player1Name'] as String;
      final player2Name = result['player2Name'] as String;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TossScreen(
            matchId: matchId,
            player1Name: player1Name,
            player2Name: player2Name,
          ),
        ),
      );
      await _load();
    }
  }

  // ── Build ────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      floatingActionButton: null,
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : _myProfile == null
              ? _buildNotRegistered()
              : Column(
                  children: [
                    // My stats header
                    _buildStatsHeader(),
                    // Tab bar
                    Container(
                      color: AppColors.cardBg,
                      child: TabBar(
                        controller: _tab,
                        indicatorColor: AppColors.primary,
                        labelColor: AppColors.primary,
                        unselectedLabelColor: AppColors.textHint,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12),
                        tabs: const [
                          Tab(text: 'MY STATS'),
                          Tab(text: 'LEADERBOARD'),
                          Tab(text: 'HISTORY'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tab,
                        children: [
                          RefreshIndicator(
                            onRefresh: _load,
                            color: AppColors.primary,
                            child: _buildMyStats(),
                          ),
                          RefreshIndicator(
                            onRefresh: _load,
                            color: AppColors.primary,
                            child: _buildLeaderboard(),
                          ),
                          RefreshIndicator(
                            onRefresh: _load,
                            color: AppColors.primary,
                            child: _buildHistory(),
                          ),
                        ],
                      ),
                    ),
                    // Challenge FAB area
                    Container(
                      padding: const EdgeInsets.all(16),
                      color: AppColors.scaffoldBg,
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _openChallenge,
                          icon: const Text('⚔️', style: TextStyle(fontSize: 18)),
                          label: const Text(
                            'Challenge a Player',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildNotRegistered() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.1),
              ),
              child: const Center(
                  child: Text('🏆', style: TextStyle(fontSize: 48))),
            ),
            const SizedBox(height: 24),
            Text(
              'County Cricket',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              '1v1 competitive cricket.\nEarn ranking points. Climb the leaderboard.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.textSecondary, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 32),
            _buildFeatureRow(
                '🎯', 'Challenge any registered player 1v1'),
            const SizedBox(height: 12),
            _buildFeatureRow('📈', 'Start at 0 pts, earn 10 per win'),
            const SizedBox(height: 12),
            _buildFeatureRow('⚡', 'Custom rules — overs & lives'),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _showRegistration,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text(
                  'Register as County Player',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(String emoji, String text) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style:
                TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsHeader() {
    final p = _myProfile!;
    final rank = _leaderboard.indexWhere((e) => e['id'] == p['id']) + 1;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.25),
            ),
            child: Center(
              child: Text(
                (p['display_name'] as String? ?? '?')[0].toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p['display_name'] ?? 'County Player',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
                Text(
                  'Rank #$rank',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8), fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.white.withValues(alpha: 0.25),
            ),
            child: Column(
              children: [
                Text(
                  '${p['points']}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900),
                ),
                Text(
                  'POINTS',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyStats() {
    final p = _myProfile!;
    final played = p['matches_played'] ?? 0;
    final wins = p['wins'] ?? 0;
    final losses = p['losses'] ?? 0;
    final wr =
        played > 0 ? (wins / played * 100).toStringAsFixed(0) : '0';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              _buildStatCard('Played', '$played', AppColors.textSecondary),
              const SizedBox(width: 12),
              _buildStatCard('Won', '$wins', AppColors.primary),
              const SizedBox(width: 12),
              _buildStatCard('Lost', '$losses', AppColors.error),
              const SizedBox(width: 12),
              _buildStatCard('Win %', '$wr%', AppColors.warning),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.1),
                  AppColors.cardBg,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(children: [
                  const Text('🏆',
                      style: TextStyle(fontSize: 28)),
                  const SizedBox(height: 4),
                  Text(
                    '${p['points']}',
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w900),
                  ),
                  Text('Total Points',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 11)),
                ]),
                Container(
                    width: 1, height: 60, color: AppColors.border),
                Column(children: [
                  const Text('⚔️',
                      style: TextStyle(fontSize: 28)),
                  const SizedBox(height: 4),
                  Text(
                    '$played',
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w900),
                  ),
                  Text('Battles',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 11)),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withValues(alpha: 0.1),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    color: AppColors.textHint, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaderboard() {
    if (_leaderboard.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 100),
          Center(
              child: Text('No players yet',
                  style: TextStyle(color: AppColors.textHint))),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _leaderboard.length,
      itemBuilder: (_, i) {
        final p = _leaderboard[i];
        final isMe = p['id'] == _myProfile?['id'];
        final rank = i + 1;
        Color rankColor = AppColors.textSecondary;
        String rankLabel = '#$rank';
        if (rank == 1) {
          rankColor = AppColors.tournament;
          rankLabel = '🥇';
        }
        if (rank == 2) rankLabel = '🥈';
        if (rank == 3) rankLabel = '🥉';

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isMe
                ? AppColors.primary.withValues(alpha: 0.08)
                : AppColors.cardBg,
            border: Border.all(
              color: isMe
                  ? AppColors.primary.withValues(alpha: 0.3)
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                child: Text(
                  rankLabel,
                  style: TextStyle(
                      color: rankColor,
                      fontWeight: FontWeight.w800,
                      fontSize: rank <= 3 ? 18 : 13),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isMe
                      ? AppColors.primary.withValues(alpha: 0.2)
                      : AppColors.scaffoldBg,
                ),
                child: Center(
                  child: Text(
                    (p['display_name'] as String? ?? '?')[0].toUpperCase(),
                    style: TextStyle(
                        color: isMe
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w900,
                        fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p['display_name'] ?? 'Unknown'}${isMe ? ' (You)' : ''}',
                      style: TextStyle(
                          color:
                              isMe ? AppColors.primary : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14),
                    ),
                    Text(
                      '${p['wins']}W  ${p['losses']}L  ${p['matches_played']} played',
                      style: TextStyle(
                          color: AppColors.textHint, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(
                '${p['points']} pts',
                style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 16),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistory() {
    if (_myMatches.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 100),
          const Center(child: Text('⚔️', style: TextStyle(fontSize: 48))),
          const SizedBox(height: 16),
          Center(
              child: Text('No matches yet',
                  style: TextStyle(color: AppColors.textHint, fontSize: 15))),
          const SizedBox(height: 8),
          Center(
              child: Text('Challenge a player to get started!',
                  style: TextStyle(color: AppColors.textHint, fontSize: 12))),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _myMatches.length,
      itemBuilder: (_, i) {
        final m = _myMatches[i];
        final isChallenger = m['challenger_id'] == _myProfile!['id'];
        final myRuns =
            isChallenger ? m['innings1_runs'] : m['innings2_runs'];
        final oppRuns =
            isChallenger ? m['innings2_runs'] : m['innings1_runs'];
        final status = m['status'];
        final winnerId = m['winner_id'];
        final iWon = winnerId == _myProfile!['id'];
        final isDraw = status == 'completed' && winnerId == null;

        Color resultColor = AppColors.textHint;
        String resultLabel = status == 'live' ? '🔴 LIVE' : '—';
        if (status == 'completed') {
          if (isDraw) {
            resultLabel = 'DRAW';
          } else {
            resultLabel = iWon ? '✅ WON' : '❌ LOST';
            resultColor =
                iWon ? AppColors.primary : AppColors.error;
          }
        }

        final maxBalls = m['max_balls'] ?? 6;
        final overs = maxBalls ~/ 6;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.cardBg,
            border:
                Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'County Match',
                      style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'My: $myRuns  |  Opp: $oppRuns',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    Text(
                      '$overs over${overs != 1 ? 's' : ''}',
                      style: TextStyle(
                          color: AppColors.textHint, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(resultLabel,
                  style: TextStyle(
                      color: resultColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 13)),
            ],
          ),
        );
      },
    );
  }
}

// ── Challenge Sheet (select opponent + set rules) ────────────────────────────
class _ChallengeSheet extends StatefulWidget {
  final Map<String, dynamic> myProfile;
  final List<Map<String, dynamic>> players;
  final CountyService countyService;

  const _ChallengeSheet({
    required this.myProfile,
    required this.players,
    required this.countyService,
  });

  @override
  State<_ChallengeSheet> createState() => _ChallengeSheetState();
}

class _ChallengeSheetState extends State<_ChallengeSheet> {
  Map<String, dynamic>? _selectedOpponent;
  bool _isLoading = false;
  String _searchQuery = '';

  final _searchCtrl = TextEditingController();
  final _oversCtrl = TextEditingController(text: '3');
  final _livesCtrl = TextEditingController(text: '1');

  @override
  void dispose() {
    _searchCtrl.dispose();
    _oversCtrl.dispose();
    _livesCtrl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_selectedOpponent == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Select an opponent first'),
        backgroundColor: AppColors.warning,
      ));
      return;
    }

    final overs = int.tryParse(_oversCtrl.text.trim());
    final lives = int.tryParse(_livesCtrl.text.trim());

    if (overs == null || overs < 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Enter a valid number of overs'),
        backgroundColor: AppColors.warning,
      ));
      return;
    }
    if (lives == null || lives < 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Enter a valid number of lives'),
        backgroundColor: AppColors.warning,
      ));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final scoringService = ScoringService();

      // Get player names
      final myName = widget.myProfile['display_name'] as String? ?? 'Player 1';
      final oppName = _selectedOpponent!['display_name'] as String? ?? 'Player 2';

      debugPrint('[County] Linking county match...');
      // 1. Create county_matches record first
      final countyMatchData = await widget.countyService.linkMatch(
        challengerId: widget.myProfile['id'] as String,
        opponentId: _selectedOpponent!['id'] as String,
        maxBalls: overs * 6,
        maxLives: lives,
      );
      final countyMatchId = countyMatchData['id'] as String;
      debugPrint('[County] County match linked: $countyMatchId');

      debugPrint('[County] Creating match: overs=$overs, lives=$lives');
      // 2. Create match without teams — use player names + county_match_id
      final matchData = await scoringService.createMatch(
        overs: overs,
        matchType: 'county',
        maxLives: lives,
        player1Name: myName,
        player2Name: oppName,
        countyMatchId: countyMatchId,
      );
      debugPrint('[County] Match created: ${matchData['id']}');

      // 3. Return result to close bottom sheet and navigate to TossScreen
      final matchId = matchData['id'] as String;
      if (mounted) {
        Navigator.pop(context, {
          'matchId': matchId,
          'player1Name': myName,
          'player2Name': oppName,
        });
      }
    } catch (e, stackTrace) {
      debugPrint('[County] ERROR: $e');
      debugPrint('[County] Stack: $stackTrace');
      if (mounted) {
        // Show error as a dialog so it's visible above the bottom sheet
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Error'),
            content: Text(e.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, ctrl) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ListView(
          controller: ctrl,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '⚔️  Setup Challenge',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 20),

            // ── Select opponent ──
            _sectionLabel('SELECT OPPONENT'),
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                color: AppColors.scaffoldBg,
              ),
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(
                    color: AppColors.textPrimary, fontSize: 14),
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Search opponent...',
                  hintStyle: const TextStyle(color: AppColors.textHint),
                  prefixIcon: const Icon(Icons.search,
                      color: AppColors.textHint, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                          child: const Icon(Icons.clear,
                              color: AppColors.textHint, size: 18),
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                ),
              ),
            ),
            ...widget.players.where((p) {
              if (_searchQuery.isEmpty) return true;
              final name =
                  (p['display_name'] as String? ?? '').toLowerCase();
              return name.contains(_searchQuery.toLowerCase());
            }).map((p) {
              final isSelected = _selectedOpponent?['id'] == p['id'];
              return GestureDetector(
                onTap: () => setState(() => _selectedOpponent = p),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : AppColors.scaffoldBg,
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary.withValues(alpha: 0.5)
                          : AppColors.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.2)
                              : AppColors.borderLight,
                        ),
                        child: Center(
                          child: Text(
                            (p['display_name'] as String? ?? '?')[0]
                                .toUpperCase(),
                            style: TextStyle(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w900,
                                fontSize: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          p['display_name'] ?? 'Unknown',
                          style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${p['points']} pts',
                        style: TextStyle(
                            color: AppColors.primary, fontSize: 12),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.check_circle,
                            color: AppColors.primary, size: 18),
                      ],
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 20),

            // ── Overs (text field) ──
            _sectionLabel('NUMBER OF OVERS PER INNINGS'),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                color: AppColors.scaffoldBg,
              ),
              child: TextField(
                controller: _oversCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'e.g. 5',
                  hintStyle:
                      TextStyle(color: AppColors.textHint),
                  prefixIcon: Icon(Icons.sports_cricket,
                      color: AppColors.textHint, size: 20),
                  suffixText: 'overs',
                  suffixStyle: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 16),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // ── Lives (text field) ──
            _sectionLabel('LIVES (HOW MANY TIMES CAN BATSMAN GET OUT)'),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                color: AppColors.scaffoldBg,
              ),
              child: TextField(
                controller: _livesCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'e.g. 3',
                  hintStyle:
                      TextStyle(color: AppColors.textHint),
                  prefixIcon: const Icon(Icons.favorite,
                      color: Colors.red, size: 20),
                  suffixText: 'lives',
                  suffixStyle: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 16),
                ),
              ),
            ),

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _start,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text(
                        'Start Match',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15),
                      ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textHint,
          letterSpacing: 1.5,
        ),
      );
}
