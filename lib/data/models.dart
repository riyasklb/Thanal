import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The populations Gandhibhavan cares for. Drives icons, tints and which
/// profile sections appear (e.g. Legal & custody only for children).
enum CareType {
  children('Children', 'Child', Icons.child_care_outlined, AppColors.sand,
      AppColors.goldDeep),
  elders('Senior citizens', 'Senior citizen', Icons.elderly_outlined, AppColors.sage,
      AppColors.primary),
  palliative('Palliative', 'Palliative care', Icons.healing_outlined,
      AppColors.blush, AppColors.attention),
  specialNeeds('Differently-abled', 'Differently-abled', Icons.accessible_outlined,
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

/// The single house this app manages.
@immutable
class HouseInfo {
  const HouseInfo({
    required this.name,
    required this.place,
    required this.residents,
    required this.capacity,
    required this.staffOnDuty,
    required this.inHospital,
    required this.onLeave,
  });

  final String name;
  final String place;
  final int residents;
  final int capacity;
  final int staffOnDuty;
  final int inHospital;
  final int onLeave;

  int get atHome => residents - inHospital - onLeave;
}

enum ResidentStatus {
  present('In home', AppColors.success, AppColors.successSoft),
  hospital('In hospital', AppColors.attention, AppColors.attentionSoft),
  leave('On leave', AppColors.info, AppColors.infoSoft),
  left('Left the home', AppColors.textSecondary, AppColors.neutralSoft);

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
/// One scheduled dose of a medicine — what the round shows at a time.
/// Built from a [MedicinePlan]; a medicine taken at 8 AM and 8 PM gives two.
class Medication {
  const Medication({
    required this.name,
    required this.dose,
    required this.time,
    this.purpose,
    this.instructions = '',
    this.form = MedicineForm.tablet,
    this.planId,
  });

  final String name;
  final String dose;
  final TimeOfDay time;
  final String? purpose;

  /// e.g. "After food".
  final String instructions;
  final MedicineForm form;
  final String? planId;
}

enum MedicineForm {
  tablet('Tablet', 'tablets', Icons.medication_outlined),
  capsule('Capsule', 'capsules', Icons.medication_outlined),
  syrup('Syrup', 'doses', Icons.local_drink_outlined),
  injection('Injection', 'doses', Icons.vaccines_outlined),
  drops('Drops', 'doses', Icons.water_drop_outlined),
  inhaler('Inhaler', 'doses', Icons.air_rounded),
  ointment('Ointment', 'doses', Icons.back_hand_outlined),
  other('Other', 'doses', Icons.medical_services_outlined);

  const MedicineForm(this.label, this.unit, this.icon);
  final String label;

  /// What stock is counted in — one comes off for each dose given, so
  /// liquids are counted in doses, not ml.
  final String unit;
  final IconData icon;
}

/// A medicine on a resident's chart: what, how much, when, and for how long.
/// Stopped medicines stay on the chart (greyed) so the history is kept.
@immutable
class MedicinePlan {
  const MedicinePlan({
    required this.id,
    required this.name,
    required this.startOn,
    this.dose = '',
    this.form = MedicineForm.tablet,
    this.times = const [],
    this.asNeeded = false,
    this.instructions = '',
    this.purpose = '',
    this.prescribedBy = '',
    this.endOn,
    this.stoppedOn,
    this.stopReason = '',
    this.prescriptionDocId,
    this.addedAt,
  });

  final String id;
  final String name;
  final String dose;
  final MedicineForm form;

  /// When it was put on the chart. Doses due before this on the first day
  /// were never expected, so they are not counted as missed.
  final DateTime? addedAt;

  /// Whether the dose at [t] on [day] was expected.
  bool expected(DateTime day, TimeOfDay t) {
    if (!activeOn(day)) return false;
    final a = addedAt;
    if (a == null) return true;
    final due = DateTime(day.year, day.month, day.day, t.hour, t.minute);
    return !due.isBefore(a.subtract(const Duration(minutes: 30)));
  }

  /// Sorted, earliest first. Empty for a when-needed (SOS) medicine.
  final List<TimeOfDay> times;
  final bool asNeeded;
  final String instructions;
  final String purpose;
  final String prescribedBy;
  final DateTime startOn;

  /// Last day of a short course (antibiotics etc.). Null = ongoing.
  final DateTime? endOn;
  final DateTime? stoppedOn;
  final String stopReason;
  final String? prescriptionDocId;

  bool get isNew => id.isEmpty;
  String get label => dose.isEmpty ? name : '$name $dose';
  int get perDay => asNeeded ? 0 : times.length;

  static DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Given on [day]: started, not past its course, not stopped.
  bool activeOn(DateTime day) {
    final d = _d(day);
    if (d.isBefore(_d(startOn))) return false;
    if (endOn != null && d.isAfter(_d(endOn!))) return false;
    if (stoppedOn != null && !d.isBefore(_d(stoppedOn!))) return false;
    return true;
  }

  /// On the chart now (stopped ones and finished courses are history).
  bool currentOn(DateTime day) =>
      stoppedOn == null && (endOn == null || !_d(day).isAfter(_d(endOn!)));

  /// Days left in a course, counting today. Null when ongoing.
  int? daysLeft(DateTime now) =>
      endOn == null ? null : _d(endOn!).difference(_d(now)).inDays + 1;

  List<Medication> dosesOn(DateTime day) => asNeeded || !activeOn(day)
      ? const []
      : [
          for (final t in times)
            if (expected(day, t))
            Medication(
              name: name,
              dose: dose,
              time: t,
              purpose: purpose.isEmpty ? null : purpose,
              instructions: instructions,
              form: form,
              planId: id,
            ),
        ];

  /// A dose as given when needed, at [at].
  Medication doseAt(DateTime at) => Medication(
        name: name,
        dose: dose,
        time: TimeOfDay(hour: at.hour, minute: at.minute),
        purpose: purpose.isEmpty ? null : purpose,
        instructions: instructions,
        form: form,
        planId: id,
      );

  MedicinePlan copyWith({
    String? id,
    String? name,
    String? dose,
    MedicineForm? form,
    List<TimeOfDay>? times,
    bool? asNeeded,
    String? instructions,
    String? purpose,
    String? prescribedBy,
    DateTime? startOn,
    DateTime? Function()? endOn,
    DateTime? Function()? stoppedOn,
    String? stopReason,
    String? Function()? prescriptionDocId,
  }) =>
      MedicinePlan(
        id: id ?? this.id,
        name: name ?? this.name,
        dose: dose ?? this.dose,
        form: form ?? this.form,
        times: times ?? this.times,
        asNeeded: asNeeded ?? this.asNeeded,
        instructions: instructions ?? this.instructions,
        purpose: purpose ?? this.purpose,
        prescribedBy: prescribedBy ?? this.prescribedBy,
        startOn: startOn ?? this.startOn,
        endOn: endOn == null ? this.endOn : endOn(),
        stoppedOn: stoppedOn == null ? this.stoppedOn : stoppedOn(),
        stopReason: stopReason ?? this.stopReason,
        prescriptionDocId: prescriptionDocId == null
            ? this.prescriptionDocId
            : prescriptionDocId(),
        addedAt: addedAt,
      );
}

enum ConditionSeverity {
  mild('Mild', AppColors.success, AppColors.successSoft),
  moderate('Moderate', AppColors.warning, AppColors.warningSoft),
  severe('Severe', AppColors.attention, AppColors.attentionSoft);

  const ConditionSeverity(this.label, this.color, this.background);

  final String label;
  final Color color;
  final Color background;
}

@immutable
class MedicalCondition {
  const MedicalCondition({
    required this.id,
    required this.name,
    required this.severity,
    required this.since,
    this.notes = '',
    this.active = true,
    this.by,
  });

  /// Login id of the person who recorded it (null on old records).
  final String? by;

  final String id;
  final String name;
  final ConditionSeverity severity;
  final DateTime since;
  final String notes;
  final bool active;

  MedicalCondition copyWith({
    String? name,
    ConditionSeverity? severity,
    DateTime? since,
    String? notes,
    bool? active,
  }) =>
      MedicalCondition(
        id: id,
        name: name ?? this.name,
        severity: severity ?? this.severity,
        since: since ?? this.since,
        notes: notes ?? this.notes,
        active: active ?? this.active,
        by: by,
      );
}

/// One set of vital signs. Any reading may be missing.
@immutable
class Vitals {
  const Vitals({
    required this.takenAt,
    this.systolic,
    this.diastolic,
    this.sugar,
    this.pulse,
    this.spo2,
    this.weight,
    this.takenBy = 'Duty nurse',
    this.by,
  });

  /// Login id of the person who recorded it (null on old records).
  final String? by;

  final DateTime takenAt;
  final int? systolic;
  final int? diastolic;
  final int? sugar;
  final int? pulse;
  final int? spo2;
  final double? weight;
  final String takenBy;

  String get bloodPressure =>
      systolic == null ? '—' : '$systolic/${diastolic ?? '—'}';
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

enum IdProof {
  aadhaar('Aadhaar'),
  voterId('Voter ID'),
  rationCard('Ration card'),
  drivingLicence('Driving licence'),
  none('Not verified');

  const IdProof(this.label);

  final String label;
}

/// Someone cleared to visit a resident.
@immutable
class ApprovedVisitor {
  const ApprovedVisitor({
    required this.id,
    required this.name,
    required this.relation,
    required this.phoneLast4,
    required this.idProof,
    required this.approvedOn,
    this.idLast4 = '',
    this.isGuardian = false,
    this.by,
  });

  /// Who approved this person to visit (safeguarding).
  final String? by;

  final String id;
  final String name;
  final String relation;

  /// Only the last four digits are ever stored or shown.
  final String phoneLast4;
  final IdProof idProof;
  final String idLast4;
  final DateTime approvedOn;
  final bool isGuardian;
}

/// What an attachment is, so it can be shown and opened correctly.
enum AttachmentKind {
  photo('Photo', Icons.image_outlined),
  video('Video', Icons.videocam_outlined),
  document('Document', Icons.description_outlined);

  const AttachmentKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// A file kept in a resident's record — referral letters, CWC orders,
/// ID proof, medical papers, arrival photos and videos.
///
/// Files stay on the device in this prototype; a real backend would upload
/// them and keep only the URL here.
@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.category,
    required this.kind,
    required this.path,
    required this.name,
    required this.addedAt,
    this.sizeBytes = 0,
    this.by,
    this.title = '',
    this.docDate,
    this.expiresOn,
    this.notes = '',
    this.updatedBy,
  });

  /// What it is, in words: "Discharge summary — Taluk Hospital".
  final String title;

  /// The date written on the paper (not when it was added).
  final DateTime? docDate;

  /// When it runs out (medical fitness certificate, court order…).
  final DateTime? expiresOn;
  final String notes;

  /// Who last changed the details.
  final String? updatedBy;

  /// The title, or the kind of paper when there is none.
  String get label => title.trim().isEmpty ? category : title.trim();

  bool expiredOn(DateTime now) =>
      expiresOn != null && expiresOn!.isBefore(DateTime(now.year, now.month, now.day));

  Attachment copyWith({
    String? category,
    String? title,
    DateTime? docDate,
    DateTime? expiresOn,
    bool clearDocDate = false,
    bool clearExpiry = false,
    String? notes,
  }) =>
      Attachment(
        id: id,
        category: category ?? this.category,
        kind: kind,
        path: path,
        name: name,
        addedAt: addedAt,
        sizeBytes: sizeBytes,
        by: by,
        title: title ?? this.title,
        docDate: clearDocDate ? null : docDate ?? this.docDate,
        expiresOn: clearExpiry ? null : expiresOn ?? this.expiresOn,
        notes: notes ?? this.notes,
        updatedBy: updatedBy,
      );

  /// Login id of the person who recorded it (null on old records).
  final String? by;

  final String id;

  /// e.g. "CWC order", "Police letter", "ID proof", "Arrival video".
  final String category;
  final AttachmentKind kind;
  final String path;
  final String name;
  final DateTime addedAt;
  final int sizeBytes;

  String get sizeLabel {
    if (sizeBytes <= 0) return '';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).round()} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

enum VisitPurpose {
  family('Family visit', Icons.family_restroom_outlined),
  medical('Medical', Icons.medical_services_outlined),
  official('Official', Icons.account_balance_outlined),
  volunteer('Volunteer', Icons.volunteer_activism_outlined),
  donor('Donor', Icons.card_giftcard_outlined);

  const VisitPurpose(this.label, this.icon);

  final String label;
  final IconData icon;
}

@immutable
class Visit {
  const Visit({
    required this.id,
    required this.residentId,
    required this.visitorName,
    required this.relation,
    required this.purpose,
    required this.checkIn,
    this.checkOut,
    this.notes = '',
    this.by,
    this.checkedOutBy,
    this.autoCheckedOut = false,
  });

  /// Who checked the visitor in, and who saw them out.
  final String? by;
  final String? checkedOutBy;

  /// Checked out by the house after the time limit, not by a person.
  final bool autoCheckedOut;

  final String id;
  final String residentId;
  final String visitorName;
  final String relation;
  final VisitPurpose purpose;
  final DateTime checkIn;
  final DateTime? checkOut;
  final String notes;

  bool get isActive => checkOut == null;
  Duration get duration => (checkOut ?? DateTime.now()).difference(checkIn);

  Visit copyWith({DateTime? checkOut, String? notes}) => Visit(
        id: id,
        residentId: residentId,
        visitorName: visitorName,
        relation: relation,
        purpose: purpose,
        checkIn: checkIn,
        checkOut: checkOut ?? this.checkOut,
        notes: notes ?? this.notes,
        by: by,
        checkedOutBy: checkedOutBy,
        autoCheckedOut: autoCheckedOut,
      );
}

@immutable
class Resident {
  const Resident({
    required this.id,
    required this.fullName,
    required this.dateOfBirth,
    required this.gender,
    required this.careType,
    required this.room,
    required this.admittedOn,
    required this.status,
    required this.mobility,
    required this.bloodGroup,
    required this.diet,
    required this.caseWorker,
    this.dobApproximate = false,
    this.photoUrl,
    this.nativePlace = '',
    this.language = 'Malayalam',
    this.allergies = const [],
    this.conditions = const [],
    this.medicines = const [],
    this.goals = const [],
    this.approvedVisitors = const [],
    this.visits = const [],
    this.vitalsHistory = const [],
    this.legal,
    this.timeline = const [],
    this.attachments = const [],
    this.belongings = const [],
    this.leftOn,
    this.exitKind,
    this.exitNotes = '',
    this.roomId,
    this.bedNo,
    this.admittedBy,
    this.papersNeeded = const [],
    this.papersUnavailable = const {},
  });

  /// Papers that should be on file (from the admission and care type).
  final List<String> papersNeeded;

  /// Papers that can't be had, with the reason ("No ID — found on the street").
  final Map<String, String> papersUnavailable;

  /// Login id of the person who admitted them (null on old records).
  final String? admittedBy;

  final String id;

  /// Their bed: a room in Rooms & beds and the bed number in it. Null when
  /// they don't have one yet (or have left). [room] is the readable label,
  /// e.g. "First floor · Dormitory 1 · Bed 23", kept by the database.
  final String? roomId;
  final int? bedNo;

  /// Lives here (or is away) but has no bed in a room yet.
  bool get needsBed => !hasLeft && roomId == null;

  /// Set once they have left the home (status [ResidentStatus.left]).
  final DateTime? leftOn;

  /// family · transferred · recovered · passed · absconded
  final String? exitKind;
  final String exitNotes;

  bool get hasLeft => status == ResidentStatus.left;

  /// A real photo — not the drawn placeholder shown until one is taken.
  bool get hasPhoto =>
      photoUrl != null && !photoUrl!.startsWith('https://api.dicebear.com/');
  final String fullName;
  final DateTime dateOfBirth;
  final bool dobApproximate;
  final String gender;
  final CareType careType;
  final String room;
  final DateTime admittedOn;
  final ResidentStatus status;
  final Mobility mobility;
  final String bloodGroup;
  final String diet;
  final String caseWorker;
  final String? photoUrl;
  final String nativePlace;
  final String language;
  final List<String> allergies;
  final List<MedicalCondition> conditions;
  /// The medicine chart, current and past.
  final List<MedicinePlan> medicines;

  /// Today's scheduled doses, earliest first — what the rounds give.
  List<Medication> get medications => medicationsOn(DateTime.now());

  List<Medication> medicationsOn(DateTime day) => [
        for (final m in medicines) ...m.dosesOn(day),
      ]..sort((a, b) => (a.time.hour * 60 + a.time.minute)
          .compareTo(b.time.hour * 60 + b.time.minute));

  /// Medicines on the chart right now (regular and when-needed).
  List<MedicinePlan> get currentMedicines {
    final now = DateTime.now();
    return [for (final m in medicines) if (m.currentOn(now)) m];
  }

  /// Stopped medicines and finished courses, newest first.
  List<MedicinePlan> get pastMedicines {
    final now = DateTime.now();
    return [for (final m in medicines) if (!m.currentOn(now)) m]
      ..sort((a, b) => (b.stoppedOn ?? b.endOn ?? b.startOn)
          .compareTo(a.stoppedOn ?? a.endOn ?? a.startOn));
  }

  final List<CareGoal> goals;
  final List<ApprovedVisitor> approvedVisitors;

  /// Newest first.
  final List<Visit> visits;

  /// Oldest first.
  final List<Vitals> vitalsHistory;
  final LegalInfo? legal;
  final List<ActivityItem> timeline;

  /// Documents, photos and videos on file.
  final List<Attachment> attachments;

  /// Property register — items and cash handed over on admission.
  final List<String> belongings;

  int ageOn(DateTime now) {
    var a = now.year - dateOfBirth.year;
    if (now.month < dateOfBirth.month ||
        (now.month == dateOfBirth.month && now.day < dateOfBirth.day)) {
      a--;
    }
    return a;
  }

  int get age => ageOn(DateTime.now());

  /// Anyone under 18 is shown as first name + initial in lists.
  bool get isMinor => age < 18;

  String get displayName {
    if (!isMinor) return fullName;
    final parts = fullName.split(' ');
    return parts.length > 1 ? '${parts.first} ${parts.last[0]}.' : fullName;
  }

  String get firstName => fullName.split(' ').first;

  List<MedicalCondition> get activeConditions =>
      conditions.where((c) => c.active).toList();

  Vitals? get vitals => vitalsHistory.isEmpty ? null : vitalsHistory.last;

  Visit? get activeVisit {
    for (final v in visits) {
      if (v.isActive) return v;
    }
    return null;
  }

  Visit? get lastVisit => visits.isEmpty ? null : visits.first;

  /// Days until the next birthday (0 = today).
  /// Days until the next birthday. When the birth date is only an
  /// estimate (age guessed at admission) there is no real birthday to
  /// celebrate, so this returns a large number and birthday features skip it.
  int daysToBirthday(DateTime now) {
    if (dobApproximate) return 9999;
    final today = DateTime(now.year, now.month, now.day);
    var next = DateTime(now.year, dateOfBirth.month, dateOfBirth.day);
    if (next.isBefore(today)) {
      next = DateTime(now.year + 1, dateOfBirth.month, dateOfBirth.day);
    }
    return next.difference(today).inDays;
  }

  Resident copyWith({
    String? room,
    String? roomId,
    int? bedNo,
    ResidentStatus? status,
    String? photoUrl,
    Mobility? mobility,
    String? bloodGroup,
    String? diet,
    List<String>? allergies,
    List<MedicalCondition>? conditions,
    List<MedicinePlan>? medicines,
    List<ApprovedVisitor>? approvedVisitors,
    List<Visit>? visits,
    List<Vitals>? vitalsHistory,
    List<ActivityItem>? timeline,
    List<Attachment>? attachments,
  }) =>
      Resident(
        id: id,
        fullName: fullName,
        dateOfBirth: dateOfBirth,
        dobApproximate: dobApproximate,
        gender: gender,
        careType: careType,
        room: room ?? this.room,
        roomId: roomId ?? this.roomId,
        bedNo: bedNo ?? this.bedNo,
        admittedBy: admittedBy,
        papersNeeded: papersNeeded,
        papersUnavailable: papersUnavailable,
        admittedOn: admittedOn,
        status: status ?? this.status,
        mobility: mobility ?? this.mobility,
        bloodGroup: bloodGroup ?? this.bloodGroup,
        diet: diet ?? this.diet,
        caseWorker: caseWorker,
        photoUrl: photoUrl ?? this.photoUrl,
        nativePlace: nativePlace,
        language: language,
        allergies: allergies ?? this.allergies,
        conditions: conditions ?? this.conditions,
        medicines: medicines ?? this.medicines,
        goals: goals,
        approvedVisitors: approvedVisitors ?? this.approvedVisitors,
        visits: visits ?? this.visits,
        vitalsHistory: vitalsHistory ?? this.vitalsHistory,
        legal: legal,
        timeline: timeline ?? this.timeline,
        attachments: attachments ?? this.attachments,
        belongings: belongings,
        leftOn: leftOn,
        exitKind: exitKind,
        exitNotes: exitNotes,
      );
}

// ------------------------------------------------------------- AI alerts

enum AlertSeverity {
  critical('Critical', AppColors.attention, AppColors.attentionSoft, 0),
  high('High', Color(0xFFB5663A), Color(0xFFF6E6DA), 1),
  medium('Medium', AppColors.warning, AppColors.warningSoft, 2),
  low('Low', AppColors.info, AppColors.infoSoft, 3),
  info('Info', AppColors.success, AppColors.successSoft, 4);

  const AlertSeverity(this.label, this.color, this.background, this.rank);

  final String label;
  final Color color;
  final Color background;
  final int rank;
}

enum AlertKind {
  allergyConflict(Icons.medication_liquid_outlined, 'Record vitals'),
  lowOxygen(Icons.air_rounded, 'Record vitals'),
  bloodPressure(Icons.favorite_border_rounded, 'Record vitals'),
  bloodSugar(Icons.water_drop_outlined, 'Record vitals'),
  weightLoss(Icons.monitor_weight_outlined, 'Record vitals'),
  vitalsOverdue(Icons.timer_outlined, 'Record vitals'),
  noVisitors(Icons.diversity_1_outlined, 'Plan a visit'),
  birthday(Icons.cake_outlined, 'Plan celebration');

  const AlertKind(this.icon, this.actionLabel);

  final IconData icon;
  final String actionLabel;
}

/// An insight produced by the alerts service from a resident's records.
@immutable
class AiAlert {
  const AiAlert({
    required this.id,
    required this.residentId,
    required this.kind,
    required this.severity,
    required this.title,
    required this.message,
    required this.evidence,
    required this.createdAt,
  });

  final String id;
  final String residentId;
  final AlertKind kind;
  final AlertSeverity severity;
  final String title;
  final String message;

  /// The data points behind the alert — shown under "Why am I seeing this?"
  final List<String> evidence;
  final DateTime createdAt;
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
    this.residentId,
    this.action,
    this.actionLabel,
    this.open,
  });

