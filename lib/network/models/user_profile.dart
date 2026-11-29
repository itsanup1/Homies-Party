/// Represents an authenticated user profile returned from the backend.
class UserProfile {
  final String id;
  final String? firebaseUid;
  final String nickname;
  final String? avatar;
  final String bio;
  final List<String> interests;
  final List<String> favoriteGames;
  final bool showPresence;
  final DateTime? lastActiveAt;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    this.firebaseUid,
    required this.nickname,
    this.avatar,
    this.bio = '',
    this.interests = const [],
    this.favoriteGames = const [],
    this.showPresence = true,
    this.lastActiveAt,
    required this.createdAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String? ?? '',
      firebaseUid: json['firebase_uid'] as String?,
      nickname: json['nickname'] as String? ?? 'Guest',
      avatar: json['avatar'] as String?,
      bio: json['bio'] as String? ?? '',
      interests: (json['interests'] as List?)?.map((e) => '$e').toList() ?? const [],
      favoriteGames: (json['favorite_games'] as List?)?.map((e) => '$e').toList() ?? const [],
      showPresence: json['show_presence'] as bool? ?? true,
      lastActiveAt: json['last_active_at'] != null
          ? DateTime.tryParse(json['last_active_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'firebase_uid': firebaseUid,
      'nickname': nickname,
      'avatar': avatar,
      'bio': bio,
      'interests': interests,
      'favorite_games': favoriteGames,
      'show_presence': showPresence,
      'created_at': createdAt.toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? id,
    String? firebaseUid,
    String? nickname,
    String? avatar,
    String? bio,
    List<String>? interests,
    List<String>? favoriteGames,
    bool? showPresence,
    DateTime? lastActiveAt,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      nickname: nickname ?? this.nickname,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      favoriteGames: favoriteGames ?? this.favoriteGames,
      showPresence: showPresence ?? this.showPresence,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
