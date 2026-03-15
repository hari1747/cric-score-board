import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../main.dart';
import '../search/user_status_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loading = true;
  List<Map<String, dynamic>> _batsmen = [];
  List<Map<String, dynamic>> _bowlers = [];
  Map<String, dynamic> _overview = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // Run all queries IN PARALLEL — no waiting one by one
      final results = await Future.wait([
        supabase.from('matches').select('id').eq('status', 'completed'),
        supabase.from('profiles').select('id'),
        supabase.from('teams').select('id'),
        supabase.from('player_batting_stats').select().limit(50),  // DB view — pre-aggregated
        supabase.from('player_bowling_stats').select().limit(50),  // DB view — pre-aggregated
      ]);

      final matchesList  = (results[0] as List);
      final playersList  = (results[1] as List);
      final teamsList    = (results[2] as List);
      final battingRows  = (results[3] as List).cast<Map<String, dynamic>>();
      final bowlingRows  = (results[4] as List).cast<Map<String, dynamic>>();

      // Map view columns → widget-friendly keys
      final batsmenList = battingRows.map((r) => {
        'id':         r['user_id'] as String? ?? r['id'] as String? ?? '',
        'name':       (r['full_name'] as String?) ?? (r['username'] as String?) ?? 'Unknown',
        'runs':       (r['total_runs']   as num? ?? 0).toInt(),
        'balls':      (r['balls_faced']  as num? ?? 0).toInt(),
        'fours':      (r['fours']        as num? ?? 0).toInt(),
        'sixes':      (r['sixes']        as num? ?? 0).toInt(),
        'dismissals': (r['dismissals']   as num? ?? 0).toInt(),
      }).toList();

      final bowlersList = bowlingRows.map((r) => {
        'id':      r['user_id'] as String? ?? r['id'] as String? ?? '',
        'name':    (r['full_name']     as String?) ?? (r['username'] as String?) ?? 'Unknown',
        'wickets': (r['wickets']       as num? ?? 0).toInt(),
        'runs':    (r['runs_conceded'] as num? ?? 0).toInt(),
        'balls':   (r['balls_bowled']  as num? ?? 0).toInt(),
      }).toList();

      if (mounted) {
        setState(() {
          _batsmen = batsmenList;
          _bowlers = bowlersList;
          _overview = {
            'matches':      matchesList.length,
            'players':      playersList.length,
            'teams':        teamsList.length,
            'totalRuns':    batsmenList.fold(0, (s, b) => s + (b['runs'] as int)),
            'totalWickets': bowlersList.fold(0, (s, b) => s + (b['wickets'] as int)),
          };
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Stats error: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scoringBg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text('Community Stats', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Colors.white54), onPressed: _load),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.adminColor,
          labelColor: AppColors.adminColor,
          unselectedLabelColor: Colors.white38,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
          tabs: const [Tab(text: 'OVERVIEW'), Tab(text: 'BATTING'), Tab(text: 'BOWLING')],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.adminColor))
          : TabBarView(
              controller: _tabController,
              children: [_buildOverview(), _buildBatting(), _buildBowling()],
            ),
    );
  }

  // ── Overview tab ──────────────────────────────────────────────────────
  Widget _buildOverview() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Expanded(child: _statCard('Matches', '${_overview['matches'] ?? 0}', Icons.sports_cricket, AppColors.adminColor)),
          const SizedBox(width: 12),
          Expanded(child: _statCard('Players', '${_overview['players'] ?? 0}', Icons.people, AppColors.tournament)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _statCard('Total Runs', '${_overview['totalRuns'] ?? 0}', Icons.bar_chart, AppColors.tournament)),
          const SizedBox(width: 12),
          Expanded(child: _statCard('Wickets', '${_overview['totalWickets'] ?? 0}', Icons.emoji_events, AppColors.bowlerColor)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _statCard('Teams', '${_overview['teams'] ?? 0}', Icons.group, AppColors.adminColor)),
          const SizedBox(width: 12),
          const Expanded(child: SizedBox()),
        ]),
        const SizedBox(height: 24),

        // Top run scorer
        if (_batsmen.isNotEmpty) ...[
          _sectionTitle('🏏 Top Run Scorer'),
          const SizedBox(height: 10),
          _topPlayerCard(_batsmen.first, isbatting: true, rank: 1),
          const SizedBox(height: 20),
        ],

        // Top wicket taker
        if (_bowlers.isNotEmpty) ...[
          _sectionTitle('🎯 Top Wicket Taker'),
          const SizedBox(height: 10),
          _topPlayerCard(_bowlers.first, isbatting: false, rank: 1),
        ],
      ],
    );
  }

  // ── Batting tab ───────────────────────────────────────────────────────
  Widget _buildBatting() {
    if (_batsmen.isEmpty) {
      return const Center(child: Text('No batting data yet', style: TextStyle(color: AppColors.textHint)));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: AppColors.scoringBg),
          child: const Row(children: [
            SizedBox(width: 28, child: Text('#', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            Expanded(child: Text('Player', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 40, child: Text('Runs', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 36, child: Text('Balls', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 36, child: Text('4s', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 36, child: Text('6s', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 40, child: Text('SR', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(height: 6),
        ...List.generate(_batsmen.length, (i) {
          final p = _batsmen[i];
          final playerId = p['id'] as String?;
          final balls = (p['balls'] as int) > 0 ? (p['balls'] as int) : 1;
          final sr = ((p['runs'] as int) / balls * 100).toStringAsFixed(1);
          return _playerRow(
            rank: i + 1,
            name: p['name'] as String,
            cols: [
              _cell('${p['runs']}', AppColors.adminColor, bold: true),
              _cell('${p['balls']}', AppColors.textSecondary),
              _cell('${p['fours']}', AppColors.adminColor),
              _cell('${p['sixes']}', AppColors.tournament),
              _cell(sr, AppColors.textSecondary),
            ],
            highlight: i == 0,
            onTap: (playerId != null && playerId.isNotEmpty) ? () {
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => UserStatusScreen(userId: playerId),
              ));
            } : null,
          );
        }),
      ],
    );
  }

  // ── Bowling tab ───────────────────────────────────────────────────────
  Widget _buildBowling() {
    if (_bowlers.isEmpty) {
      return const Center(child: Text('No bowling data yet', style: TextStyle(color: AppColors.textHint)));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: AppColors.scoringBg),
          child: const Row(children: [
            SizedBox(width: 28, child: Text('#', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            Expanded(child: Text('Player', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 44, child: Text('Wkts', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 40, child: Text('Runs', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 36, child: Text('Overs', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(width: 40, child: Text('Econ', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(height: 6),
        ...List.generate(_bowlers.length, (i) {
          final p = _bowlers[i];
          final playerId = p['id'] as String?;
          final legalBalls = p['balls'] as int;
          final overs = '${legalBalls ~/ 6}.${legalBalls % 6}';
          final runs = p['runs'] as int;
          final econ = legalBalls > 0
              ? (runs / (legalBalls / 6)).toStringAsFixed(1)
              : '0.0';
          return _playerRow(
            rank: i + 1,
            name: p['name'] as String,
            cols: [
              _cell('${p['wickets']}', AppColors.bowlerColor, bold: true),
              _cell('$runs', AppColors.textSecondary),
              _cell(overs, AppColors.textSecondary),
              _cell(econ, AppColors.tournament),
            ],
            highlight: i == 0,
            onTap: (playerId != null && playerId.isNotEmpty) ? () {
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => UserStatusScreen(userId: playerId),
              ));
            } : null,
          );
        }),
      ],
    );
  }

  // ── Widgets ───────────────────────────────────────────────────────────
  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppColors.scoringBg,
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 10),
        Text(value, style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: AppColors.textHint, fontSize: 12)),
      ]),
    );
  }

  Widget _sectionTitle(String t) => Text(t, style: const TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800));

  Widget _topPlayerCard(Map<String, dynamic> p, {required bool isbatting, required int rank}) {
    final stat = isbatting ? '${p['runs']} runs' : '${p['wickets']} wickets';
    final color = isbatting ? AppColors.adminColor : AppColors.bowlerColor;
    final playerId = p['id'] as String?;
    return GestureDetector(
      onTap: (playerId != null && playerId.isNotEmpty) ? () {
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => UserStatusScreen(userId: playerId),
        ));
      } : null,
      child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(colors: [color.withOpacity(0.15), AppColors.scoringBg]),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 22, backgroundColor: color.withOpacity(0.2),
          child: Text((p['name'] as String)[0], style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 18)),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name'] as String, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(stat, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: color.withOpacity(0.15)),
          child: const Text('🥇 #1', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
      ]),
    ),
    );
  }

  Widget _playerRow({required int rank, required String name, required List<Widget> cols, bool highlight = false, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: highlight ? AppColors.adminColor.withOpacity(0.08) : AppColors.cardBg,
          border: Border.all(color: highlight ? AppColors.adminColor.withOpacity(0.2) : Colors.transparent),
        ),
        child: Row(children: [
          SizedBox(width: 28, child: Text('$rank', style: TextStyle(color: rank <= 3 ? AppColors.tournament : AppColors.textHint, fontWeight: FontWeight.w700, fontSize: 12))),
          Expanded(child: Text(name, style: TextStyle(color: onTap != null ? AppColors.adminColor : AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 13), overflow: TextOverflow.ellipsis)),
          ...cols,
        ]),
      ),
    );
  }

  Widget _cell(String val, Color color, {bool bold = false}) => SizedBox(
    width: 40,
    child: Text(val, textAlign: TextAlign.center,
        style: TextStyle(
          color: color == AppColors.textSecondary ? AppColors.textSecondary : color,
          fontSize: 12,
          fontWeight: bold ? FontWeight.w900 : FontWeight.w500,
        )),
  );
}
