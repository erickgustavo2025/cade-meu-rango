class AppUser {
  const AppUser({
    required this.id,
    required this.enrollment,
    this.email,
    required this.name,
    required this.role,
    this.classroomId,
    this.classroom,
  });

  final String id;
  final String enrollment;
  final String? email;
  final String name;
  final String role;
  final String? classroomId;
  final Map<String, dynamic>? classroom;

  bool get isManager => role == 'GESTOR';
  bool get isKitchen => role == 'GESTOR';
  bool get isGeneralMonitor => const {'MONITORIA_GERAL', 'LIDER_MONITORIA'}.contains(role);
  bool get isMonitorLeader => role == 'LIDER_MONITORIA';
  bool get canEditMenu => role == 'GESTOR';
  bool get isRepresentative => role == 'REPRESENTANTE';
  bool get isStudent =>
      const {'ALUNO', 'MONITORIA_GERAL', 'LIDER_MONITORIA'}.contains(role);

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        enrollment: json['enrollment'] as String,
        email: json['email'] as String?,
        name: json['name'] as String,
        role: json['role'] as String,
        classroomId: json['classroomId'] as String?,
        classroom: json['classroom'] is Map
            ? Map<String, dynamic>.from(json['classroom'] as Map)
            : null,
      );
}
