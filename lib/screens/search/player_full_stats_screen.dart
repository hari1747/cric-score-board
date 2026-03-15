import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../services/user_search_service.dart';

class PlayerFullStatsScreen extends StatefulWidget {
  final String userId;
  final String playerName;

  const PlayerFullStatsScreen({
    super.key,
    required this.userId,
    required this.playerName,
  });

  @override
  State<PlayerFullStatsScreen> createState() => _PlayerFullStatsScreenState();
}

class _PlayerFullStatsScreenState extends State<PlayerFullStatsScreen>
    with SingleTickerProviderStateMixin {
  final _searchService = UserSearchService();
  late TabController _tabController;

  Map<String, dynamic> _battingStats = {};
  Map<String, dynamic> _bowlingStats = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadStats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    try {
      final result = await _searchService.getDetailedStats(widget.userId);
      if (mounted) {
        setState(() {
          _battingStats =
              (result['batting'] as Map<String, dynamic>?) ?? {};
          _bowlingStats =
              (result['bowling'] as Map<String, dynamic>?) ?? {};
        });
      }
    } catch (e) {
      debugPrint('Stats load error: $e');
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
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.playerName,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Column(
            children: [
              // Stats label row
              const Padding(
                padding: EdgeInsets.only(left: 16, bottom: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Stats',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.error,
                      decorationThickness: 3,
                    ),
                  ),
                ),
              ),
              // Batting / Bowling toggle
              TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.label,
                indicatorColor: Colors.transparent,
                labelPadding:
                    const EdgeInsets.symmetric(horizontal: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                tabs: [
                  _buildTab('Batting', 0),
                  _buildTab('Bowling', 1),
                ],
              ),
            ],
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                  color: AppColors.primary, strokeWidth: 2))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildBattingTab(),
                _buildBowlingTab(),
              ],
            ),
    );
  }

  Widget _buildTab(String label, int index) {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        final isSelected = _tabController.index == index;
        return Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.tealAccent
                : AppColors.inputBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // BATTING TAB
  // ══════════════════════════════════════════════════════════════════
  Widget _buildBattingTab() {
    if (_battingStats.isEmpty) {
      return const Center(
        child: Text('No batting data available',
            style: TextStyle(color: AppColors.textHint)),
      );
    }

    final bat = _battingStats;
    final avg = (bat['average'] as double? ?? 0).toStringAsFixed(2);
    final sr = (bat['strikeRate'] as double? ?? 0).toStringAsFixed(2);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Overall header
          const Text(
            'Overall',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),

          // Stats grid
          _buildStatsGrid([
            _StatPair('${bat['matches'] ?? 0}', 'Mat',
                '${bat['innings'] ?? 0}', 'Inns'),
            _StatPair('${bat['notOuts'] ?? 0}', 'NO',
                '${bat['runs'] ?? 0}', 'Runs'),
            _StatPair('${bat['highestScore'] ?? '-'}', 'HS', avg, 'Avg'),
            _StatPair(sr, 'SR', '${bat['thirties'] ?? 0}', '30s'),
            _StatPair(
                '${bat['fifties'] ?? 0}', '50s',
                '${bat['hundreds'] ?? 0}', '100s'),
            _StatPair(
                '${bat['fours'] ?? 0}', '4s',
                '${bat['sixes'] ?? 0}', '6s'),
            _StatPair('${bat['ducks'] ?? 0}', 'Ducks',
                '${bat['ballsFaced'] ?? 0}', 'Balls'),
          ]),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // BOWLING TAB
  // ══════════════════════════════════════════════════════════════════
  Widget _buildBowlingTab() {
    if (_bowlingStats.isEmpty) {
      return const Center(
        child: Text('No bowling data available',
            style: TextStyle(color: AppColors.textHint)),
      );
    }

    final bowl = _bowlingStats;
    final avg = (bowl['average'] as double? ?? 0).toStringAsFixed(2);
    final econ = (bowl['economy'] as double? ?? 0).toStringAsFixed(2);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overall',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),

          _buildStatsGrid([
            _StatPair('${bowl['matches'] ?? 0}', 'Mat',
                '${bowl['innings'] ?? 0}', 'Inns'),
            _StatPair('${bowl['overs'] ?? '0.0'}', 'Overs',
                '${bowl['runsConceded'] ?? 0}', 'Runs'),
            _StatPair('${bowl['wickets'] ?? 0}', 'Wkts',
                '${bowl['bestFigures'] ?? '-'}', 'Best'),
            _StatPair(avg, 'Avg', econ, 'Econ'),
            _StatPair('${bowl['threeWickets'] ?? 0}', '3W',
                '${bowl['fiveWickets'] ?? 0}', '5W'),
            _StatPair('${bowl['wides'] ?? 0}', 'Wd',
                '${bowl['noBalls'] ?? 0}', 'Nb'),
          ]),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // SHARED GRID BUILDER
  // ══════════════════════════════════════════════════════════════════
  Widget _buildStatsGrid(List<_StatPair> pairs) {
    return Column(
      children: pairs.asMap().entries.map((entry) {
        final i = entry.key;
        final pair = entry.value;
        final isEven = i % 2 == 0;
        return Container(
          decoration: BoxDecoration(
            color: isEven ? AppColors.cardBg : AppColors.navyCard,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 0.5),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              // Left stat
              Expanded(
                child: Column(
                  children: [
                    Text(
                      pair.leftValue,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pair.leftLabel,
                      style: const TextStyle(
                        color: AppColors.textHint,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              // Divider
              Container(
                width: 1,
                height: 40,
                color: AppColors.border,
              ),
              // Right stat
              Expanded(
                child: Column(
                  children: [
                    Text(
                      pair.rightValue,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pair.rightLabel,
                      style: const TextStyle(
                        color: AppColors.textHint,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _StatPair {
  final String leftValue;
  final String leftLabel;
  final String rightValue;
  final String rightLabel;

  _StatPair(this.leftValue, this.leftLabel, this.rightValue, this.rightLabel);
}
