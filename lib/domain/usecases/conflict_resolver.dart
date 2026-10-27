import '../models/task_model.dart';

/// Resolves data conflicts between a local SQLite record and a Firestore snapshot.
///
/// Strategy: **Last-Write-Wins (LWW)** based on [updatedAt] UTC timestamp.
/// The version with the later [updatedAt] is kept; the other is discarded.
///
/// Future: expose conflicts to the user via [sync_status = 'conflict'] when
/// both versions differ significantly (title change + status change simultaneously).
class ConflictResolver {
  ConflictResolver._();

  /// Resolves a conflict between [local] and [remote] task versions.
  ///
  /// Returns the winner according to LWW, or [remote] when timestamps are equal.
  static TaskModel resolve(TaskModel local, TaskModel remote) {
    // Remote wins on tie (server timestamp is authoritative in case of clock skew).
    if (!local.updatedAt.isAfter(remote.updatedAt)) {
      return remote.copyWith(syncStatus: 'synced');
    }
    return local.copyWith(syncStatus: 'synced');
  }

  /// Returns true if [local] and [remote] represent a genuine conflict:
  /// both were independently modified since the last known-good [baseUpdatedAt].
  static bool isConflict({
    required DateTime localUpdatedAt,
    required DateTime remoteUpdatedAt,
    required DateTime baseUpdatedAt,
  }) {
    final localModified = localUpdatedAt.isAfter(baseUpdatedAt);
    final remoteModified = remoteUpdatedAt.isAfter(baseUpdatedAt);
    return localModified && remoteModified &&
        localUpdatedAt != remoteUpdatedAt;
  }
}
