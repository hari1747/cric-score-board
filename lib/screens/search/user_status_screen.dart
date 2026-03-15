import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../main.dart';
import '../../services/user_search_service.dart';
import '../../services/achievements_service.dart';
import '../matches/match_result_screen.dart';
import 'player_full_stats_screen.dart';
import 'player_head_to_head_screen.dart';

class UserStatusScreen extends StatefulWidget {
  final String userId;

  const UserStatusScreen({super.key, required this.userId});

  @override
  State<UserStatusScreen> createState() => _UserStatusScreenState();
}

class _UserStatusScreenState extends State<UserStatusScreen> {
  final _searchService = UserSearchService();
  final _achievementsService = AchievementsService();

  Map<String, dynamic>? _profile;
  Map<String, int> _stats = {'matches': 0, 'runs': 0, 'wickets': 0};
  List<Map<String, dynamic>> _matchHistory = [];
  List<PlayerBadge> _achievements = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);
    try {
      final profileFuture = _searchService.getUserProfile(widget.userId);
      final statsFuture = _searchService.getPlayerStats(widget.userId);
      final matchHistoryFuture =
          _searchService.getPlayerMatchHistory(widget.userId);
      final achievementsFuture =
          _achievementsService.getPlayerAchievements(widget.userId);

      final profile = await profileFuture;
      final stats = await statsFuture;
      final matchHistory = await matchHistoryFuture;
      final achievements = await achievementsFuture;

      if (mounted) {
        setState(() {
          _profile = profile;
          _stats = stats;
          _matchHistory = matchHistory;
          _achievements = achievements;
        });
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.scoringBg,
        body: Center(
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
        ),
      );
    }

    if (_profile == null) {
      return Scaffold(
        backgroundColor: AppColors.scoringBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(
          child: Text('Player not found',
              style: TextStyle(color: Colors.white54, fontSize: 16)),
        ),
      );
    }

    final name = _profile!['full_name'] ?? 'Unknown';
    final photo = _profile!['profile_photo'];
    final role = _profile!['playing_role'];
    final battingStyle = _profile!['batting_style'];
    final bowlingStyle = _profile!['bowling_style'];
    final city = _profile!['city'];

    // Build style text like "RHB, Right-arm medium"
    final styleInfo = <String>[];
    if (battingStyle != null) styleInfo.add(battingStyle);
    if (bowlingStyle != null) styleInfo.add(bowlingStyle);
    final styleText = styleInfo.join(', ');

    return Scaffold(
      backgroundColor: AppColors.scoringBg,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── Top section: dark bg with back button + photo card ──
            Stack(
              clipBehavior: Clip.none,
              children: [
                // Dark gradient background
                Container(
                  height: 200,
                  width: double.infinity,
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top,
                  ),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.scoringBg, AppColors.gradientNavyDark],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ),

                // Photo card overlapping
                Positioned(
                  top: MediaQuery.of(context).padding.top + 40,
                  left: 32,
                  right: 32,
                  child: Container(
                    height: 260,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.grey.shade200,
                      image: photo != null
                          ? DecorationImage(
                              image: CachedNetworkImageProvider(photo),
                              fit: BoxFit.cover,
                            )
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: photo == null
                        ? Center(
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontSize: 80,
                                fontWeight: FontWeight.w900,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            ),

            // Spacer for the card overlap
            const SizedBox(height: 120),

            // ── White bottom area ──
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 20),

                  // Role badge
                  if (role != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: AppColors.tealAccent.withOpacity(0.12),
                      ),
                      child: Text(
                        role,
                        style: const TextStyle(
                          color: AppColors.tealAccent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),

                  const SizedBox(height: 14),

                  // Player name
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),

                  // City
                  if (city != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '($city)',
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],

                  // Style info
                  if (styleText.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      styleText,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // ── Stats boxes ──
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Row(
                      children: [
                        _buildStatBox(
                            '${_stats['matches'] ?? 0}', 'Matches'),
                        const SizedBox(width: 12),
                        _buildStatBox('${_stats['runs'] ?? 0}', 'Runs'),
                        const SizedBox(width: 12),
                        _buildStatBox(
                            '${_stats['wickets'] ?? 0}', 'Wickets'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Full Stats / Current Form buttons ──
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PlayerFullStatsScreen(
                                    userId: widget.userId,
                                    playerName: name,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Full Stats',
                                    style: TextStyle(
                                      color: Colors.black87,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              // Scroll down to match history
                            },
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.show_chart,
                                      size: 18,
                                      color: Colors.red.shade400),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Current Form',
                                    style: TextStyle(
                                      color: Colors.black87,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── Head-to-Head button ──
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlayerHeadToHeadScreen(
                              player1Id: widget.userId,
                              player1Name: name,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(10),
                          color: AppColors.adminColor.withOpacity(0.05),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.compare_arrows,
                                size: 18, color: AppColors.adminColor),
                            SizedBox(width: 8),
                            Text(
                              'Head-to-Head Compare',
                              style: TextStyle(
                                color: AppColors.adminColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Awards & Achievements ──
                  if (_achievements.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 18,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: AppColors.tournament,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Awards & Achievements',
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${_achievements.length}',
                            style: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 120,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _achievements.length,
                        itemBuilder: (context, index) {
                          return _buildBadgeCard(_achievements[index]);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Recent Matches ──
                  if (_matchHistory.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 18,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: AppColors.tealAccent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Recent Matches',
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._matchHistory.take(5).map(_buildMatchCard),
                  ],

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchCard(Map<String, dynamic> entry) {
    final match = entry['match'] as Map<String, dynamic>;
    final innings = entry['innings'] as List<Map<String, dynamic>>;
    final batting = entry['batting'] as Map<String, dynamic>;
    final bowling = entry['bowling'] as Map<String, dynamic>;

    final team1 = match['team1'] as Map<String, dynamic>?;
    final team2 = match['team2'] as Map<String, dynamic>?;
    final team1Name = team1?['name'] ?? 'Team 1';
    final team2Name = team2?['name'] ?? 'Team 2';
    final status = match['status'] as String? ?? 'upcoming';

    // Date
    final dateRaw = match['match_date'] ?? match['created_at'];
    String dateStr = '';
    if (dateRaw != null) {
      try {
        final dt = DateTime.parse(dateRaw as String).toLocal();
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        ];
        dateStr = '${dt.day} ${months[dt.month - 1]}';
      } catch (_) {}
    }

    // Scores
    String? inn1Score;
    String? inn1Team;
    String? inn2Score;
    String? inn2Team;
    if (innings.isNotEmpty) {
      final i1 = innings[0];
      inn1Team = (i1['batting_team_id'] == team1?['id'])
          ? team1Name
          : team2Name;
      inn1Score =
          '${i1['total_runs'] ?? 0}/${i1['total_wickets'] ?? 0}';
    }
    if (innings.length >= 2) {
      final i2 = innings[1];
      inn2Team = (i2['batting_team_id'] == team1?['id'])
          ? team1Name
          : team2Name;
      inn2Score =
          '${i2['total_runs'] ?? 0}/${i2['total_wickets'] ?? 0}';
    }

    // Player performance text
    final didBat = batting['didBat'] as bool? ?? false;
    final didBowl = bowling['didBowl'] as bool? ?? false;
    String perfText = '';
    if (didBat) {
      perfText +=
          '${batting['runs']}${(batting['out'] as bool? ?? false) ? '' : '*'}'
          '(${batting['balls']}b)';
    }
    if (didBowl) {
      if (perfText.isNotEmpty) perfText += '  |  ';
      perfText +=
          '${bowling['wickets']}/${bowling['runs']}'
          ' (${_formatOvers(bowling['overs_balls'] as int? ?? 0)} ov)';
    }

    final matchId = match['id'] as String?;
    final isCompleted = status == 'completed';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: GestureDetector(
        onTap: (isCompleted && matchId != null) ? () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MatchResultScreen(matchId: matchId),
            ),
          );
        } : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Teams + date
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$team1Name vs $team2Name',
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  dateStr,
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 11,
                  ),
                ),
              ],
            ),

            // Scores
            if (inn1Score != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '${inn1Team ?? ""}: ',
                    style: TextStyle(
                        color: Colors.grey.shade500, fontSize: 12),
                  ),
                  Text(
                    inn1Score,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (inn2Score != null) ...[
                    const SizedBox(width: 14),
                    Text(
                      '${inn2Team ?? ""}: ',
                      style: TextStyle(
                          color: Colors.grey.shade500, fontSize: 12),
                    ),
                    Text(
                      inn2Score,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ],

            // Player performance
            if (perfText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.tealAccent.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  perfText,
                  style: const TextStyle(
                    color: AppColors.tealAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            // Scorecard indicator for completed matches
            if (isCompleted) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'View Scorecard →',
                    style: TextStyle(
                      color: AppColors.adminColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }

  String _formatOvers(int legalBalls) {
    return '${legalBalls ~/ 6}.${legalBalls % 6}';
  }

  Widget _buildBadgeCard(PlayerBadge badge) {
    Color borderColor;
    Color bgColor;
    switch (badge.rarity) {
      case 'diamond':
        borderColor = AppColors.cyanBadge;
        bgColor = AppColors.cyanBadge.withOpacity(0.08);
        break;
      case 'gold':
        borderColor = AppColors.tournament;
        bgColor = AppColors.tournament.withOpacity(0.08);
        break;
      case 'silver':
        borderColor = AppColors.silverBadge;
        bgColor = AppColors.silverBadge.withOpacity(0.08);
        break;
      default:
        borderColor = AppColors.bronzeBadge;
        bgColor = AppColors.bronzeBadge.withOpacity(0.08);
    }

    return Container(
      width: 110,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: bgColor,
        border: Border.all(color: borderColor.withOpacity(0.5), width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(badge.icon, style: const TextStyle(fontSize: 28)),
          const SizedBox(height: 6),
          Text(
            badge.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (badge.count != null) ...[
            const SizedBox(height: 2),
            Text(
              'x${badge.count}',
              style: TextStyle(
                color: borderColor,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: borderColor.withOpacity(0.2),
            ),
            child: Text(
              badge.rarity.toUpperCase(),
              style: TextStyle(
                color: borderColor,
                fontSize: 8,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
