/// Represents a tag label for cross-project classification.
class TagModel {
  final String id;
  final String name;
  final String colorHex;

  const TagModel({
    required this.id,
    required this.name,
    this.colorHex = '#64748B',
  });

  TagModel copyWith({
    String? id,
    String? name,
    String? colorHex,
  }) {
    return TagModel(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TagModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => id.hashCode ^ name.hashCode;
}
