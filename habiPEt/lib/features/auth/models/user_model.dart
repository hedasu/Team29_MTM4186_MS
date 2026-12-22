enum UserGender {
  female,
  male,
  other,
  preferNotToSay;

  String get displayName {
    switch (this) {
      case UserGender.female:
        return 'Kadın';
      case UserGender.male:
        return 'Erkek';
      case UserGender.other:
        return 'Diğer';
      case UserGender.preferNotToSay:
        return 'Belirtmek İstemiyorum';
    }
  }

  static UserGender? fromName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    for (final value in UserGender.values) {
      if (value.name == raw.trim()) return value;
    }
    return null;
  }
}

class RegistrationProfileData {
  final String firstName;
  final String lastName;
  final UserGender? gender;
  final DateTime? birthDate;
  final DateTime? kvkkAcceptedAt;

  const RegistrationProfileData({
    required this.firstName,
    required this.lastName,
    this.gender,
    this.birthDate,
    this.kvkkAcceptedAt,
  });

  String get fullName => '$firstName $lastName'.trim();
}

class UserModel {
  final String id;
  final String name;
  final String firstName;
  final String lastName;
  final String email;
  final UserGender? gender;
  final DateTime? birthDate;
  final DateTime joinedDate;
  final bool isGuest;
  final bool isEmailVerified;
  final DateTime? kvkkAcceptedAt;

  const UserModel({
    required this.id,
    required this.name,
    this.firstName = '',
    this.lastName = '',
    required this.email,
    this.gender,
    this.birthDate,
    required this.joinedDate,
    this.isGuest = false,
    this.isEmailVerified = false,
    this.kvkkAcceptedAt,
  });

  String get displayName {
    final full = '$firstName $lastName'.trim();
    if (full.isNotEmpty) return full;
    if (name.trim().isNotEmpty) return name.trim();
    return isGuest ? 'Misafir Kullanıcı' : 'Kullanıcı';
  }

  int get daysSinceJoined {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(joinedDate.year, joinedDate.month, joinedDate.day);
    final diff = today.difference(start).inDays;
    return diff < 0 ? 1 : diff + 1;
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? firstName,
    String? lastName,
    String? email,
    UserGender? gender,
    bool clearGender = false,
    DateTime? birthDate,
    bool clearBirthDate = false,
    DateTime? joinedDate,
    bool? isGuest,
    bool? isEmailVerified,
    DateTime? kvkkAcceptedAt,
  }) {
    final nextFirst = firstName ?? this.firstName;
    final nextLast = lastName ?? this.lastName;
    final combined = '$nextFirst $nextLast'.trim();
    return UserModel(
      id: id ?? this.id,
      name: name ?? (combined.isNotEmpty ? combined : this.name),
      firstName: nextFirst,
      lastName: nextLast,
      email: email ?? this.email,
      gender: clearGender ? null : (gender ?? this.gender),
      birthDate: clearBirthDate ? null : (birthDate ?? this.birthDate),
      joinedDate: joinedDate ?? this.joinedDate,
      isGuest: isGuest ?? this.isGuest,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      kvkkAcceptedAt: kvkkAcceptedAt ?? this.kvkkAcceptedAt,
    );
  }
}
