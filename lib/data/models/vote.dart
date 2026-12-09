import 'user.dart';

class Vote {
  final String id;
  final String goalId;
  final String userId;
  final DateTime createdAt;
  final User? user;

  const Vote({
    required this.id,
    required this.goalId,
    required this.userId,
    required this.createdAt,
    this.user,
  });

  factory Vote.fromJson(Map<String, dynamic> json) {
    return Vote(
      id: json['id'] as String,
      goalId: json['goalId'] as String,
      userId: json['userId'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      user: json['user'] != null
          ? User.fromJson(json['user'] as Map<String, dynamic>)
          : null,
    );
  }
}
