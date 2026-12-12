/// نموذج بيانات المستخدم (يدعم الحساب المحلي، الضيف، والحساب السحابي عبر Supabase).
class UserModel {
  final String id;
  final String name;
  final String email;
  final String role;
  final bool isGuest;
  final bool isCloudUser;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.role = 'طالب جامعي',
    this.isGuest = false,
    this.isCloudUser = false,
  });

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    bool? isGuest,
    bool? isCloudUser,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      isGuest: isGuest ?? this.isGuest,
      isCloudUser: isCloudUser ?? this.isCloudUser,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'isGuest': isGuest,
      'isCloudUser': isCloudUser,
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? 'guest',
      name: json['name']?.toString() ?? 'مستخدم',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'طالب جامعي',
      isGuest: json['isGuest'] == true,
      isCloudUser: json['isCloudUser'] == true,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserModel &&
        other.id == id &&
        other.name == name &&
        other.email == email &&
        other.role == role &&
        other.isGuest == isGuest &&
        other.isCloudUser == isCloudUser;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, email, role, isGuest, isCloudUser);
}
