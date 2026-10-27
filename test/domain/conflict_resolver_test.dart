import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/usecases/conflict_resolver.dart';

void main() {
  group('ConflictResolver LWW Tests', () {
    final baseTime = DateTime.utc(2026, 10, 27, 10, 0, 0);

    test('resolve selects remote when remote updatedAt is newer', () {
      final local = TaskModel(
        id: 'task-1',
        title: 'Local Title',
        updatedAt: baseTime,
      );

      final remote = TaskModel(
        id: 'task-1',
        title: 'Remote Title',
        updatedAt: baseTime.add(const Duration(minutes: 5)),
      );

      final winner = ConflictResolver.resolve(local, remote);
      expect(winner.title, 'Remote Title');
      expect(winner.syncStatus, 'synced');
    });

    test('resolve selects local when local updatedAt is newer', () {
      final local = TaskModel(
        id: 'task-1',
        title: 'Local Title Newer',
        updatedAt: baseTime.add(const Duration(minutes: 10)),
      );

      final remote = TaskModel(
        id: 'task-1',
        title: 'Remote Title',
        updatedAt: baseTime,
      );

      final winner = ConflictResolver.resolve(local, remote);
      expect(winner.title, 'Local Title Newer');
      expect(winner.syncStatus, 'synced');
    });

    test('resolve gives remote preference on exact timestamp match (tie-breaker)', () {
      final local = TaskModel(
        id: 'task-1',
        title: 'Local Tie',
        updatedAt: baseTime,
      );

      final remote = TaskModel(
        id: 'task-1',
        title: 'Remote Tie Winner',
        updatedAt: baseTime,
      );

      final winner = ConflictResolver.resolve(local, remote);
      expect(winner.title, 'Remote Tie Winner');
    });

    test('isConflict detects simultaneous modifications since base', () {
      final isConf = ConflictResolver.isConflict(
        localUpdatedAt: baseTime.add(const Duration(minutes: 2)),
        remoteUpdatedAt: baseTime.add(const Duration(minutes: 4)),
        baseUpdatedAt: baseTime,
      );
      expect(isConf, true);

      final notConf = ConflictResolver.isConflict(
        localUpdatedAt: baseTime,
        remoteUpdatedAt: baseTime.add(const Duration(minutes: 4)),
        baseUpdatedAt: baseTime,
      );
      expect(notConf, false);
    });
  });
}