  final String title;
  final String detail;
  final Urgency urgency;
  final IconData icon;
  final String when;
  final String? residentId;
  final AttentionAction? action;

  /// The button's word: Start, Update, Back home, Count…
  final String? actionLabel;

  /// Opens the screen where it gets done.
  final void Function(BuildContext context)? open;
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
  });

  final DateTime start;
  final int minutes;
  final String title;
  final String detail;
  final EventKind kind;
}

enum ActivityKind {
  admission(Icons.person_add_alt_outlined),
  medication(Icons.medication_outlined),
  donation(Icons.volunteer_activism_outlined),
  visit(Icons.how_to_reg_outlined),
  note(Icons.edit_note_rounded),
  health(Icons.monitor_heart_outlined),

  /// Someone changed their details (name, date of birth, care type…).
  edit(Icons.manage_accounts_outlined);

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
    this.by,
  });

  /// Login id of the person who recorded it (null on old records).
  final String? by;

  final ActivityKind kind;
  final String title;
  final String detail;
  final DateTime at;
}

enum MomentKind { photos, videos, brand, events, homes }

@immutable
class Moment {
  const Moment({
    required this.kind,
    required this.label,
    this.imageUrl,
    this.imageAlignment = Alignment.center,
  });

  final MomentKind kind;
  final String label;
  final String? imageUrl;
  final Alignment imageAlignment;

