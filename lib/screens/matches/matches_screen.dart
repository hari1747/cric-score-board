import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../main.dart';
import '../../services/umpire_service.dart';
import '../scoring/scoring_setup_screen.dart';
import '../umpire/umpire_hub_screen.dart';
import 'match_result_screen.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  /// Increment from anywhere to trigger a refresh of the matches list.
  static final refreshNotifier = ValueNotifier<int>(0);

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  final _umpireService = UmpireService();
  bool _isAdmin = false;
  int _refreshKey = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAdminStatus();
    WidgetsBinding.instance.addObserver(this);
    _tabController.addListener(_onTabChanged);
    MatchesScreen.refreshNotifier.addListener(_onExternalRefresh);
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      setState(() => _refreshKey++);
    }
  }

  void _onExternalRefresh() {
    if (mounted) setState(() => _refreshKey++);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _refreshKey++);
    }
  }

  Future<void> _loadAdminStatus() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;
      final res = await supabase
          .from('profiles')
          .select('is_admin')
          .eq('id', userId)
          .maybeSingle();
      if (mounted) {
        setState(() => _isAdmin = res?['is_admin'] == true);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    MatchesScreen.refreshNotifier.removeListener(_onExternalRefresh);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  /// Returns the set of team IDs the current user belongs to
  /// (either as creator or as a player in team_players).
  Future<Set<String>> _getUserTeamIds(String userId) async {
    final createdRes = await supabase
        .from('teams')
        .select('id')
        .eq('created_by', userId);
    final memberRes = await supabase
        .from('team_players')
        .select('team_id')
        .eq('user_id', userId);

    final ids = <String>{};
    for (final r in (createdRes as List)) {
      ids.add(r['id'] as String);
    }
    for (final r in (memberRes as List)) {
      ids.add(r['team_id'] as String);
    }
    return ids;
  }

  /// Checks if match involves any of the user's teams, or the user is the
  /// creator/scorer (or is a county match created by user).
  bool _isUserMatch(Map<String, dynamic> match, Set<String> userTeamIds) {
    final currentUserId = supabase.auth.currentUser?.id;

    // Always show matches the user created or is scoring
    if (match['created_by'] == currentUserId) return true;
    if (match['scorer_id'] == currentUserId) return true;

    // County matches have no team IDs — already covered by created_by above
    if (match['match_type'] == 'county') return false;

    final t1 = match['team1_id'] as String?;
    final t2 = match['team2_id'] as String?;
    return (t1 != null && userTeamIds.contains(t1)) ||
        (t2 != null && userTeamIds.contains(t2));
  }

  Future<List<Map<String, dynamic>>> _fetchMatches(String status) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];

    try {
      if (status == 'live') {
        final userTeamIds = await _getUserTeamIds(userId);

        // LIVE tab: only matches involving user's teams
        final liveMatches = await supabase
            .from('matches')
            .select(
                '*, team1:team1_id(name, city), team2:team2_id(name, city)')
            .eq('status', 'live')
            .order('created_at', ascending: false);

        final allLive = (liveMatches as List).cast<Map<String, dynamic>>();

        return allLive.where((m) => _isUserMatch(m, userTeamIds)).toList();
      } else if (status == 'completed') {
        // COMPLETED tab: only show matches involving the current user's teams
        final userTeamIds = await _getUserTeamIds(userId);

        final response = await supabase
            .from('matches')
            .select(
                '*, team1:team1_id(name, city), team2:team2_id(name, city)')
            .eq('status', 'completed')
            .order('created_at', ascending: false);

        final allCompleted = (response as List).cast<Map<String, dynamic>>();
        return allCompleted.where((m) => _isUserMatch(m, userTeamIds)).toList();
      } else {
        // UPCOMING tab: only show matches involving the current user's teams
        final userTeamIds = await _getUserTeamIds(userId);

        final response = await supabase
            .from('matches')
            .select(
                '*, team1:team1_id(name, city), team2:team2_id(name, city)')
            .eq('status', status)
            .order('created_at', ascending: false);

        final allMatches = (response as List).cast<Map<String, dynamic>>();
        return allMatches.where((m) => _isUserMatch(m, userTeamIds)).toList();
      }
    } catch (e) {
      return [];
    }
  }

  Future<void> _deleteMatch(String matchId) async {
    // Step 1: Confirmation dialog — waits for user choice
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text(
          'Delete Match',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete this match? This cannot be undone.',
          style: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Delete',
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // Step 2: Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        backgroundColor: AppColors.navyCard,
        content: SizedBox(
          height: 56,
          child: Row(
            children: [
              CircularProgressIndicator(
                  color: AppColors.primary, strokeWidth: 2),
              SizedBox(width: 16),
              Text('Deleting match…',
                  style: TextStyle(color: AppColors.textPrimary)),
            ],
          ),
        ),
      ),
    );

    // Step 3: Delete via SECURITY DEFINER RPC (bypasses RLS for admin)
    try {
      await supabase
          .rpc('delete_match', params: {'match_id_param': matchId});

      if (mounted) {
        Navigator.pop(context); // close loading dialog
        setState(() => _refreshKey++); // force list to re-fetch
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Match deleted successfully'),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // close loading dialog
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.navyCard,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            title: const Text('Delete Failed',
                style: TextStyle(
                    color: Colors.red, fontWeight: FontWeight.w800)),
            content: Text(
              e.toString().contains('not authorized') ||
                      e.toString().contains('Not authorized')
                  ? 'You are not authorized to delete this match.\n\nMake sure the delete_match SQL function has been created in Supabase.'
                  : 'Could not delete match.\n\nMake sure the delete_match function exists in Supabase.\n\nError: ${e.toString()}',
              style: TextStyle(
                  color: AppColors.textSecondary.withValues(alpha: 0.8),
                  height: 1.5),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
                child: const Text('OK',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
      }
    }
  }

  void _showBookUmpireSheet(String matchId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _UmpireBookingSheet(
        matchId: matchId,
        service: _umpireService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Umpires quick-access banner ──
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const UmpireHubScreen()),
          ),
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: AppColors.primary.withValues(alpha: 0.1),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Text('👨‍⚖️', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Find & Book an Umpire',
                        style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13),
                      ),
                      Text(
                        'Browse registered umpires for your match',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios,
                    color: AppColors.primary, size: 14),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Tab bar
        Container(
          color: AppColors.appBarBg,
          child: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.primary,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textHint,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            tabs: const [
              Tab(text: 'LIVE'),
              Tab(text: 'UPCOMING'),
              Tab(text: 'COMPLETED'),
            ],
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildMatchList('live'),
              _buildMatchList('upcoming'),
              _buildMatchList('completed'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMatchList(String status) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async => setState(() => _refreshKey++),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        key: ValueKey('$status-$_refreshKey'),
        future: _fetchMatches(status),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                  color: AppColors.primary),
            );
          }

          final matches = snapshot.data ?? [];

          if (matches.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    status == 'live'
                        ? '🏏'
                        : status == 'upcoming'
                            ? '📅'
                            : '🏆',
                    style: const TextStyle(fontSize: 48),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No $status matches',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    status == 'upcoming'
                        ? 'Schedule a match using the\nNew Match button above!'
                        : 'No matches here yet',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: matches.length,
            itemBuilder: (_, index) =>
                _buildMatchCard(matches[index]),
          );
        },
      ),
    );
  }

  Widget _buildMatchCard(Map<String, dynamic> match) {
    final team1 = match['team1'] ?? (match['player1_name'] != null ? {'name': match['player1_name']} : null);
    final team2 = match['team2'] ?? (match['player2_name'] != null ? {'name': match['player2_name']} : null);
    final status = match['status'] ?? 'upcoming';
    final overs = match['overs'] ?? 20;
    final venue = match['venue'];
    final matchDate = match['match_date'];
    final currentUserId = supabase.auth.currentUser?.id;
    final isCreator = match['created_by'] == currentUserId;
    // Scorer is scorer_id if set, otherwise created_by
    final scorerId =
        (match['scorer_id'] as String?) ?? (match['created_by'] as String?);
    final isScorer = scorerId == currentUserId;

    Color statusColor = AppColors.upcoming;
    if (status == 'live') statusColor = AppColors.live;
    if (status == 'completed') statusColor = AppColors.completed;

    String dateStr = '';
    if (matchDate != null) {
      try {
        final dt = DateTime.parse(matchDate).toLocal();
        dateStr =
            '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.primary,
        border: Border.all(color: AppColors.primaryDark.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          // Status bar
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16)),
              color: AppColors.primaryDark.withValues(alpha: 0.3),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: statusColor == AppColors.upcoming
                        ? Colors.white
                        : statusColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    color: statusColor == AppColors.upcoming
                        ? Colors.white
                        : statusColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 1,
                  ),
                ),
                const Spacer(),
                Text(
                  '$overs overs',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          // Teams
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(child: _buildTeamInfo(team1)),
                Column(
                  children: [
                    Text(
                      'VS',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    if (dateStr.isNotEmpty)
                      Text(
                        dateStr,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: _buildTeamInfo(team2, rightAlign: true),
                ),
              ],
            ),
          ),

          // Venue
          if (venue != null)
            Padding(
              padding: const EdgeInsets.only(
                  left: 16, right: 16, bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined,
                      color: Colors.white.withValues(alpha: 0.7), size: 14),
                  const SizedBox(width: 4),
                  Text(
                    venue,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

          // Action buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                // Score / Watch button
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (status == 'completed') {
                        // Completed → dedicated result screen
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MatchResultScreen(
                                matchId: match['id']),
                          ),
                        );
                      } else {
                        // Live / upcoming → scoring setup
                        // Pass isWatchOnly if not the scorer
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ScoringSetupScreen(
                              matchId: match['id'],
                              isWatchOnly: !isScorer,
                            ),
                          ),
                        ).then((_) {
                          if (mounted) setState(() => _refreshKey++);
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: Colors.white.withValues(alpha: 0.2),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            status == 'completed'
                                ? Icons.emoji_events_outlined
                                : !isScorer
                                    ? Icons.visibility
                                    : Icons.sports_cricket,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            status == 'completed'
                                ? 'View Scoreboard'
                                : !isScorer
                                    ? 'Watch Match'
                                    : status == 'upcoming'
                                        ? 'Start Match'
                                        : 'Continue Scoring',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Book Umpire button
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _showBookUmpireSheet(match['id']),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: Colors.white.withValues(alpha: 0.2),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Icon(Icons.sports_handball_outlined,
                        color: Colors.white, size: 18),
                  ),
                ),

                // Delete button (for creator or admin)
                if (isCreator || _isAdmin) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _deleteMatch(match['id']),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: Colors.red.withValues(alpha: 0.15),
                        border: Border.all(
                          color: Colors.red.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Icon(Icons.delete_outline,
                          color: Colors.red, size: 18),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamInfo(Map<String, dynamic>? team,
      {bool rightAlign = false}) {
    return Column(
      crossAxisAlignment: rightAlign
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          child: Center(
            child: Text(
              team?['name']?[0] ?? '?',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 20,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          team?['name'] ?? 'TBD',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
          textAlign: rightAlign ? TextAlign.right : TextAlign.left,
        ),
        if (team?['city'] != null)
          Text(
            team!['city'],
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}

// ── Umpire Booking Bottom Sheet ───────────────────────────────────────────────

class _UmpireBookingSheet extends StatefulWidget {
  final String matchId;
  final UmpireService service;

  const _UmpireBookingSheet({
    required this.matchId,
    required this.service,
  });

  @override
  State<_UmpireBookingSheet> createState() => _UmpireBookingSheetState();
}

class _UmpireBookingSheetState extends State<_UmpireBookingSheet> {
  List<Map<String, dynamic>> _assigned = [];
  List<Map<String, dynamic>> _approved = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        widget.service.getMatchUmpires(widget.matchId),
        widget.service.getApprovedUmpires(),
      ]);
      _assigned = results[0];
      _approved = results[1];
    } catch (e) {
      debugPrint('Umpire booking error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isAssigned(String umpireId) =>
      _assigned.any((a) => a['umpire_id'] == umpireId);

  String _assignedRole(String umpireId) {
    final a = _assigned.firstWhere(
      (a) => a['umpire_id'] == umpireId,
      orElse: () => {},
    );
    return (a['role'] as String?) ?? 'main';
  }

  Future<void> _book(String umpireId, String role) async {
    try {
      await widget.service.bookUmpire(
        matchId: widget.matchId,
        umpireId: umpireId,
        role: role,
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _remove(String umpireId) async {
    try {
      await widget.service.removeUmpire(
        matchId: widget.matchId,
        umpireId: umpireId,
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showRolePicker(String umpireId) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Select Role',
            style: TextStyle(
                color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _roleOption(umpireId, 'main', '🎯 Main Umpire'),
            const SizedBox(height: 8),
            _roleOption(umpireId, 'square_leg', '🔄 Square Leg'),
            const SizedBox(height: 8),
            _roleOption(umpireId, 'third', '📺 Third Umpire'),
          ],
        ),
      ),
    );
  }

  Widget _roleOption(String umpireId, String role, String label) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        _book(umpireId, role);
      },
      child: Container(
        width: double.infinity,
        padding:
            const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: AppColors.primary.withValues(alpha: 0.1),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Text(label,
            style: const TextStyle(
                color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: AppColors.navyCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: AppColors.border,
              ),
            ),

            // Title
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  const Text('👨‍⚖️', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Book Umpires',
                        style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 18)),
                  ),
                  if (_assigned.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: AppColors.primary.withValues(alpha: 0.12),
                      ),
                      child: Text(
                        '${_assigned.length} assigned',
                        style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),

            const Divider(color: AppColors.borderLight),

            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary))
                  : ListView(
                      controller: controller,
                      padding:
                          const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        // Assigned umpires section
                        if (_assigned.isNotEmpty) ...[
                          _sectionHeader('✅ Assigned Umpires'),
                          const SizedBox(height: 8),
                          ..._assigned.map((a) => _assignedCard(a)),
                          const SizedBox(height: 16),
                        ],

                        // Available approved umpires
                        _sectionHeader('👨‍⚖️ Available Umpires'),
                        const SizedBox(height: 8),
                        if (_approved.isEmpty)
                          _emptyState()
                        else
                          ..._approved.map((u) => _umpireCard(u)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w800,
          fontSize: 13,
          letterSpacing: 0.5),
    );
  }

  Widget _assignedCard(Map<String, dynamic> assignment) {
    final umpire = assignment['umpire'] as Map<String, dynamic>?;
    final role = assignment['role'] as String? ?? 'main';
    final roleLabel = role == 'main'
        ? '🎯 Main Umpire'
        : role == 'square_leg'
            ? '🔄 Square Leg'
            : '📺 Third Umpire';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.primary.withValues(alpha: 0.06),
        border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.15),
            ),
            child: Center(
              child: Text(
                (umpire?['full_name'] as String? ?? '?')[0]
                    .toUpperCase(),
                style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 16),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  umpire?['full_name'] ?? 'Unknown',
                  style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14),
                ),
                Text(roleLabel,
                    style: const TextStyle(
                        color: AppColors.primary, fontSize: 11)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _remove(assignment['umpire_id']),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.red.withValues(alpha: 0.1),
              ),
              child: const Icon(Icons.remove_circle_outline,
                  color: Colors.red, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _umpireCard(Map<String, dynamic> u) {
    final id = u['id'] as String;
    final assigned = _isAssigned(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: assigned
            ? AppColors.primary.withValues(alpha: 0.04)
            : AppColors.scaffoldBg,
        border: Border.all(
          color: assigned
              ? AppColors.primary.withValues(alpha: 0.2)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: assigned
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : AppColors.border.withValues(alpha: 0.5),
            ),
            child: Center(
              child: Text(
                (u['full_name'] as String? ?? '?')[0].toUpperCase(),
                style: TextStyle(
                  color: assigned
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u['full_name'] ?? 'Unknown',
                  style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14),
                ),
                Row(
                  children: [
                    Text(
                      '${u['experience_years'] ?? 0} yrs',
                      style: const TextStyle(
                          color: AppColors.textHint, fontSize: 11),
                    ),
                    if ((u['location'] as String?)?.isNotEmpty == true) ...[
                      const Text(' · ',
                          style: TextStyle(color: AppColors.border)),
                      Text(
                        u['location'],
                        style: const TextStyle(
                            color: AppColors.textHint, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (assigned)
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.primary.withValues(alpha: 0.1),
              ),
              child: Text(
                _assignedRole(id) == 'main'
                    ? '🎯 Main'
                    : _assignedRole(id) == 'square_leg'
                        ? '🔄 SL'
                        : '📺 3rd',
                style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700),
              ),
            )
          else
            GestureDetector(
              onTap: () => _showRolePicker(id),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppColors.primary.withValues(alpha: 0.1),
                  border:
                      Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: const Text('+ Book',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            const Text('👨‍⚖️', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 12),
            const Text('No approved umpires yet',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
            const SizedBox(height: 4),
            const Text(
              'Umpires will appear here once approved',
              style: TextStyle(color: AppColors.textHint, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
