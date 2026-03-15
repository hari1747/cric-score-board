class MatchModel {
  final String id;
  final String? team1Id;
  final String? team2Id;
  final int overs;
  final String? venue;
  final DateTime? matchDate;
  final String createdBy;
  final String status; // 'upcoming', 'live', 'completed'
  final String matchType; // 'normal', 'box', 'county'
  final String? tossWinner;
  final String? tossDecision; // 'bat', 'bowl'
  final DateTime createdAt;
  final String? player1Name;
  final String? player2Name;
  final String? countyMatchId;

  MatchModel({
    required this.id,
    this.team1Id,
    this.team2Id,
    required this.overs,
    this.venue,
    this.matchDate,
    required this.createdBy,
    required this.status,
    required this.matchType,
    this.tossWinner,
    this.tossDecision,
    required this.createdAt,
    this.player1Name,
    this.player2Name,
    this.countyMatchId,
  });

  factory MatchModel.fromJson(Map<String, dynamic> json) {
    return MatchModel(
      id: json['id'],
      team1Id: json['team1_id'],
      team2Id: json['team2_id'],
      overs: json['overs'] ?? 0,
      venue: json['venue'],
      matchDate: json['match_date'] != null ? DateTime.parse(json['match_date']) : null,
      createdBy: json['created_by'],
      status: json['status'] ?? 'upcoming',
      matchType: json['match_type'] ?? 'normal',
      tossWinner: json['toss_winner'],
      tossDecision: json['toss_decision'],
      createdAt: DateTime.parse(json['created_at']),
      player1Name: json['player1_name'],
      player2Name: json['player2_name'],
      countyMatchId: json['county_match_id'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'team1_id': team1Id,
      'team2_id': team2Id,
      'overs': overs,
      'venue': venue,
      'match_date': matchDate?.toIso8601String(),
      'created_by': createdBy,
      'status': status,
      'match_type': matchType,
      'toss_winner': tossWinner,
      'toss_decision': tossDecision,
      'created_at': createdAt.toIso8601String(),
      'player1_name': player1Name,
      'player2_name': player2Name,
      'county_match_id': countyMatchId,
    };
  }

  bool get isLive => status == 'live';
  bool get isCompleted => status == 'completed';
  bool get isUpcoming => status == 'upcoming';
  bool get isCounty => matchType == 'county';
}
