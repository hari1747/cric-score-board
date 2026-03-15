class TeamModel {
  final String id;
  final String name;
  final String? logo;
  final String? city;
  final String createdBy;
  final DateTime createdAt;

  TeamModel({
    required this.id,
    required this.name,
    this.logo,
    this.city,
    required this.createdBy,
    required this.createdAt,
  });

  factory TeamModel.fromJson(Map<String, dynamic> json) {
    return TeamModel(
      id: json['id'],
      name: json['name'],
      logo: json['logo'],
      city: json['city'],
      createdBy: json['created_by'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'logo': logo,
      'city': city,
      'created_by': createdBy,
    };
  }
}