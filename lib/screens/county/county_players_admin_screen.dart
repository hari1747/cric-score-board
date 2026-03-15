import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../services/county_service.dart';

class CountyPlayersAdminScreen extends StatefulWidget {
  const CountyPlayersAdminScreen({super.key});

  @override
  State<CountyPlayersAdminScreen> createState() =>
      _CountyPlayersAdminScreenState();
}

class _CountyPlayersAdminScreenState
    extends State<CountyPlayersAdminScreen> {
  final _service = CountyService();
  List<Map<String, dynamic>> _players = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPlayers();
  }

  Future<void> _loadPlayers() async {
    setState(() => _isLoading = true);
    try {
      _players = await _service.getAllPlayersAdmin();
    } catch (e) {
      debugPrint('Admin load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmRemove(Map<String, dynamic> player) async {
    final name = player['display_name'] ?? 'this player';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        title: const Text(
          'Remove County Player',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "$name" from county cricket?\n\nAll their stats and match history will remain, but they will no longer appear in the rankings.',
          style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Remove',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _service.removePlayer(player['id'] as String);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$name removed from county'),
              backgroundColor: AppColors.error,
            ),
          );
          _loadPlayers();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed: $e'),
                backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0,
        title: const Text(
          'County Players',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            onPressed: _loadPlayers,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : _players.isEmpty
              ? _buildEmpty()
              : _buildList(),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🏏', style: TextStyle(fontSize: 52)),
          const SizedBox(height: 16),
          Text(
            'No county players registered yet.',
            style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 15,
                height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return Column(
      children: [
        // Summary bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: AppColors.cardBg,
          child: Row(
            children: [
              const Icon(Icons.people,
                  size: 16, color: AppColors.textHint),
              const SizedBox(width: 6),
              Text(
                '${_players.length} registered player${_players.length == 1 ? '' : 's'}',
                style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: _players.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, index) => _buildPlayerCard(index, _players[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerCard(int rank, Map<String, dynamic> player) {
    final name = player['display_name'] ?? 'Unknown';
    final points = player['points'] ?? 0;
    final wins = player['wins'] ?? 0;
    final losses = player['losses'] ?? 0;
    final played = player['matches_played'] ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.cardBg,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Rank badge
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: rank == 0
                      ? AppColors.goldBadge.withValues(alpha: 0.2)
                      : rank == 1
                          ? AppColors.silverBadge.withValues(alpha: 0.2)
                          : rank == 2
                              ? AppColors.bronzeBadge.withValues(alpha: 0.2)
                              : AppColors.borderLight,
                ),
                child: Center(
                  child: Text(
                    '#${rank + 1}',
                    style: TextStyle(
                      color: rank == 0
                          ? AppColors.goldBadge
                          : rank == 1
                              ? AppColors.silverBadge
                              : rank == 2
                                  ? AppColors.bronzeBadge
                                  : AppColors.textHint,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Avatar
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppColors.county, AppColors.countyDark],
                  ),
                ),
                child: Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Name & points
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$points pts',
                      style: const TextStyle(
                        color: AppColors.county,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              // Remove button
              GestureDetector(
                onTap: () => _confirmRemove(player),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: AppColors.error.withValues(alpha: 0.1),
                  ),
                  child: const Text(
                    'Remove',
                    style: TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Stats row
          Row(
            children: [
              _statChip(Icons.sports_cricket, '$played', 'Played'),
              const SizedBox(width: 8),
              _statChip(Icons.emoji_events, '$wins', 'Wins',
                  color: AppColors.success),
              const SizedBox(width: 8),
              _statChip(Icons.close, '$losses', 'Losses',
                  color: AppColors.error),
              const SizedBox(width: 8),
              _statChip(Icons.star, '$points', 'Points',
                  color: AppColors.county),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(IconData icon, String value, String label,
      {Color color = AppColors.textHint}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: color.withValues(alpha: 0.08),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: color.withValues(alpha: 0.7),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
