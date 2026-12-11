import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/project_model.dart';
import '../../../domain/models/subtask_model.dart';
import '../../../domain/models/task_model.dart';
import '../../blocs/project/project_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class TaskEditorSheet extends StatefulWidget {
  final TaskModel? initialTask;
  final String? initialProjectId;

  const TaskEditorSheet({
    super.key,
    this.initialTask,
    this.initialProjectId,
  });

  static Future<void> show(
    BuildContext context, {
    TaskModel? task,
    String? initialProjectId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => TaskEditorSheet(
        initialTask: task,
        initialProjectId: initialProjectId,
      ),
    );
  }

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  static const _uuid = Uuid();

  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _newSubtaskController;

  late String _priority;
  String? _selectedProjectId;
  DateTime? _dueDate;
  bool _isPinned = false;
  String? _reminderInterval;
  late List<SubtaskModel> _subtasks;

  @override
  void initState() {
    super.initState();
    final t = widget.initialTask;
    _titleController = TextEditingController(text: t?.title ?? '');
    _descController = TextEditingController(text: t?.description ?? '');
    _newSubtaskController = TextEditingController();

    _priority = t?.priority ?? 'medium';
    _selectedProjectId = t?.projectId ?? widget.initialProjectId;
    _dueDate = t?.dueDate;
    _isPinned = t?.isPinned ?? false;
    _reminderInterval = t?.reminderInterval ?? '1_hour_before';
    _subtasks = t != null ? List<SubtaskModel>.from(t.subtasks) : [];
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _newSubtaskController.dispose();
    super.dispose();
  }

  void _addSubtask() {
    final text = _newSubtaskController.text.trim();
    if (text.isEmpty) return;

    HapticHelper.light();
    setState(() {
      _subtasks.add(SubtaskModel(
        id: _uuid.v4(),
        taskId: widget.initialTask?.id ?? '',
        title: text,
        isCompleted: false,
        orderIndex: _subtasks.length,
      ));
      _newSubtaskController.clear();
    });
  }

  void _removeSubtask(int index) {
    HapticHelper.light();
    setState(() {
      _subtasks.removeAt(index);
    });
  }

  void _toggleSubtask(int index) {
    HapticHelper.light();
    setState(() {
      final item = _subtasks[index];
      _subtasks[index] = item.copyWith(isCompleted: !item.isCompleted);
    });
  }

  Future<void> _pickCustomDateTime() async {
    HapticHelper.light();
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );

    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: _dueDate != null
            ? TimeOfDay.fromDateTime(_dueDate!)
            : const TimeOfDay(hour: 18, minute: 0),
      );

      if (pickedTime != null) {
        setState(() {
          _dueDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  void _setQuickDeadline(int daysOffset, int hour) {
    HapticHelper.light();
    final now = DateTime.now();
    final target = now.add(Duration(days: daysOffset));
    setState(() {
      _dueDate = DateTime(target.year, target.month, target.day, hour, 0);
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    HapticHelper.medium();

    final projects = context.read<ProjectCubit>().state.projects;
    ProjectModel? selectedProject;
    if (_selectedProjectId != null) {
      try {
        selectedProject = projects.firstWhere((p) => p.id == _selectedProjectId);
      } catch (_) {}
    }

    final taskToSave = (widget.initialTask ??
            TaskModel(
              id: _uuid.v4(),
              title: _titleController.text.trim(),
            ))
        .copyWith(
      title: _titleController.text.trim(),
      description: _descController.text.trim().isEmpty ? null : _descController.text.trim(),
      priority: _priority,
      projectId: _selectedProjectId,
      clearProject: _selectedProjectId == null,
      projectName: selectedProject?.name,
      projectColorHex: selectedProject?.colorHex,
      dueDate: _dueDate,
      clearDueDate: _dueDate == null,
      reminderInterval: _reminderInterval,
      clearReminder: _reminderInterval == null,
      isPinned: _isPinned,
      subtasks: _subtasks,
      syncStatus: 'pending',
    );

    context.read<TaskCubit>().saveTask(taskToSave);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final projects = context.watch<ProjectCubit>().state.projects;
    final isEditing = widget.initialTask != null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sheet Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEditing ? 'Редагування завдання' : 'Нове завдання',
                    style: AppTypography.titleLarge,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.sm),

              // Scrollable content
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title input
                      CustomTextField(
                        controller: _titleController,
                        hintText: 'Що потрібно зробити?',
                        autofocus: !isEditing,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Будь ласка, вкажіть назву завдання';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppDimensions.md),

                      // Description input
                      CustomTextField(
                        controller: _descController,
                        hintText: 'Додати опис або нотатки (необовʼязково)',
                        maxLines: 3,
                      ),
                      const SizedBox(height: AppDimensions.lg),

                      // Priority Selection
                      Text('Пріоритет', style: AppTypography.labelLarge),
                      const SizedBox(height: AppDimensions.sm),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          style: ButtonStyle(
                            padding: WidgetStateProperty.all(
                              const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            textStyle: WidgetStateProperty.all(
                              AppTypography.labelMedium,
                            ),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: 'critical',
                              label: Text('Критичний', maxLines: 1, softWrap: false),
                            ),
                            ButtonSegment(
                              value: 'high',
                              label: Text('Високий', maxLines: 1, softWrap: false),
                            ),
                            ButtonSegment(
                              value: 'medium',
                              label: Text('Середній', maxLines: 1, softWrap: false),
                            ),
                            ButtonSegment(
                              value: 'low',
                              label: Text('Низький', maxLines: 1, softWrap: false),
                            ),
                          ],
                          selected: {_priority},
                          onSelectionChanged: (set) {
                            HapticHelper.light();
                            setState(() => _priority = set.first);
                          },
                        ),
                      ),
                      const SizedBox(height: AppDimensions.lg),

                      // Project / Category selector
                      Text('Проєкт / Категорія', style: AppTypography.labelLarge),
                      const SizedBox(height: AppDimensions.sm),
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedProjectId,
                        decoration: const InputDecoration(
                          hintText: 'Без проєкту',
                          prefixIcon: Icon(Icons.folder_outlined, size: 20),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Без проєкту (Загальне)'),
                          ),
                          for (final p in projects)
                            DropdownMenuItem<String?>(
                              value: p.id,
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: AppColors.categoryPalette[
                                          p.orderIndex % AppColors.categoryPalette.length],
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(p.name),
                                ],
                              ),
                            ),
                        ],
                        onChanged: (id) => setState(() => _selectedProjectId = id),
                      ),
                      const SizedBox(height: AppDimensions.lg),

                      // Deadline setup
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Термін виконання', style: AppTypography.labelLarge),
                          if (_dueDate != null)
                            TextButton.icon(
                              onPressed: () => setState(() => _dueDate = null),
                              icon: const Icon(Icons.clear, size: 16),
                              label: const Text('Скинути'),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.xs),
                      if (_dueDate != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primaryContainer,
                            borderRadius: AppDimensions.roundedMd,
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.event_available,
                                  size: 18, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(width: 8),
                              Text(
                                DateFormatter.formatDeadline(_dueDate),
                                style: AppTypography.titleMedium.copyWith(
                                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimensions.sm),
                      ],

                      // Quick deadline chips
                      Wrap(
                        spacing: 8,
                        children: [
                          ActionChip(
                            label: const Text('Сьогодні 18:00'),
                            onPressed: () => _setQuickDeadline(0, 18),
                          ),
                          ActionChip(
                            label: const Text('Завтра 12:00'),
                            onPressed: () => _setQuickDeadline(1, 12),
                          ),
                          ActionChip(
                            label: const Text('На вихідних'),
                            onPressed: () => _setQuickDeadline(5, 12),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.calendar_month, size: 16),
                            label: const Text('Календар...'),
                            onPressed: _pickCustomDateTime,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.lg),

                      // Reminder setup
                      Text('Нагадування', style: AppTypography.labelLarge),
                      const SizedBox(height: AppDimensions.xs),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('За 15 хв'),
                            selected: _reminderInterval == '15_min_before',
                            onSelected: (val) => setState(() =>
                                _reminderInterval = val ? '15_min_before' : null),
                          ),
                          ChoiceChip(
                            label: const Text('За 1 год'),
                            selected: _reminderInterval == '1_hour_before',
                            onSelected: (val) => setState(() =>
                                _reminderInterval = val ? '1_hour_before' : null),
                          ),
                          ChoiceChip(
                            label: const Text('За 24 год'),
                            selected: _reminderInterval == '24_hours_before',
                            onSelected: (val) => setState(() =>
                                _reminderInterval = val ? '24_hours_before' : null),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.access_time, size: 16),
                            label: const Text('Свій час...'),
                            onPressed: () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.lg),

                      // Subtasks (Checklist)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Підзавдання (${_subtasks.length})',
                            style: AppTypography.labelLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.sm),

                      // Subtask items
                      for (int i = 0; i < _subtasks.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Checkbox(
                                value: _subtasks[i].isCompleted,
                                onChanged: (_) => _toggleSubtask(i),
                              ),
                              Expanded(
                                child: Text(
                                  _subtasks[i].title,
                                  style: AppTypography.bodyMedium.copyWith(
                                    decoration: _subtasks[i].isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: _subtasks[i].isCompleted
                                        ? Theme.of(context).colorScheme.onSurfaceVariant
                                        : Theme.of(context).colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                                onPressed: () => _removeSubtask(i),
                              ),
                            ],
                          ),
                        ),

                      // Add new subtask row
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newSubtaskController,
                              decoration: const InputDecoration(
                                hintText: 'Додати пункт чек-ліста...',
                                isDense: true,
                              ),
                              onSubmitted: (_) => _addSubtask(),
                            ),
                          ),
                          const SizedBox(width: AppDimensions.sm),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.add),
                            onPressed: _addSubtask,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.lg),

                      // Pin toggle with Star Icon
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          _isPinned ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: _isPinned
                              ? AppColors.star
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                        title: const Text('Закріпити зверху списку'),
                        value: _isPinned,
                        onChanged: (val) {
                          HapticHelper.light();
                          setState(() => _isPinned = val);
                        },
                      ),
                      const SizedBox(height: AppDimensions.xl),
                    ],
                  ),
                ),
              ),

              // Bottom Actions: Save & Delete
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppDimensions.md),
                  child: Row(
                    children: [
                      if (isEditing) ...[
                        IconButton.outlined(
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.priorityCritical),
                          onPressed: () {
                            HapticHelper.heavy();
                            context
                                .read<TaskCubit>()
                                .deleteTask(widget.initialTask!.id);
                            Navigator.of(context).pop();
                          },
                        ),
                        const SizedBox(width: AppDimensions.md),
                      ],
                      Expanded(
                        child: CustomButton(
                          label: isEditing ? 'Зберегти зміни' : 'Створити завдання',
                          icon: isEditing ? Icons.save : Icons.add_task,
                          onPressed: _save,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
