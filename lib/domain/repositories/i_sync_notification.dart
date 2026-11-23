/// Abstract contract for the sync manager.
abstract class ISyncManager {
  /// Flush all [sync_status = 'pending'] tasks to Firestore.
  /// Should be called when connectivity is restored.
  Future<void> syncPendingQueue(String userId);

  /// Schedule a debounced background sync for [userId].
  void scheduleSync(String userId, {bool projectsDirty = false});

  /// Subscribe to Firestore real-time updates and merge them into SQLite.
  /// Returns a cancel function.
  Future<void> Function() subscribeToCloudUpdates(String userId);

  /// Unsubscribe from any active Firestore updates.
  void unsubscribeFromCloudUpdates();

  /// Called when connectivity changes.
  void handleNetworkChange({required bool isOnline, required String userId});
}

/// Abstract contract for the notification service.
abstract class INotificationService {
  /// Initialise the notification plugin and request OS permissions.
  Future<bool> initialise();

  /// Schedule a local OS alarm for [taskId] at [scheduledAt].
  Future<void> scheduleReminder({
    required String reminderId,
    required String taskId,
    required String taskTitle,
    required DateTime scheduledAt,
  });

  /// Cancel all OS alarms associated with [taskId].
  Future<void> cancelRemindersForTask(String taskId);

  /// Cancel a single alarm by [reminderId].
  Future<void> cancelReminder(String reminderId);
}
