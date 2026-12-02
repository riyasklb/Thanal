import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// What happened to a dose. No record = still pending.
enum DoseState {
  given('Given', Icons.check_circle_rounded, AppColors.primary, AppColors.successSoft),
  refused('Refused', Icons.do_not_disturb_on_outlined, AppColors.attention, AppColors.attentionSoft),
  held('Held', Icons.pause_circle_outline_rounded, AppColors.warning, AppColors.warningSoft),
  missed('Missed', Icons.error_outline_rounded, AppColors.attention, AppColors.attentionSoft);

  const DoseState(this.label, this.icon, this.color, this.background);
  final String label;
  final IconData icon;
  final Color color;
  final Color background;
}

@immutable
class DoseRecord {
  const DoseRecord({
    required this.residentId,
    required this.day,
    required this.medName,
    required this.due,
    required this.state,
    this.id = '',
    this.dose = '',
    this.note = '',
    this.byName = '',
    this.at,
  });

  final String id;

  /// Register number.
  final String residentId;
  final DateTime day;
  final String medName;
  final String dose;
  final TimeOfDay due;
  final DoseState state;
  final String note;
  final String byName;
  final DateTime? at;

  /// Identifies the dose: resident · day · medicine · time.
  String get key => doseKey(residentId, day, medName, due);
}

String doseKey(String residentId, DateTime day, String med, TimeOfDay due) =>
    '$residentId|${day.year}-${day.month}-${day.day}|$med|${due.hour}:${due.minute}';

@immutable
class MedStock {
  const MedStock({
    required this.residentId,
    required this.medName,
    required this.count,
    this.unit = 'tablets',
    this.updatedAt,
  });

  final String residentId;
  final String medName;
  final int count;
  final String unit;
  final DateTime? updatedAt;

  /// Days left at [perDay] doses a day.
  int daysLeft(int perDay) => perDay <= 0 ? 999 : count ~/ perDay;
}

@immutable
class HospitalTrip {
  const HospitalTrip({
    required this.id,
    required this.residentId,
    required this.hospital,
    required this.leftAt,
    this.reason = '',
    this.urgent = false,
    this.escort = '',
    this.expectedBack,
    this.returnedAt,
    this.outcome = '',
  });

  final String id;
  final String residentId;
  final String hospital;
  final String reason;
  final bool urgent;
  final String escort;
  final DateTime leftAt;
  final DateTime? expectedBack;
  final DateTime? returnedAt;
  final String outcome;

  bool get open => returnedAt == null;

  int daysAway(DateTime now) {
    final end = returnedAt ?? now;
    return DateTime(end.year, end.month, end.day)
        .difference(DateTime(leftAt.year, leftAt.month, leftAt.day))
        .inDays;
  }
}

enum AppointmentKind {
  doctor('Doctor visit', Icons.medical_services_outlined),
  hospital('Hospital OPD', Icons.local_hospital_outlined),
  lab('Lab test', Icons.biotech_outlined),
  eye('Eye check', Icons.visibility_outlined),
  dental('Dental', Icons.mood_outlined),
  therapy('Therapy', Icons.accessibility_new_rounded),
  counselling('Counselling', Icons.forum_outlined),
  other('Other', Icons.event_note_outlined);

  const AppointmentKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum AppointmentStatus {
  planned('Planned', AppColors.info, AppColors.infoSoft),
  done('Done', AppColors.success, AppColors.successSoft),
  missed('Missed', AppColors.attention, AppColors.attentionSoft),
  cancelled('Cancelled', AppColors.textSecondary, AppColors.neutralSoft);

  const AppointmentStatus(this.label, this.color, this.background);
  final String label;
  final Color color;
  final Color background;
}

@immutable
class CareAppointment {
  const CareAppointment({
    required this.id,
    required this.residentId,
    required this.kind,
    required this.at,
    this.title = '',
    this.place = '',
    this.withWhom = '',
    this.notes = '',
    this.status = AppointmentStatus.planned,
    this.outcome = '',
  });

  final String id;
  final String residentId;
  final AppointmentKind kind;
  final DateTime at;
  final String title;
  final String place;
  final String withWhom;
  final String notes;
  final AppointmentStatus status;
  final String outcome;

