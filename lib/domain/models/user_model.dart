/// Represents the active user profile (Anonymous or Registered).
class UserModel {
  final String id;
  final String fullName;
  final String? email;
  final bool isAnonymous;
  final String? avatarUrl;

  const UserModel({
    required this.id,
    required this.fullName,
    this.email,
    this.isAnonymous = true,
    this.avatarUrl,
  });

  UserModel copyWith({
    String? id,
    String? fullName,
    String? email,
    bool? isAnonymous,
    String? avatarUrl,
  }) {
    return UserModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}
