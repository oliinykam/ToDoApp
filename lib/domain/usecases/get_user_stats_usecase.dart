import '../../data/repositories/analytics_repository.dart';

class UserStatsResult {
  final Map<DateTime, int> dailyActivity;
  final int streakDays;
  final Map<String, dynamic> overall;
  final List<Map<String, dynamic>> projectStats;
  final DateTime computedAt;

  const UserStatsResult({
    required this.dailyActivity,
    required this.streakDays,
    required this.overall,
    required this.projectStats,
    required this.computedAt,
  });
}

/// Use case for fetching aggregated user statistics with in-memory TTL caching.
class GetUserStatsUseCase {
  final AnalyticsRepository _analyticsRepository;
  final Duration _cacheTtl;

  UserStatsResult? _cachedResult;
  String? _cachedUserId;

  GetUserStatsUseCase({
    AnalyticsRepository? analyticsRepository,
    Duration cacheTtl = const Duration(minutes: 5),
  })  : _analyticsRepository = analyticsRepository ?? AnalyticsRepository(),
        _cacheTtl = cacheTtl;

  Future<UserStatsResult> execute(String userId, {bool forceRefresh = false}) async {
    final now = DateTime.now();

    if (!forceRefresh &&
        _cachedResult != null &&
        _cachedUserId == userId &&
        now.difference(_cachedResult!.computedAt) < _cacheTtl) {
      return _cachedResult!;
    }

    final daily = await _analyticsRepository.getDailyActivityMap(userId);
    final streak = await _analyticsRepository.getCurrentStreak(userId);
    final overall = await _analyticsRepository.getOverallStats(userId);
    final projects = await _analyticsRepository.getProjectStats(userId);

    final result = UserStatsResult(
      dailyActivity: daily,
      streakDays: streak,
      overall: overall,
      projectStats: projects,
      computedAt: now,
    );

    _cachedResult = result;
    _cachedUserId = userId;
    return result;
  }

  void invalidateCache() {
    _cachedResult = null;
    _cachedUserId = null;
  }
}
