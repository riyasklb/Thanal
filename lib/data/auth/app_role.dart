import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Who can do what in Thanal. The same rules live in the database (RLS),
/// so hiding a button here is for clarity — the server still says no.
enum AppRole {
  superAdmin('Super Admin', 'Everything, plus managers and the activity log',
      Icons.shield_outlined, AppColors.sand, AppColors.goldDeep),
  manager('Manager', 'Full access to every section; creates logins',
      Icons.admin_panel_settings_outlined, AppColors.sage, AppColors.forest),
  nurse('Nurse', 'Residents, health, admissions and family visits',
      Icons.medical_services_outlined, AppColors.blush, AppColors.attention),
  frontOffice('Front office', 'Visitors and donations; residents’ basic details',
      Icons.storefront_outlined, AppColors.mist, AppColors.info),
  staff('Staff', 'Contacts and care notes — coming later',
      Icons.badge_outlined, AppColors.neutralSoft, AppColors.textSecondary);

  const AppRole(this.label, this.summary, this.icon, this.tint, this.accent);

  final String label;
  final String summary;
  final IconData icon;
  final Color tint;
  final Color accent;

  /// Database name, e.g. `front_office`.
  String get key => switch (this) {
        superAdmin => 'super_admin',
        frontOffice => 'front_office',
        _ => name,
      };

  bool get _admin => this == superAdmin || this == manager;

  /// House overview: numbers, trends, what needs attention.
  bool get seesOverview => _admin;

  /// Care today: medicine rounds, handover, hospital, appointments.
  bool get seesCare => seesHealth;

  /// "Find anyone" across residents, donors and visitors they may see.
  bool get searchesPeople => this != staff;

  // ------------------------------------------------------------ Residents

  /// Resident list and profiles.
  bool get seesResidents => this != staff;

  /// Health tab, vitals, conditions, care plan, AI alerts, documents.
  bool get seesHealth => _admin || this == nurse;

  bool get canAdmit => _admin || this == nurse;

  // -------------------------------------------------------- Gate & funds

  bool get seesVisitors => this != staff;

  bool get seesDonations => _admin || this == frontOffice;

  // ---------------------------------------------------------------- Rooms

  /// Rooms & beds: free beds, who sleeps where (front office answers
  /// "is there space?").
  bool get seesRooms => seesResidents;

  /// Add, change, close or remove rooms.
  bool get managesRooms => _admin;

  /// Give someone a bed, or move them to another room.
  bool get movesResidents => seesHealth;

  // ---------------------------------------------------------------- Staff

  bool get canEditStaff => _admin;

  bool get canRemoveStaff => this == superAdmin;

  // ---------------------------------------------------------------- Admin

  bool get managesLogins => _admin;

  bool get seesActivity => this == superAdmin;

  /// Roles this person may hand out when creating a login.
  List<AppRole> get canGrant => switch (this) {
        superAdmin => const [superAdmin, manager, nurse, frontOffice],
        manager => const [nurse, frontOffice],
        _ => const [],
      };

  /// May this person change [other]'s login?
  bool canManage(AppRole other) => canGrant.contains(other);
}
