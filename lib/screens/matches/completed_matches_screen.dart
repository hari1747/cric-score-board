import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../main.dart';
import 'match_result_screen.dart';

class CompletedMatchesScreen extends StatefulWidget {
  const CompletedMatchesScreen({super.key});

  @override
  State<CompletedMatchesScreen> createState() => _CompletedMatchesScreenState();
}

class _CompletedMatchesScreenState extends State<CompletedMatchesScreen> {
  List<Map<String, dynamic>> _matches = [];
  // Cache innings per match to avoid re-fetching
  final Map<String, List<Map<String, dynamic>>> _inningsCache = {};
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await supabase
          .from('matches')
          .select(
              '*, team1:team1_id(id, name, logo), team2:team2_id(id, name, logo)')
          .eq('status', 'completed')
          .order('created_at', ascending: false);

      final matches = (res as List).cast<Map<String, dynamic>>();

      // Fetch all innings at once for all matches
      final matchIds = matches.map((m) => m['id'] as String).toList();
      if (matchIds.isNotEmpty) {
        final inningsRes = await supabase
            .from('innings')
            .select(
                'match_id, innings_number, batting_team_id, total_runs, total_wickets, total_overs')
            .inFilter('match_id', matchIds)
            .order('innings_number', ascending: true);
        final allInnings =
            (inningsRes as List).cast<Map<String, dynamic>>();
        for (final inn in allInnings) {
          final mid = inn['match_id'] as String;
          _inningsCache.putIfAbsent(mid, () => []).add(inn);
        }
        // Ensure correct order per match (1st innings first)
        for (final list in _inningsCache.values) {
          list.sort((a, b) =>
              ((a['innings_number'] as num?)?.toInt() ?? 0).compareTo((b['innings_number'] as num?)?.toInt() ?? 0));
        }
      }

      if (mounted) {
        setState(() {
          _matches = matches;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Load error: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_search.isEmpty) return _matches;
    final q = _search.toLowerCase();
    return _matches.where((m) {
      final t1 = (m['team1']?['name'] ?? '').toLowerCase();
      final t2 = (m['team2']?['name'] ?? '').toLowerCase();
      return t1.contains(q) || t2.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0.5,
        automaticallyImplyLeading: false,
        title: const Text(
          'Results',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: AppColors.appBarBg,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: AppColors.borderLight,
              ),
              child: TextField(
                onChanged: (v) => setState(() => _search = v),
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'Search by team name...',
                  hintStyle: TextStyle(
                      color: AppColors.textHint, fontSize: 14),
                  prefixIcon: Icon(Icons.search,
                      color: AppColors.textHint, size: 20),
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primary, strokeWidth: 2))
                : _filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.sports_cricket,
                                size: 48, color: AppColors.border),
                            const SizedBox(height: 12),
                            Text('No completed matches',
                                style: TextStyle(
                                    color: AppColors.textHint,
                                    fontSize: 16)),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: AppColors.primary,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          itemCount: _filtered.length,
                          itemBuilder: (_, i) => _buildMatchCard(_filtered[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchCard(Map<String, dynamic> m) {
    final t1 = m['team1'] as Map<String, dynamic>?;
    final t2 = m['team2'] as Map<String, dynamic>?;
    final t1Name = t1?['name'] ?? m['player1_name'] ?? 'Team 1';
    final t2Name = t2?['name'] ?? m['player2_name'] ?? 'Team 2';
    final t1Id = t1?['id'] as String? ?? (m['match_type'] == 'county' ? 'team1' : null);
    final overs = m['overs'] ?? 0;
    final venue = m['venue'] ?? '';
    final matchId = m['id'] as String;
    final matchType = m['match_type'] as String? ?? 'normal';

    // Format date
    final dateRaw = m['match_date'] ?? m['created_at'];
    String dateStr = '';
    if (dateRaw != null) {
      try {
        final dt = DateTime.parse(dateRaw as String).toLocal();
        final dd = dt.day.toString().padLeft(2, '0');
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        ];
        dateStr = '$dd-${months[dt.month - 1]}-${dt.year.toString().substring(2)}';
      } catch (_) {}
    }

    // Innings data
    final innings = _inningsCache[matchId] ?? [];
    String? team1Score;
    String? team1Overs;
    String? team2Score;
    String? team2Overs;
    String? firstBatName;
    String? secondBatName;

    if (innings.isNotEmpty) {
      final i1 = innings[0];
      final batTeamId1 = i1['batting_team_id'] as String?;
      firstBatName = (batTeamId1 == t1Id) ? t1Name : t2Name;
      team1Score =
          '${i1['total_runs'] ?? 0}/${i1['total_wickets'] ?? 0}';
      final ov1 = (i1['total_overs'] as num? ?? 0);
      team1Overs = '(${ov1.toStringAsFixed(1)} Ov)';
    }
    if (innings.length >= 2) {
      final i2 = innings[1];
      final batTeamId2 = i2['batting_team_id'] as String?;
      secondBatName = (batTeamId2 == t1Id) ? t1Name : t2Name;
      team2Score =
          '${i2['total_runs'] ?? 0}/${i2['total_wickets'] ?? 0}';
      final ov2 = (i2['total_overs'] as num? ?? 0);
      team2Overs = '(${ov2.toStringAsFixed(1)} Ov)';
    }

    // Result text
    String resultText = '';
    if (innings.length >= 2) {
      final s1 = (innings[0]['total_runs'] as num?)?.toInt() ?? 0;
      final s2 = (innings[1]['total_runs'] as num?)?.toInt() ?? 0;
      final wkts2 = (innings[1]['total_wickets'] as num?)?.toInt() ?? 0;
      final first = firstBatName ?? 'Team';
      final second = secondBatName ?? 'Team';
      if (s2 > s1) {
        final wLeft = 10 - wkts2;
        resultText =
            '$second won by $wLeft wicket${wLeft != 1 ? 's' : ''}';
      } else if (s1 > s2) {
        final diff = s1 - s2;
        resultText =
            '$first won by $diff run${diff != 1 ? 's' : ''}';
      } else {
        resultText = 'Match Tied';
      }
    }

    // Match type label
    String matchLabel;
    switch (matchType) {
      case 'tournament':
        matchLabel = 'Tournament Match';
        break;
      case 'box':
        matchLabel = 'Box Match';
        break;
      default:
        matchLabel = 'Individual Match';
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MatchResultScreen(matchId: matchId),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: match type + Result badge
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          matchLabel,
                          style: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$dateStr  |  $overs Ov.  |  $venue',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 11,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'Result',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Divider
            Divider(height: 1, color: AppColors.borderLight),

            // Scores
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  // First innings
                  if (firstBatName != null && team1Score != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            firstBatName,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          team1Score,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          team1Overs ?? '',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),

                  if (secondBatName != null && team2Score != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            secondBatName,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          team2Score,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          team2Overs ?? '',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Result text
            if (resultText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: Text(
                  resultText,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            const SizedBox(height: 12),

            // Bottom divider
            Divider(height: 1, color: AppColors.borderLight),

            // Footer actions
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MatchResultScreen(matchId: matchId),
                        ),
                      );
                    },
                    child: const Text(
                      'Scorecard',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
