class UserProfile {
  final String id;
  final String name;
  final String email;
  final String course;
  final int dailyGoalMinutes;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.course,
    this.dailyGoalMinutes = 120,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'].toString(),
      name: (json['name'] ?? json['nome'] ?? 'Estudante').toString(),
      email: (json['email'] ?? '').toString(),
      course: (json['course'] ?? json['curso'] ?? 'Geral').toString(),
      dailyGoalMinutes:
          (json['daily_goal_minutes'] as int?) ?? 120,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'course': course,
      'daily_goal_minutes': dailyGoalMinutes,
    };
  }
}

class AuthSession {
  final String accessToken;
  final UserProfile user;

  const AuthSession({
    required this.accessToken,
    required this.user,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final token =
        (json['access_token'] ?? json['token'] ?? '').toString();
    final userRaw = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : <String, dynamic>{
            'id': json['user_id'] ?? '',
            'name': json['name'] ?? json['nome'] ?? 'Estudante',
            'email': json['email'] ?? '',
            'course': json['course'] ?? json['curso'] ?? 'Geral',
          };
    return AuthSession(
      accessToken: token,
      user: UserProfile.fromJson(userRaw),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'access_token': accessToken,
      'user': user.toJson(),
    };
  }
}