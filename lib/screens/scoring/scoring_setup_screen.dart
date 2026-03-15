import 'package:flutter/material.dart';
import '../../services/scoring_service.dart';
import '../../main.dart';
import '../../config/app_colors.dart';
import 'scoring_screen.dart';
import 'toss_screen.dart';
import '../../models/team_model.dart';

class ScoringSetupScreen extends StatefulWidget {
  final String matchId;
  final bool isWatchOnly;
  const ScoringSetupScreen({
    super.key,
    required this.matchId,
    this.isWatchOnly = false,
  });

  @override
  State<ScoringSetupScreen> createState() => _ScoringSetupScreenState();
}

class _ScoringSetupScreenState extends State<ScoringSetupScreen> {
  final _scoringService = ScoringService();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMatch();
  }

  Future<void> _loadMatch() async {
    try {
      final match = await _scoringService.getMatch(widget.matchId);
      final status = match['status'];

      // Get existing innings
      final inningsList = await supabase
          .from('innings')
          .select()
          .eq('match_id', widget.matchId)
          .order('innings_number', ascending: true);

      if (!mounted) return;

      if (status == 'upcoming') {
        if (widget.isWatchOnly) {
          // Non-scorer cannot start the match
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'This match has not started yet. Only the scorer can start the match.'),
                backgroundColor: AppColors.warning,
                duration: Duration(seconds: 3),
              ),
            );
            Navigator.pop(context);
          }
          return;
        }

        // Go to toss screen
        final isCounty = match['match_type'] == 'county';

        TeamModel? team1;
        TeamModel? team2;
        if (!isCounty && match['team1'] != null && match['team2'] != null) {
          team1 = TeamModel.fromJson({
            ...match['team1'],
            'id': match['team1_id'],
            'created_by': match['created_by'],
            'created_at': match['created_at'],
          });
          team2 = TeamModel.fromJson({
            ...match['team2'],
            'id': match['team2_id'],
            'created_by': match['created_by'],
            'created_at': match['created_at'],
          });
        }

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => TossScreen(
              matchId: widget.matchId,
              team1: team1,
              team2: team2,
              player1Name: match['player1_name'] as String?,
              player2Name: match['player2_name'] as String?,
            ),
          ),
        );
      } else if (inningsList.isNotEmpty) {
        // Go to scoring screen with existing innings
        final innings = inningsList.last;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ScoringScreen(
              matchId: widget.matchId,
              inningsId: innings['id'],
              battingTeamId: innings['batting_team_id'],
              bowlingTeamId: innings['bowling_team_id'],
              isWatchOnly: widget.isWatchOnly,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}
