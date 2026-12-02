import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/auth/account.dart';

/// Which part of the house an entry is about. Worked out from the action
/// wording ("Recorded donation", "Moved room"…), so new actions land in a
/// sensible area without any change here.
enum ActivityArea {
  security('Logins & security', 'Logins', Icons.shield_outlined,
      AppColors.blush, AppColors.attention),
  residents('Residents', 'Residents', Icons.people_outline_rounded,
      AppColors.sage, AppColors.forest),
  care('Health & care', 'Care', Icons.medical_services_outlined,
      AppColors.blush, AppColors.attention),
  rooms('Rooms & beds', 'Rooms', Icons.bed_outlined, AppColors.mist,
      AppColors.info),
  visitors('Visitors', 'Visitors', Icons.how_to_reg_outlined, AppColors.sage,
      AppColors.primary),
  donations('Donations', 'Donations', Icons.volunteer_activism_outlined,
      AppColors.sand, AppColors.goldDeep),
  team('Team & staff', 'Team', Icons.groups_2_outlined, AppColors.mist,
      AppColors.info),
  events('Events & updates', 'Events', Icons.celebration_outlined,
      AppColors.sand, AppColors.goldDeep),
  other('Other', 'Other', Icons.history_rounded, AppColors.neutralSoft,
      AppColors.textSecondary);

  const ActivityArea(
      this.label, this.short, this.icon, this.tint, this.accent);

  final String label;
  final String short;
  final IconData icon;
  final Color tint;
  final Color accent;

  static final _cache = <String, ActivityArea>{};

  static ActivityArea of(ActivityEntry e) =>
      _cache.putIfAbsent(e.action, () => _classify(e.action.toLowerCase()));

  static ActivityArea _classify(String a) {
    bool any(List<String> words) => words.any(a.contains);
    // Order matters: "Updated their profile" is team, "Set their PIN" is
    // security, "Moved room" is rooms (not residents).
    if (any(['pin', 'login', 'role', 'signed in', 'sign in', 'access'])) {
      return security;
    }
    if (any(['room', 'bed'])) return rooms;
    if (any(['donation', 'donor', 'gift', 'sponsor', 'thank'])) {
      return donations;
    }
    if (any(['visit', 'guest', 'checked in', 'checked out'])) return visitors;
    if (any([
      'medicine', 'dose', 'round', 'vital', 'condition', 'health',
      'appointment', 'hospital', 'handover', 'stock', 'allerg', 'care plan',
    ])) {
      return care;
    }
    if (any(['staff', 'request', 'profile', 'team'])) return team;
    if (any(['event', 'update', 'album', 'photo album', 'gallery'])) {
      return events;
    }
    if (any([
      'admit', 'resident', 'leaving', 'welcomed back', 'papers',
      'document', 'belonging', 'journey',
    ])) {
      return residents;
    }
    return other;
  }
}

/// Things worth a second look in an audit: something taken away, or a
/// change to who can get into the app.
bool isSensitive(ActivityEntry e) {
  final a = e.action.toLowerCase();
  return ActivityArea.of(e) == ActivityArea.security ||
      a.contains('remov') ||
      a.contains('delet') ||
      a.contains('turned off') ||
      a.contains('recorded leaving');
}

/// A short tag for sensitive entries ("Removed", "Access").
String? sensitiveTag(ActivityEntry e) {
  final a = e.action.toLowerCase();
  if (a.contains('remov') || a.contains('delet')) return 'Removed';
  if (a.contains('recorded leaving')) return 'Left the home';
  if (ActivityArea.of(e) == ActivityArea.security) return 'Access';
  if (a.contains('turned off')) return 'Turned off';
  return null;
}

/// The period the log is showing.
enum ActivityPeriod {
  today('Today'),
  yesterday('Yesterday'),
  week('Last 7 days'),
  month('Last 30 days'),
  day('Pick a day');

  const ActivityPeriod(this.label);
  final String label;

  /// [from, to) for this period; [picked] is used by [day].
  (DateTime, DateTime) range(DateTime now, DateTime picked) {
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    return switch (this) {
      ActivityPeriod.today => (today, tomorrow),
      ActivityPeriod.yesterday =>
        (today.subtract(const Duration(days: 1)), today),
      ActivityPeriod.week => (today.subtract(const Duration(days: 6)), tomorrow),
      ActivityPeriod.month =>
        (today.subtract(const Duration(days: 29)), tomorrow),
      ActivityPeriod.day => (
          DateTime(picked.year, picked.month, picked.day),
          DateTime(picked.year, picked.month, picked.day + 1)
        ),
    };
  }
}
