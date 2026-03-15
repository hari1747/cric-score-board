import 'package:flutter/material.dart';

class BallModel {
  final String id;
  final String inningsId;
  final int overNumber;
  final int ballNumber;
  final String? batsmanId;
  final String? bowlerId;
  final int runs;
  final bool isWicket;
  final String? wicketType;
  final bool isWide;
  final bool isNoBall;
  final bool isBye;
  final bool isLegBye;
  final bool edited;
  final String? editReason;
  final double? shotDirection; // 0-360 degrees for wagon wheel
  final DateTime createdAt;
  final String? batsmanName;
  final String? bowlerName;

  BallModel({
    required this.id,
    required this.inningsId,
    required this.overNumber,
    required this.ballNumber,
    this.batsmanId,
    this.bowlerId,
    required this.runs,
    required this.isWicket,
    this.wicketType,
    required this.isWide,
    required this.isNoBall,
    required this.isBye,
    required this.isLegBye,
    required this.edited,
    this.editReason,
    this.shotDirection,
    required this.createdAt,
    this.batsmanName,
    this.bowlerName,
  });

  factory BallModel.fromJson(Map<String, dynamic> json) {
    return BallModel(
      id: json['id'],
      inningsId: json['innings_id'],
      overNumber: json['over_number'],
      ballNumber: json['ball_number'],
      batsmanId: json['batsman_id'],
      bowlerId: json['bowler_id'],
      runs: json['runs'] ?? 0,
      isWicket: json['is_wicket'] ?? false,
      wicketType: json['wicket_type'],
      isWide: json['is_wide'] ?? false,
      isNoBall: json['is_no_ball'] ?? false,
      isBye: json['is_bye'] ?? false,
      isLegBye: json['is_leg_bye'] ?? false,
      edited: json['edited'] ?? false,
      editReason: json['edit_reason'],
      shotDirection: (json['shot_direction'] as num?)?.toDouble(),
      createdAt: DateTime.parse(json['created_at']),
      batsmanName: json['batsman']?['full_name'],
      bowlerName: json['bowler']?['full_name'],
    );
  }

  String get displayLabel {
    if (isWicket) return 'W';
    if (isWide) return 'Wd';
    if (isNoBall) return 'Nb';
    if (isBye) return 'B$runs';
    if (isLegBye) return 'Lb$runs';
    return runs.toString();
  }

  Color get displayColor {
    if (isWicket) return const Color(0xFFFF6D00);
    if (isWide || isNoBall) return const Color(0xFFD4AF37);
    if (runs == 4) return const Color(0xFF1565C0);
    if (runs == 6) return const Color(0xFFD4AF37);
    return const Color(0xFFFFFFFF);
  }
}