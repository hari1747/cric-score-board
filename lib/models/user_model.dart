class UserModel {
  final String id;
  final String fullName;
  final String username;
  final String? phone;
  final String? city;
  final DateTime? dob;
  final String? gender;
  final String? playingRole;
  final String? battingStyle;
  final String? bowlingStyle;
  final String? profilePhoto;
  final DateTime? createdAt;

  UserModel({
    required this.id,
    required this.fullName,
    required this.username,
    this.phone,
    this.city,
    this.dob,
    this.gender,
    this.playingRole,
    this.battingStyle,
    this.bowlingStyle,
    this.profilePhoto,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      fullName: json['full_name'] ?? '',
      username: json['username'] ?? '',
      phone: json['phone'],
      city: json['city'],
      dob: json['dob'] != null ? DateTime.parse(json['dob']) : null,
      gender: json['gender'],
      playingRole: json['playing_role'],
      battingStyle: json['batting_style'],
      bowlingStyle: json['bowling_style'],
      profilePhoto: json['profile_photo'],
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'username': username,
      'phone': phone,
      'city': city,
      'dob': dob?.toIso8601String(),
      'gender': gender,
      'playing_role': playingRole,
      'batting_style': battingStyle,
      'bowling_style': bowlingStyle,
      'profile_photo': profilePhoto,
    };
  }
}
