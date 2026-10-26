import 'package:flutter/services.dart';

/// Helper for consistent tactile feedback across interactive components.
class HapticHelper {
  HapticHelper._();

  /// Light tap for button clicks and chip selection
  static void light() {
    HapticFeedback.lightImpact();
  }

  /// Medium tap for checkbox toggle and swipe activation
  static void medium() {
    HapticFeedback.mediumImpact();
  }

  /// Heavy impact for task completion or delete actions
  static void heavy() {
    HapticFeedback.heavyImpact();
  }

  /// Selection change feedback
  static void selection() {
    HapticFeedback.selectionClick();
  }
}
