/// Represents a single checklist item inside a task.
class SubtaskModel {
  final String id;
  final String taskId;
  final String title;
  final bool isCompleted;
  final int orderIndex;

  const SubtaskModel({
    required this.id,
    required this.taskId,
    required this.title,
    this.isCompleted = false,
    this.orderIndex = 0,
  });

  SubtaskModel copyWith({
    String? id,
    String? taskId,
    String? title,
    bool? isCompleted,
    int? orderIndex,
  }) {
    return SubtaskModel(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubtaskModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          isCompleted == other.isCompleted &&
          orderIndex == other.orderIndex;

  @override
  int get hashCode => id.hashCode ^ title.hashCode ^ isCompleted.hashCode ^ orderIndex.hashCode;
}