  String get label => title.trim().isEmpty ? kind.label : title.trim();

  bool overdue(DateTime now) =>
      status == AppointmentStatus.planned && at.isBefore(now);
}

/// Shift handover notes. Switched off for now: the Care screen, care
/// actions and notifications leave it out. The table and code stay, so
/// turning this back on is all it takes.
const bool handoverEnabled = false;

/// Medicine stock (counting strips, "running low" warnings, ordering).
/// Switched off for now: the medicine chart, the add-medicine form, Care
/// today and the Home bell leave it out, and it isn't loaded. The
/// `med_stock` table and the code stay, so turning this back on is all
/// it takes.
const bool medicineStockEnabled = false;

/// Care shifts: morning 6–2, evening 2–10, night 10–6.
enum Shift {
  morning('Morning', 6, 14, Icons.wb_sunny_outlined),
  evening('Evening', 14, 22, Icons.wb_twilight_rounded),
  night('Night', 22, 6, Icons.nights_stay_outlined);

  const Shift(this.label, this.from, this.to, this.icon);
  final String label;
  final int from;
  final int to;
  final IconData icon;

  String get hours => '${_h(from)}–${_h(to)}';

  static String _h(int h) => h == 0
      ? '12 AM'
      : h < 12
          ? '$h AM'
          : h == 12
              ? '12 PM'
              : '${h - 12} PM';

  static Shift at(DateTime t) => t.hour >= 6 && t.hour < 14
      ? morning
      : t.hour >= 14 && t.hour < 22
          ? evening
          : night;

  Shift get previous => switch (this) {
        morning => night,
        evening => morning,
        night => evening,
      };

  /// When the current run of this shift started.
  DateTime startOn(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (this == night && now.hour < 6) {
      return today.subtract(const Duration(hours: 2)); // 10 PM yesterday
    }
    return today.add(Duration(hours: from));
  }
}

@immutable
class HandoverNote {
  const HandoverNote({
    required this.id,
    required this.shift,
    required this.body,
    required this.at,
    this.urgent = false,
    this.residents = const [],
    this.authorName = '',
    this.seenBy = const [],
  });

  final String id;
  final Shift shift;
  final String body;
  final DateTime at;
  final bool urgent;

  /// Register numbers of residents this is about.
  final List<String> residents;
  final String authorName;
  final List<String> seenBy;
}

/// Why someone left the home.
enum ExitKind {
  family('Went home with family', 'A relative took them home',
      Icons.family_restroom_outlined, AppColors.success),
  transferred('Moved to another home or hospital', 'Transferred for long-term care',
      Icons.swap_horiz_rounded, AppColors.info),
  recovered('Discharged — living on their own', 'Well enough to live independently',
      Icons.directions_walk_rounded, AppColors.primary),
  passed('Passed away', 'Died at the home or in hospital',
      Icons.local_florist_outlined, AppColors.charcoal),
  absconded('Left without telling us', 'Not found — police informed',
      Icons.report_gmailerrorred_outlined, AppColors.attention);

  const ExitKind(this.label, this.hint, this.icon, this.color);
  final String label;
  final String hint;
  final IconData icon;
  final Color color;

  /// Paperwork to finish before closing the record.
  List<String> get checklist => switch (this) {
        family => const [
            'Relative’s ID proof checked and copied',
            'Undertaking / handover letter signed',
            'Belongings and cash returned',
            'Medicines and prescriptions handed over',
            'Panchayat / police informed if they were referred by them',
          ],
        transferred => const [
            'Transfer letter from the receiving home or hospital',
            'Medical summary and medicines sent with them',
            'Belongings sent or listed',
            'Referring authority informed',
          ],
        recovered => const [
            'Doctor’s fitness note',
            'Belongings and cash returned',
            'Contact number and address noted for follow-up',
          ],
        passed => const [
            'Doctor’s death confirmation',
            'Family / guardian informed',
            'Police informed (if required)',
            'Death certificate applied at the panchayat',
            'Last rites arranged',
            'Belongings handed to family or listed',
          ],
        absconded => const [
            'Searched the campus and nearby',
            'Police informed — GD / FIR number noted',
            'Family / guardian informed',
            'Photo and description shared',
          ],
      };
}