  IconData get icon => switch (kind) {
        MomentKind.photos => Icons.photo_outlined,
        MomentKind.videos => Icons.play_circle_outline_rounded,
        MomentKind.brand => Icons.spa_outlined,
        MomentKind.events => Icons.event_outlined,
        MomentKind.homes => Icons.apartment_rounded,
      };
}

/// What an update is about — its icon and picture on Home.
enum UpdateKind {
  news('News', Icons.campaign_outlined, 'assets/images/safe-shelter-home.webp'),
  health('Health', Icons.medical_services_outlined,
      'assets/images/926531490_1537441658218585_7656567779330461659_n.jpeg'),
  donation('Donation', Icons.volunteer_activism_outlined,
      'assets/images/925489309_977346291774209_6570145764664105641_n.jpeg'),
  event('Event', Icons.celebration_outlined,
      'assets/images/928326556_4557276274532090_8273556112245056116_n.jpeg'),
  staff('For staff', Icons.badge_outlined,
      'assets/images/926217806_1164421312806028_5049947036552117997_n.jpeg'),
  urgent('Important', Icons.priority_high_rounded,
      'assets/images/medical-care-home.webp');

  const UpdateKind(this.label, this.icon, this.image);
  final String label;
  final IconData icon;
  final String image;

  static UpdateKind from(Object? v) =>
      UpdateKind.values.where((k) => k.name == v).firstOrNull ?? UpdateKind.news;
}

