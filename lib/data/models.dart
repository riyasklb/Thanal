import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The populations Gandhibhavan cares for. Drives icons, tints and which
/// profile sections appear (e.g. Legal & custody only for children).
enum CareType {
  children('Children', 'Child', Icons.child_care_outlined, AppColors.sand,
      AppColors.goldDeep),
  elders('Elders', 'Elder', Icons.elderly_outlined, AppColors.sage,
      AppColors.primary),
  palliative('Palliative', 'Palliative care', Icons.healing_outlined,
      AppColors.blush, AppColors.attention),
  specialNeeds('Special needs', 'Special needs', Icons.accessible_outlined,
      AppColors.mist, AppColors.info),
  recovery('Recovery', 'De-addiction', Icons.self_improvement_outlined,
      AppColors.sage, AppColors.forest),
  women('Women', 'Women’s care', Icons.woman_outlined, AppColors.sand,
      AppColors.warning);

  const CareType(this.label, this.singular, this.icon, this.tint, this.accent);

  final String label;
  final String singular;
  final IconData icon;
  final Color tint;
  final Color accent;

  bool get isMinor => this == CareType.children;
  bool get tracksVitals => this != CareType.children;
}

@immutable
class CareHome {
  const CareHome({
    required this.id,
    required this.name,
    required this.shortName,
    required this.careType,
    required this.residents,
    required this.capacity,
    required this.staffOnDuty,
    this.inHospital = 0,
    this.onLeave = 0,
  });

  final String id;
  final String name;
  final String shortName;
  final CareType careType;
  final int residents;
  final int capacity;
  final int staffOnDuty;
  final int inHospital;
  final int onLeave;

  int get present => residents - inHospital - onLeave;
  double get occupancy => residents / capacity;
}

enum ResidentStatus {
  present('In home', AppColors.success, AppColors.successSoft),
  hospital('In hospital', AppColors.attention, AppColors.attentionSoft),
  leave('On leave', AppColors.info, AppColors.infoSoft);

  const ResidentStatus(this.label, this.color, this.background);

  final String label;
  final Color color;
  final Color background;
}

enum Mobility {
  independent('Independent', Icons.directions_walk_rounded),
  assisted('Needs assistance', Icons.elderly_rounded),
  wheelchair('Wheelchair', Icons.accessible_rounded),
  bedridden('Bedridden', Icons.airline_seat_flat_outlined);

  const Mobility(this.label, this.icon);

  final String label;
  final IconData icon;
}

@immutable
class Medication {
  const Medication({
    required this.name,
    required this.dose,
    required this.time,
    this.given = false,
  });

  final String name;
  final String dose;
  final TimeOfDay time;
  final bool given;
}

@immutable
class Vitals {
  const Vitals({
    required this.bloodPressure,
    required this.sugar,
    required this.pulse,
    required this.spo2,
    required this.takenAt,
  });

  final String bloodPressure;
  final String sugar;
  final int pulse;
  final int spo2;
  final DateTime takenAt;
}

@immutable
class CareGoal {
  const CareGoal({required this.title, required this.progress});

  final String title;

  /// 0.0 – 1.0
  final double progress;
}

@immutable
class LegalInfo {
  const LegalInfo({
    required this.authority,
    required this.caseNumber,
    required this.status,
    required this.nextHearing,
    this.guardian,
  });

  final String authority;
  final String caseNumber;
  final String status;
  final DateTime nextHearing;
  final String? guardian;
}

@immutable
class Contact {
  const Contact({
    required this.name,
    required this.relation,
    required this.phoneLast4,
  });

  final String name;
  final String relation;

  /// Only the last four digits are ever shown in the UI.
  final String phoneLast4;
}

@immutable
class Resident {
  const Resident({
    required this.id,
    required this.fullName,
    required this.age,
    required this.gender,
    required this.careType,
    required this.homeId,
    required this.room,
    required this.admittedOn,
    required this.status,
    required this.mobility,
    required this.bloodGroup,
    required this.diet,
    required this.caseWorker,
    this.allergies = const [],
    this.conditions = const [],
    this.medications = const [],
    this.goals = const [],
    this.contacts = const [],
    this.vitals,
    this.legal,
    this.timeline = const [],
  });

  final String id;
  final String fullName;
  final int age;
  final String gender;
  final CareType careType;
  final String homeId;
  final String room;
  final DateTime admittedOn;
  final ResidentStatus status;
  final Mobility mobility;
  final String bloodGroup;
  final String diet;
  final String caseWorker;
  final List<String> allergies;
  final List<String> conditions;
  final List<Medication> medications;
  final List<CareGoal> goals;
  final List<Contact> contacts;
  final Vitals? vitals;
  final LegalInfo? legal;
  final List<ActivityItem> timeline;

  /// Children are shown as first name + initial in lists (identity
  /// protection); adults by full name.
  String get displayName {
    if (!careType.isMinor) return fullName;
    final parts = fullName.split(' ');
    return parts.length > 1 ? '${parts.first} ${parts.last[0]}.' : fullName;
  }
}

enum Urgency {
  overdue('Overdue', AppColors.attention, AppColors.attentionSoft),
  today('Today', AppColors.warning, AppColors.warningSoft),
  upcoming('Upcoming', AppColors.info, AppColors.infoSoft);

  const Urgency(this.label, this.color, this.background);

  final String label;
  final Color color;
  final Color background;
}

enum AttentionAction { medicationRound }

@immutable
class AttentionItem {
  const AttentionItem({
    required this.title,
    required this.detail,
    required this.urgency,
    required this.icon,
    required this.when,
    this.homeId,
    this.residentId,
    this.action,
  });

  final String title;
  final String detail;
  final Urgency urgency;
  final IconData icon;
  final String when;
  final String? homeId;
  final String? residentId;
  final AttentionAction? action;
}

enum EventKind {
  medical(Icons.medical_services_outlined, AppColors.attention),
  therapy(Icons.accessibility_new_rounded, AppColors.info),
  visit(Icons.groups_outlined, AppColors.primary),
  legal(Icons.gavel_rounded, AppColors.goldDeep),
  community(Icons.spa_outlined, AppColors.success),
  counselling(Icons.forum_outlined, AppColors.warning);

  const EventKind(this.icon, this.color);

  final IconData icon;
  final Color color;
}

@immutable
class ScheduleEvent {
  const ScheduleEvent({
    required this.start,
    required this.minutes,
    required this.title,
    required this.detail,
    required this.kind,
    this.homeId,
  });

  final DateTime start;
  final int minutes;
  final String title;
  final String detail;
  final EventKind kind;
  final String? homeId;
}

enum ActivityKind {
  admission(Icons.person_add_alt_outlined),
  medication(Icons.medication_outlined),
  donation(Icons.volunteer_activism_outlined),
  visit(Icons.how_to_reg_outlined),
  note(Icons.edit_note_rounded),
  health(Icons.monitor_heart_outlined);

  const ActivityKind(this.icon);

  final IconData icon;
}

@immutable
class ActivityItem {
  const ActivityItem({
    required this.kind,
    required this.title,
    required this.detail,
    required this.at,
    this.homeId,
  });

  final ActivityKind kind;
  final String title;
  final String detail;
  final DateTime at;
  final String? homeId;
}
