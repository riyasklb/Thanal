import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Why a guest (not visiting a particular resident) comes to the house.
enum GuestPurpose {
  donateItems('Donate items', 'Rice, clothes, medicines…',
      Icons.inventory_2_outlined, AppColors.sand, AppColors.goldDeep),
  sponsorMeal('Sponsor a meal', 'Annadanam for a birthday or memorial',
      Icons.restaurant_outlined, AppColors.sage, AppColors.forest),
  celebrate('Celebrate with residents', 'Birthday, anniversary, festival',
      Icons.celebration_outlined, AppColors.blush, AppColors.attention),
  donateMoney('Donation', 'Cash, UPI or cheque',
      Icons.volunteer_activism_outlined, AppColors.sand, AppColors.goldDeep),
  volunteer('Volunteer', 'Care, teaching, cleaning, music',
      Icons.diversity_3_outlined, AppColors.mist, AppColors.info),
  groupVisit('Group visit', 'School, college, club, church',
      Icons.groups_outlined, AppColors.mist, AppColors.info),
  enquiry('Enquiry or tour', 'Wants to see the home or admit someone',
      Icons.help_outline_rounded, AppColors.neutralSoft, AppColors.textSecondary),
  official('Official visit', 'Government, police, auditor, media',
      Icons.badge_outlined, AppColors.neutralSoft, AppColors.charcoal);

  const GuestPurpose(this.label, this.hint, this.icon, this.tint, this.accent);
  final String label;
  final String hint;
  final IconData icon;
  final Color tint;
  final Color accent;

  /// Purposes where something is given — shown on check-out and thanked.
  bool get gives =>
      this == donateItems ||
      this == sponsorMeal ||
      this == donateMoney ||
      this == celebrate;

  bool get isGroup => this == groupVisit || this == volunteer;
}

String _n(int v) {
  final s = v.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

enum GuestStatus { expected, inHouse, done, cancelled }

enum MealSlot {
  breakfast('Breakfast', 7, 30),
  lunch('Lunch', 12, 30),
  dinner('Dinner', 19, 30);

  const MealSlot(this.label, this.hour, this.minute);
  final String label;
  final int hour;
  final int minute;
}

enum PayMode {
  cash('Cash'),
  upi('UPI'),
  cheque('Cheque'),
  bank('Bank transfer');

  const PayMode(this.label);
  final String label;
}

/// A guest or group visiting the house (donor, sponsor, volunteer…), either
/// booked in advance or walking in at the gate.
@immutable
class GuestVisit {
  const GuestVisit({
    required this.id,
    required this.name,
    required this.purpose,
    required this.status,
    this.passNo = 0,
    this.phone = '',
    this.organisation = '',
    this.groupSize = 1,
    this.expectedAt,
    this.checkIn,
    this.checkOut,
    this.occasion = '',
    this.meal,
    this.servings = 0,
    this.items = const [],
    this.amount = 0,
    this.payMode,
    this.receiptNo = '',
    this.activity = '',
    this.escort = '',
    this.photoConsent = false,
    this.notes = '',
    this.thanked = false,
    this.donorId,
    this.inPerson = true,
    this.reference = '',
    this.by,
    this.checkedInBy,
    this.checkedOutBy,
    this.receivedBy,
    this.autoCheckedOut = false,
  });

  /// Checked out by the house after the time limit, not by a person.
  final bool autoCheckedOut;

  /// Login ids, stamped by the database: who made the record, let them in,
  /// saw them out, and received what they gave.
  final String? by;
  final String? checkedInBy;
  final String? checkedOutBy;
  final String? receivedBy;

  final String id;
  final int passNo;

  /// Person, or the contact person of a group.
  final String name;

  /// Kept in full so the house can call and thank them (given with consent).
  final String phone;
  final String organisation;
  final int groupSize;
  final GuestPurpose purpose;
  final GuestStatus status;

  final DateTime? expectedAt;
  final DateTime? checkIn;
  final DateTime? checkOut;

  /// "Daughter's 10th birthday", "In memory of K. Raghavan".
  final String occasion;
  final MealSlot? meal;
  final int servings;
  final List<String> items;
  final int amount;
  final PayMode? payMode;
  final String receiptNo;
  final String activity;
  final String escort;

  /// Photos may be taken (never of children's faces) — given by in-charge.
  final bool photoConsent;
  final String notes;
  final bool thanked;

  /// Linked donor profile, if one was saved (with permission).
  final String? donorId;

  /// False for a gift that arrived without a visit (UPI, bank transfer,
  /// cheque by post, a shop delivering rice…). Never shown at the gate.
  final bool inPerson;

  /// UTR / cheque number, or how items came ("Shop delivery").
  final String reference;

  String get displayName =>
      organisation.isEmpty ? name : '$organisation${name.isEmpty ? '' : ' · $name'}';

  String get who => organisation.isNotEmpty ? organisation : name;

  Duration get duration =>
      (checkOut ?? DateTime.now()).difference(checkIn ?? DateTime.now());

  /// One line describing what they give or do.
  String get summary {
    final parts = <String>[
      if (meal != null)
        '${meal!.label}${servings > 0 ? ' for ${_n(servings)} residents' : ''}',
      if (items.isNotEmpty) items.join(', '),
      if (activity.isNotEmpty) activity,
      if (occasion.isNotEmpty) occasion,
    ];
    return parts.isEmpty ? purpose.label : parts.join(' · ');
  }

  GuestVisit copyWith({
    int? passNo,
    GuestStatus? status,
    DateTime? expectedAt,
    DateTime? checkIn,
    DateTime? checkOut,
    List<String>? items,
    int? amount,
    PayMode? payMode,
    String? receiptNo,
    String? escort,
    bool? photoConsent,
    String? notes,
    bool? thanked,
    int? servings,
    String? donorId,
  }) =>
      GuestVisit(
        id: id,
        passNo: passNo ?? this.passNo,
        name: name,
        phone: phone,
        organisation: organisation,
        groupSize: groupSize,
        purpose: purpose,
        status: status ?? this.status,
        expectedAt: expectedAt ?? this.expectedAt,
        checkIn: checkIn ?? this.checkIn,
        checkOut: checkOut ?? this.checkOut,
        occasion: occasion,
        meal: meal,
        servings: servings ?? this.servings,
        items: items ?? this.items,
        amount: amount ?? this.amount,
        payMode: payMode ?? this.payMode,
        receiptNo: receiptNo ?? this.receiptNo,
        activity: activity,
        escort: escort ?? this.escort,
        photoConsent: photoConsent ?? this.photoConsent,
        notes: notes ?? this.notes,
        by: by,
        checkedInBy: checkedInBy,
        checkedOutBy: checkedOutBy,
        receivedBy: receivedBy,
        autoCheckedOut: autoCheckedOut,
        thanked: thanked ?? this.thanked,
        donorId: donorId ?? this.donorId,
        inPerson: inPerson,
        reference: reference,
      );
}