/// An announcement on Home ("Latest Updates"), posted by staff.
@immutable
class HouseUpdate {
  const HouseUpdate({
    required this.title,
    required this.body,
    required this.at,
    this.id = '',
    this.kind = UpdateKind.news,
    this.pinned = false,
    this.by,
    this.updatedBy,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String body;

  /// When it was posted.
  final DateTime at;
  final UpdateKind kind;

  /// Stays at the top of the list (and on Home) until unpinned.
  final bool pinned;
  final String? by;
  final String? updatedBy;
  final DateTime? updatedAt;

  IconData get icon => kind.icon;
  String? get imageUrl => kind.image;
}

enum GalleryCategory {
  celebrations('Celebrations', Icons.celebration_outlined),
  events('Events & guests', Icons.emoji_events_outlined),
  dailyLife('Daily life', Icons.wb_sunny_outlined),
  care('Care', Icons.volunteer_activism_outlined),
  team('Our team', Icons.diversity_3_outlined),
  campus('Campus', Icons.apartment_rounded),
  news('In the news', Icons.newspaper_rounded);

  const GalleryCategory(this.label, this.icon);

  final String label;
  final IconData icon;
}

@immutable
class GalleryPhoto {
  const GalleryPhoto({
    required this.path,
    required this.title,
    required this.caption,
    required this.category,
    required this.aspectRatio,
    this.alignment = Alignment.center,
    this.credit = '',
  });

  /// Newspaper or magazine the clipping is from ("Mathrubhumi").
  final String credit;

  /// A press clipping or poster: shown whole, like paper, not cropped.
  bool get isPaper => category == GalleryCategory.news;

  final String path;
  final String title;
  final String caption;
  final GalleryCategory category;

  /// width / height of the original photo — drives the masonry layout.
  final double aspectRatio;

  /// Focus point when the photo is cropped.
  final Alignment alignment;
}
