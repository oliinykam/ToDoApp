import 'package:flutter/material.dart';

/// Palette of curated colors for the To-Do application (Light Theme focused).
class AppColors {
  AppColors._();

  // Primary Brand Colors
  static const Color primary = Color(0xFF2563EB); // Modern Royal Blue
  static const Color primaryLight = Color(0xFF60A5FA);
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color primaryContainer = Color(0xFFEFF6FF);
  static const Color onPrimary = Colors.white;

  // Secondary Accent Colors
  static const Color secondary = Color(0xFF0D9488); // Teal
  static const Color secondaryContainer = Color(0xFFF0FDFA);
  static const Color onSecondary = Colors.white;

  // Neutral Backgrounds & Surfaces (Light Mode)
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF1F5F9);
  static const Color cardColor = Color(0xFFFFFFFF);

  // Borders & Dividers
  static const Color outline = Color(0xFFE2E8F0);
  static const Color outlineVariant = Color(0xFFCBD5E1);
  static const Color divider = Color(0xFFE2E8F0);

  // Text Hierarchies (Light Mode)
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  // Dark Slate Palette (Dark Mode)
  static const Color darkPrimary = Color(0xFF3B82F6);
  static const Color darkPrimaryContainer = Color(0xFF1E3A8A);
  static const Color darkOnPrimaryContainer = Color(0xFFDBEAFE);
  static const Color darkSecondary = Color(0xFF2DD4BF);
  static const Color darkSecondaryContainer = Color(0xFF134E4A);
  static const Color darkOnSecondaryContainer = Color(0xFFCCFBF1);

  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkSurfaceVariant = Color(0xFF334155);
  static const Color darkCardColor = Color(0xFF1E293B);

  static const Color darkOutline = Color(0xFF334155);
  static const Color darkOutlineVariant = Color(0xFF475569);
  static const Color darkDivider = Color(0xFF334155);

  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF64748B);

  // 4 Priority Levels
  static const Color priorityCritical = Color(0xFFDC2626);
  static const Color priorityCriticalBg = Color(0xFFFEE2E2);

  static const Color priorityHigh = Color(0xFFEA580C);
  static const Color priorityHighBg = Color(0xFFFFEDD5);

  static const Color priorityMedium = Color(0xFFD97706);
  static const Color priorityMediumBg = Color(0xFFFEF3C7);

  static const Color priorityLow = Color(0xFF64748B);
  static const Color priorityLowBg = Color(0xFFF1F5F9);

  // Status Colors
  static const Color overdue = Color(0xFFEF4444);
  static const Color overdueBg = Color(0xFFFEE2E2);

  static const Color completed = Color(0xFF10B981);
  static const Color completedBg = Color(0xFFD1FAE5);

  static const Color syncSynced = Color(0xFF10B981);
  static const Color syncPending = Color(0xFFF59E0B);
  static const Color syncOffline = Color(0xFF94A3B8);

  // Star / Pin Colors
  static const Color star = Color(0xFFF59E0B);
  static const Color starInactive = Color(0xFFCBD5E1);

  // Project Tag Default Colors
  static const List<Color> categoryPalette = [
    Color(0xFF2563EB), // Blue
    Color(0xFF7C3AED), // Purple
    Color(0xFF059669), // Emerald Green
    Color(0xFFEA580C), // Orange
    Color(0xFFDB2777), // Pink
    Color(0xFF0891B2), // Cyan
    Color(0xFF4F46E5), // Indigo
    Color(0xFFD97706), // Amber
  ];

  /// Returns foreground color for priority
  static Color getPriorityColor(String priority, {bool isDark = false}) {
    if (isDark) {
      switch (priority.toLowerCase()) {
        case 'critical':
          return const Color(0xFFF87171);
        case 'high':
          return const Color(0xFFFB923C);
        case 'medium':
          return const Color(0xFFFBBF24);
        case 'low':
        default:
          return darkTextSecondary;
      }
    }
    switch (priority.toLowerCase()) {
      case 'critical':
        return priorityCritical;
      case 'high':
        return priorityHigh;
      case 'medium':
        return priorityMedium;
      case 'low':
      default:
        return priorityLow;
    }
  }

  /// Returns background tint for priority badge
  static Color getPriorityBgColor(String priority, {bool isDark = false}) {
    if (isDark) {
      return getPriorityColor(priority, isDark: true).withValues(alpha: 0.16);
    }
    switch (priority.toLowerCase()) {
      case 'critical':
        return priorityCriticalBg;
      case 'high':
        return priorityHighBg;
      case 'medium':
        return priorityMediumBg;
      case 'low':
      default:
        return priorityLowBg;
    }
  }
}
