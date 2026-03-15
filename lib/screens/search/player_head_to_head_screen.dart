import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/user_search_service.dart';

class PlayerHeadToHeadScreen extends StatefulWidget {
  final String player1Id;
  final String player1Name;

  const PlayerHeadToHeadScreen({
    super.key,
    required this.player1Id,
    required this.player1Name,
  });

  @override
  State<PlayerHeadToHeadScreen> createState() => _PlayerHeadToHeadScreenState();
}

class _PlayerHeadToHeadScreenState extends State<PlayerHeadToHeadScreen> {
  final _searchService = UserSearchService();
  final _searchController = TextEditingController();

  // Player 1 data (always set from constructor)
  Map<String, dynamic>? _player1Profile;
  Map<String, dynamic> _player1Batting = {};
  Map<String, dynamic> _player1Bowling = {};

  // Player 2 data (selected by user)
  String? _player2Id;
  String? _player2Name;
  Map<String, dynamic>? _player2Profile;
  Map<String, dynamic> _player2Batting = {};
  Map<String, dynamic> _player2Bowling = {};

  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoadingP1 = true;
  bool _isLoadingP2 = false;
  bool _isSearching = false;
  bool _showSearch = true;

  @override
  void initState() {
    super.initState();
    _loadPlayer1();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPlayer1() async {
    setState(() => _isLoadingP1 = true);
    try {
      final profile = await _searchService.getUserProfile(widget.player1Id);
      final stats = await _searchService.getDetailedStats(widget.player1Id);
      if (mounted) {
        setState(() {
          _player1Profile = profile;
          _player1Batting =
              (stats['batting'] as Map<String, dynamic>?) ?? {};
          _player1Bowling =
              (stats['bowling'] as Map<String, dynamic>?) ?? {};
        });
      }
    } catch (e) {
      debugPrint('Error loading player 1: $e');
    } finally {
      if (mounted) setState(() => _isLoadingP1 = false);
    }
  }

  Future<void> _searchPlayers(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _isSearching = true);
    try {
      final results = await _searchService.searchUsers(query);
      // Filter out player 1
      if (mounted) {
        setState(() {
          _searchResults = results
              .where((r) => r['id'] != widget.player1Id)
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Search error: $e');
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _selectPlayer2(Map<String, dynamic> profile) async {
    final id = profile['id'] as String;
    final name = profile['full_name'] as String? ?? 'Unknown';
    setState(() {
      _player2Id = id;
      _player2Name = name;
      _player2Profile = profile;
      _isLoadingP2 = true;
      _showSearch = false;
      _searchResults = [];
      _searchController.clear();
    });

    try {
      final stats = await _searchService.getDetailedStats(id);
      if (mounted) {
        setState(() {
          _player2Batting =
              (stats['batting'] as Map<String, dynamic>?) ?? {};
          _player2Bowling =
              (stats['bowling'] as Map<String, dynamic>?) ?? {};
        });
      }
    } catch (e) {
      debugPrint('Error loading player 2: $e');
    } finally {
      if (mounted) setState(() => _isLoadingP2 = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scoringBg,
      appBar: AppBar(
        backgroundColor: AppColors.scoringBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Head-to-Head',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoadingP1
          ? const Center(
              child: CircularProgressIndicator(
                  color: Colors.white, strokeWidth: 2))
          : SingleChildScrollView(
              child: Column(
                children: [
                  // ── Player avatars row ──
                  _buildPlayerAvatars(),

                  // ── Search for Player 2 ──
                  if (_showSearch || _player2Id == null) ...[
                    _buildSearchSection(),
                  ],

                  // ── Comparison section ──
                  if (_player2Id != null) ...[
                    if (_isLoadingP2)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    else ...[
                      const SizedBox(height: 16),
                      _buildSectionTitle('BATTING COMPARISON'),
                      const SizedBox(height: 8),
                      _buildCompareRow('Matches',
                          '${_player1Batting['matches'] ?? 0}',
                          '${_player2Batting['matches'] ?? 0}'),
                      _buildCompareRow('Innings',
                          '${_player1Batting['innings'] ?? 0}',
                          '${_player2Batting['innings'] ?? 0}'),
                      _buildCompareRow('Runs',
                          '${_player1Batting['runs'] ?? 0}',
                          '${_player2Batting['runs'] ?? 0}',
                          higherIsBetter: true),
                      _buildCompareRow('Average',
                          (_player1Batting['average'] as double? ?? 0).toStringAsFixed(1),
                          (_player2Batting['average'] as double? ?? 0).toStringAsFixed(1),
                          higherIsBetter: true),
                      _buildCompareRow('Strike Rate',
                          (_player1Batting['strikeRate'] as double? ?? 0).toStringAsFixed(1),
                          (_player2Batting['strikeRate'] as double? ?? 0).toStringAsFixed(1),
                          higherIsBetter: true),
                      _buildCompareRow('Highest',
                          '${_player1Batting['highestScore'] ?? '-'}',
                          '${_player2Batting['highestScore'] ?? '-'}'),
                      _buildCompareRow('50s',
                          '${_player1Batting['fifties'] ?? 0}',
                          '${_player2Batting['fifties'] ?? 0}',
                          higherIsBetter: true),
                      _buildCompareRow('100s',
                          '${_player1Batting['hundreds'] ?? 0}',
                          '${_player2Batting['hundreds'] ?? 0}',
                          higherIsBetter: true),
                      _buildCompareRow('4s',
                          '${_player1Batting['fours'] ?? 0}',
                          '${_player2Batting['fours'] ?? 0}',
                          higherIsBetter: true),
                      _buildCompareRow('6s',
                          '${_player1Batting['sixes'] ?? 0}',
                          '${_player2Batting['sixes'] ?? 0}',
                          higherIsBetter: true),

                      const SizedBox(height: 24),
                      _buildSectionTitle('BOWLING COMPARISON'),
                      const SizedBox(height: 8),
                      _buildCompareRow('Matches',
                          '${_player1Bowling['matches'] ?? 0}',
                          '${_player2Bowling['matches'] ?? 0}'),
                      _buildCompareRow('Wickets',
                          '${_player1Bowling['wickets'] ?? 0}',
                          '${_player2Bowling['wickets'] ?? 0}',
                          higherIsBetter: true),
                      _buildCompareRow('Economy',
                          (_player1Bowling['economy'] as double? ?? 0).toStringAsFixed(1),
                          (_player2Bowling['economy'] as double? ?? 0).toStringAsFixed(1),
                          higherIsBetter: false),
                      _buildCompareRow('Average',
                          (_player1Bowling['average'] as double? ?? 0).toStringAsFixed(1),
                          (_player2Bowling['average'] as double? ?? 0).toStringAsFixed(1),
                          higherIsBetter: false),
                      _buildCompareRow('Best',
                          '${_player1Bowling['bestFigures'] ?? '-'}',
                          '${_player2Bowling['bestFigures'] ?? '-'}'),
                      _buildCompareRow('Overs',
                          '${_player1Bowling['overs'] ?? '0.0'}',
                          '${_player2Bowling['overs'] ?? '0.0'}'),
                      _buildCompareRow('3W',
                          '${_player1Bowling['threeWickets'] ?? 0}',
                          '${_player2Bowling['threeWickets'] ?? 0}',
                          higherIsBetter: true),
                      _buildCompareRow('5W',
                          '${_player1Bowling['fiveWickets'] ?? 0}',
                          '${_player2Bowling['fiveWickets'] ?? 0}',
                          higherIsBetter: true),

                      const SizedBox(height: 32),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildPlayerAvatars() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Row(
        children: [
          // Player 1
          Expanded(child: _buildPlayerChip(
            _player1Profile,
            widget.player1Name,
            AppColors.chartInn1,
          )),
          // VS
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppColors.tournament.withOpacity(0.2),
              ),
              child: const Text(
                'VS',
                style: TextStyle(
                  color: AppColors.tournament,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          // Player 2
          Expanded(child: _player2Id != null
              ? _buildPlayerChip(
                  _player2Profile,
                  _player2Name ?? 'Select',
                  AppColors.adminColor,
                )
              : GestureDetector(
                  onTap: () => setState(() => _showSearch = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          style: BorderStyle.solid),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.person_add,
                            color: Colors.white.withOpacity(0.5), size: 28),
                        const SizedBox(height: 4),
                        Text(
                          'Select Player',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.5),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerChip(
      Map<String, dynamic>? profile, String name, Color accentColor) {
    final photo = profile?['profile_photo'] as String?;
    return Column(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: accentColor.withOpacity(0.3),
          backgroundImage:
              photo != null ? CachedNetworkImageProvider(photo) : null,
          child: photo == null
              ? Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : null,
        ),
        const SizedBox(height: 6),
        Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          // Search input
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.white.withOpacity(0.1),
            ),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search player to compare...',
                hintStyle: TextStyle(
                    color: Colors.white.withOpacity(0.4), fontSize: 14),
                prefixIcon: Icon(Icons.search,
                    color: Colors.white.withOpacity(0.5), size: 20),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onChanged: (val) => _searchPlayers(val),
            ),
          ),

          // Search results
          if (_isSearching)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    color: Colors.white54, strokeWidth: 2),
              ),
            ),
          if (_searchResults.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: const BoxConstraints(maxHeight: 200),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppColors.gradientNavyDark,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final player = _searchResults[index];
                  final pName =
                      player['full_name'] as String? ?? 'Unknown';
                  final pPhoto = player['profile_photo'] as String?;
                  final pRole = player['playing_role'] as String?;

                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.adminColor.withOpacity(0.3),
                      backgroundImage: pPhoto != null
                          ? CachedNetworkImageProvider(pPhoto)
                          : null,
                      child: pPhoto == null
                          ? Text(
                              pName.isNotEmpty
                                  ? pName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700),
                            )
                          : null,
                    ),
                    title: Text(
                      pName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: pRole != null
                        ? Text(
                            pRole,
                            style: const TextStyle(
                                color: Colors.white38, fontSize: 11),
                          )
                        : null,
                    onTap: () => _selectPlayer2(player),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: AppColors.tournament,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompareRow(String label, String value1, String value2,
      {bool? higherIsBetter}) {
    // Determine which side "wins"
    int winner = 0; // 0 = no highlight, 1 = player1 wins, 2 = player2 wins
    if (higherIsBetter != null) {
      final v1 = double.tryParse(value1.replaceAll('*', '')) ?? 0;
      final v2 = double.tryParse(value2.replaceAll('*', '')) ?? 0;
      if (v1 != v2) {
        if (higherIsBetter) {
          winner = v1 > v2 ? 1 : 2;
        } else {
          // Lower is better (economy, bowling average)
          if (v1 > 0 && v2 > 0) {
            winner = v1 < v2 ? 1 : 2;
          } else if (v1 > 0) {
            winner = 1;
          } else if (v2 > 0) {
            winner = 2;
          }
        }
      }
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.white.withOpacity(0.05),
      ),
      child: Row(
        children: [
          // Player 1 value
          Expanded(
            child: Text(
              value1,
              style: TextStyle(
                color: winner == 1
                    ? AppColors.chartInn1
                    : Colors.white,
                fontSize: 16,
                fontWeight: winner == 1 ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),

          // Stat label (center)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.white.withOpacity(0.08),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          // Player 2 value
          Expanded(
            child: Text(
              value2,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: winner == 2
                    ? AppColors.chartInn1
                    : Colors.white,
                fontSize: 16,
                fontWeight: winner == 2 ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
