import 'package:flutter/material.dart';

import 'dob.dart';

import '../core/theme/app_colors.dart';
import 'models.dart';

/// How the person is on arrival — decides what happens first.
enum ArrivalCondition {
  stable('Stable', 'Can settle in today', Icons.sentiment_satisfied_alt_outlined,
      AppColors.success, AppColors.successSoft),
  doctorToday('Needs a doctor today', 'Wounds, fever, confusion, weakness…',
      Icons.medical_services_outlined, AppColors.warning, AppColors.warningSoft),
  hospitalNow('Send to hospital now', 'Emergency — arrange the ambulance',
      Icons.emergency_outlined, AppColors.attention, AppColors.attentionSoft);

  const ArrivalCondition(
      this.label, this.hint, this.icon, this.color, this.background);
  final String label;
  final String hint;
  final IconData icon;
  final Color color;
  final Color background;
}

/// Who brought the person in. Drives which fields and documents we ask for.
enum ArrivalSource {
  police('Police', Icons.local_police_outlined),
  cwc('CWC', Icons.gavel_rounded),
  hospital('Hospital', Icons.local_hospital_outlined),
  family('Family', Icons.family_restroom_outlined),
  panchayat('Panchayat', Icons.account_balance_outlined),
  court('Court / PO', Icons.balance_outlined),
  ngo('Another NGO', Icons.handshake_outlined),
  walkIn('Came alone', Icons.directions_walk_rounded);

  const ArrivalSource(this.label, this.icon);
  final String label;
  final IconData icon;

  /// Label for the "who" field, or null when there is nobody to name.
  String? get personLabel => switch (this) {
        police => 'Officer & police station',
        cwc => 'CWC / Child Protection Officer',
        hospital => 'Hospital & doctor',
        family => 'Relative who brought them',
        panchayat => 'Panchayat & member',
        court => 'Court or Protection Officer',
        ngo => 'Organisation & contact person',
        walkIn => null,
      };

  String get personHint => switch (this) {
        police => 'e.g. SI Rajesh, Pathanapuram PS',
        cwc => 'Child Welfare Committee, Kollam',
        hospital => 'e.g. Taluk Hospital, Dr. Anil',
        family => 'Name',
        panchayat => 'e.g. Pathanapuram GP, Ward 7 member',
        court => 'e.g. Protection Officer, Kollam',
        ngo => 'Name of the organisation',
        walkIn => '',
      };

  /// Reference number label, or null if this source has none.
  String? get referenceLabel => switch (this) {
        police => 'GD / FIR number',
        cwc => 'CWC order number',
        hospital => 'IP / referral number',
        court => 'Order number',
        panchayat => 'Letter number',
        _ => null,
      };
}

/// A document we ask for, depending on who arrives and how.
@immutable
class DocSlot {
  const DocSlot(this.category, this.hint, {this.mandatory = false});

  final String category;
  final String hint;

  /// Required by law or policy. Missing ones become follow-up tasks.
  final bool mandatory;
}

/// Mutable, in-progress admission. Survives closing the wizard (saved as
/// a draft in AppState) so an interrupted intake is never lost.
class AdmissionDraft {
  // 1 · Arrival
  CareType? careType;
  ArrivalSource? source;
  String broughtBy = '';
  String broughtByPhone = '';
  String reference = '';
  DateTime arrivedAt = DateTime.now();
  Set<String> reasons = {};
  String notes = '';

  // 2 · Person
  String? photoPath;
  bool nameUnknown = false;
  String fullName = '';
  String? gender;
  /// Date of birth: the full date when known (then birthdays show), else
  /// only the year or a guessed age.
  DobValue dob = const DobValue();
  String language = 'Malayalam';
  String nativePlace = '';
  String marks = '';

  // 3 · Health
  ArrivalCondition? condition;
  Mobility? mobility;
  Set<String> conditions = {};
  String allergies = '';
  String medicines = '';
  String bloodGroup = 'Unknown';
  String diet = 'Regular';

  // 4 · Documents & belongings
  List<Attachment> attachments = [];
  String idType = 'Aadhaar';
  String idLast4 = '';
  bool noBelongings = false;
  List<String> belongings = [];
  String cash = '';

  // 5 · Family, bed & confirm
  bool? hasFamily;
  String contactName = '';
  String contactRelation = '';
  String contactPhone = '';
  /// The chosen bed's label ("First floor · Dormitory 1 · Bed 23"), or
  /// "No bed yet" when the bed is decided later.
  String? bed;

  /// The chosen room and bed in Rooms & beds (null: decide later).
  String? roomId;
  int? bedNo;
  bool bedLater = false;

  /// Care type or gender changed: the bed must be chosen again.
  void clearBed() {
    bed = null;
    roomId = null;
    bedNo = null;
    bedLater = false;
  }

  String? approvedBy;

  int step = 0;

  bool get isEmpty =>
      careType == null && source == null && fullName.isEmpty && step == 0;

  String get displayName => nameUnknown || fullName.trim().isEmpty
      ? 'Unidentified ${gender == 'Female' ? 'woman' : gender == 'Male' ? 'man' : 'person'}'
      : fullName.trim();

  List<Attachment> filesFor(String category) =>
      attachments.where((a) => a.category == category).toList();

  /// Documents to ask for, in priority order.
  List<DocSlot> get docSlots {
    final type = careType;
    final src = source;
    return [
      if (type == CareType.children)
        const DocSlot('CWC order', 'Required to admit a child', mandatory: true),
      if (src == ArrivalSource.police)
        const DocSlot('Police letter', 'Letter or GD entry from the station',
            mandatory: true),
      if (src == ArrivalSource.hospital)
        const DocSlot('Hospital referral', 'Referral letter or discharge summary',
            mandatory: true),
      if (src == ArrivalSource.court)
        const DocSlot('Court / PO order', 'Order or Protection Officer letter',
            mandatory: true),
      if (src == ArrivalSource.family || src == ArrivalSource.panchayat)
        const DocSlot('Consent & undertaking',
            'Signed by the relative or panchayat member',
            mandatory: true),
      if (type == CareType.recovery)
        const DocSlot('Treatment consent', 'Signed by the person',
            mandatory: true),
      if (type != CareType.children)
        const DocSlot('Medical fitness certificate',
            'From a government doctor, if available'),
      const DocSlot('ID proof', 'Aadhaar, voter ID, ration card…'),
      if (type == CareType.children)
        const DocSlot('Age proof', 'Birth certificate or school record'),
      const DocSlot('Medical papers', 'Prescriptions, reports, discharge notes'),
    ];
  }

  /// Required documents that have no file yet.
  List<DocSlot> get missingRequired => [
        for (final s in docSlots)
          if (s.mandatory && filesFor(s.category).isEmpty) s,
      ];

  static const mediaCategory = 'Photos & videos';
}
