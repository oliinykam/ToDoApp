/// Represents a category/project container for tasks.
class ProjectModel {
  final String id;
  final String name;
  final String colorHex;
  final String iconName;
  final int orderIndex;
  final bool isDefault;

  const ProjectModel({
    required this.id,
    required this.name,
    this.colorHex = '#2563EB',
    this.iconName = 'folder',
    this.orderIndex = 0,
    this.isDefault = false,
  });

  ProjectModel copyWith({
    String? id,
    String? name,
    String? colorHex,
    String? iconName,
    int? orderIndex,
    bool? isDefault,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      iconName: iconName ?? this.iconName,
      orderIndex: orderIndex ?? this.orderIndex,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
