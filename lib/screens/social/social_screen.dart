import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../main.dart';

class SocialScreen extends StatelessWidget {
  const SocialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _loadFeed(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.adminColor));
        }

        final matches = snapshot.data as List? ?? [];

        if (matches.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('📢', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 16),
                Text(
                  'No activity yet!\nPlay matches to see your feed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 16, height: 1.6),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: matches.length,
          itemBuilder: (context, index) {
            final match = matches[index];
            return _buildFeedCard(match);
          },
        );
      },
    );
  }

  Future<List> _loadFeed() async {
    try {
      final response = await supabase
          .from('matches')
          .select('*, team1:team1_id(name), team2:team2_id(name)')
          .eq('status', 'completed')
          .order('created_at', ascending: false)
          .limit(20);
      return response as List;
    } catch (e) {
      return [];
    }
  }

  Widget _buildFeedCard(Map<String, dynamic> match) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.scoringBg,
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events, color: AppColors.tournament, size: 18),
              const SizedBox(width: 8),
              const Text('Match Completed', style: TextStyle(color: AppColors.tournament, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${match['team1']?['name'] ?? match['player1_name'] ?? 'Team 1'} vs ${match['team2']?['name'] ?? match['player2_name'] ?? 'Team 2'}',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${match['overs']} Overs Match',
            style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 13),
          ),
        ],
      ),
    );
  }
}
