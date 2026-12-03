import 'package:flutter/material.dart';

/// Who the donor is — a person, a family, or an organisation/group.
enum DonorKind {
  person('Person', Icons.person_outline_rounded),
  family('Family', Icons.family_restroom_outlined),
  organisation('Organisation', Icons.apartment_outlined);

  const DonorKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// A yearly date the donor marks with the house — a memorial, a birthday,
/// an anniversary — so staff can remind them and plan the meal.
@immutable
class RememberDate {
  const RememberDate(
      {required this.label, required this.month, required this.day});

  /// e.g. "Husband K. Raghavan’s memorial"
  final String label;
  final int month;
  final int day;

  DateTime nextFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    var next = DateTime(now.year, month, day);
    if (next.isBefore(today)) next = DateTime(now.year + 1, month, day);
    return next;
  }

  int daysFrom(DateTime now) =>
      nextFrom(now).difference(DateTime(now.year, now.month, now.day)).inDays;
}

/// A day and month every year, maybe with the year it began (a birthday
/// with its birth year, a wedding with its year).
@immutable
class YearlyDay {
  const YearlyDay({required this.day, required this.month, this.year});
  final int day;
  final int month;
  final int? year;

  DateTime nextFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    // 29 Feb is marked on 28 Feb in other years.
    DateTime on(int y) {
      final leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0);
      return month == 2 && day == 29 && !leap ? DateTime(y, 2, 28) : DateTime(y, month, day);
    }

    var next = on(now.year);
    if (next.isBefore(today)) next = on(now.year + 1);
    return next;
  }

  int daysFrom(DateTime now) =>
      nextFrom(now).difference(DateTime(now.year, now.month, now.day)).inDays;

  /// Years completed on the next occasion (age turning, years married).
  int? turning(DateTime now) => year == null ? null : nextFrom(now).year - year!;

  /// "14 Aug" or "14 Aug 1962".
  String label({bool withYear = true}) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '$day ${m[month - 1]}${withYear && year != null ? ' $year' : ''}';
  }

  static YearlyDay? from(Object? d, Object? m, Object? y) {
    if (d is! num || m is! num) return null;
    return YearlyDay(day: d.toInt(), month: m.toInt(), year: (y as num?)?.toInt());
  }
}

/// Someone in a visitor's family — so we can wish them too.
@immutable
class FamilyMember {
  const FamilyMember({required this.name, required this.relation, this.birthday});
  final String name;

  /// e.g. "Wife", "Son", "Mother".
  final String relation;
  final YearlyDay? birthday;

  Map<String, dynamic> toJson() => {
        'name': name,
        'relation': relation,
        if (birthday != null) ...{
          'day': birthday!.day,
          'month': birthday!.month,
          if (birthday!.year != null) 'year': birthday!.year,
        },
      };

  static FamilyMember fromJson(Map<dynamic, dynamic> j) => FamilyMember(
        name: '${j['name'] ?? ''}',
        relation: '${j['relation'] ?? ''}',
        birthday: YearlyDay.from(j['day'], j['month'], j['year']),
      );
}

enum VisitorGender {
  none('', 'Not said'),
  female('female', 'Woman'),
  male('male', 'Man'),
  other('other', 'Other');

  const VisitorGender(this.db, this.label);
  final String db;
  final String label;

  static VisitorGender from(Object? v) =>
      values.where((g) => g.db == v).firstOrNull ?? none;
}

/// How they like to be reached.
enum ContactWay {
  none('', 'No preference', Icons.help_outline_rounded),
  call('call', 'Phone call', Icons.call_outlined),
  whatsapp('whatsapp', 'WhatsApp', Icons.chat_outlined),
  email('email', 'Email', Icons.mail_outline_rounded),
  visit('visit', 'In person', Icons.waving_hand_outlined);

  const ContactWay(this.db, this.label, this.icon);
  final String db;
  final String label;
  final IconData icon;

  static ContactWay from(Object? v) =>
      values.where((c) => c.db == v).firstOrNull ?? none;
}

/// One upcoming yearly occasion for a visitor (their birthday, their
/// wife's birthday, a memorial…).
@immutable
class Occasion {
  const Occasion({required this.title, required this.date, required this.kind, this.turning});
  final String title;
  final DateTime date;

  /// birthday · anniversary · family · remember
  final String kind;
  final int? turning;

  IconData get icon => switch (kind) {
        'birthday' => Icons.cake_outlined,
        'anniversary' => Icons.favorite_border_rounded,
        'family' => Icons.family_restroom_outlined,
        _ => Icons.event_repeat_outlined,
      };
}

/// A saved donor / well-wisher profile. Only created with the person's
/// permission; it ties all their visits and gifts together.
@immutable
class Donor {
  const Donor({
    required this.id,
    required this.name,
    required this.kind,
    required this.since,
    this.phone = '',
    this.organisation = '',
    this.place = '',
    this.email = '',
    this.tags = const [],
    this.remember = const [],
    this.notes = '',
    this.okToContact = true,
    this.anonymous = false,
    this.storyOk = false,
    this.storyReasons = const [],
    this.storyWords = '',
    this.heardVia = '',
    this.caresFor = const [],
    this.storyAt,
    this.photoPath,
    this.photoUrl,
    this.gender = VisitorGender.none,
    this.birthday,
    this.anniversary,
    this.whatsapp = '',
    this.altPhone = '',
    this.address = '',
    this.occupation = '',
    this.languages = const [],
    this.preferredContact = ContactWay.none,
    this.skills = const [],
    this.family = const [],
  });

  final String id;

  /// Person, or the contact person of an organisation.
  final String name;
  final DonorKind kind;
  final DateTime since;
  final String phone;
  final String organisation;
  final String place;
  final String email;

  /// e.g. "Meal sponsor", "Monthly", "Volunteers".
  final List<String> tags;
  final List<RememberDate> remember;
  final String notes;

  /// Agreed to calls / WhatsApp from the house.
  final bool okToContact;

  /// Wants gifts recorded without their name on public boards.
  final bool anonymous;

  // ------------------------------------------------ Their story (with OK)

  /// They agreed we may keep why they give. Without it, [storyReasons]
  /// and [storyWords] stay empty (the database enforces this too).
  final bool storyOk;

  /// e.g. "In memory of someone", "Faith or a vow".
  final List<String> storyReasons;

  /// Their reason, in their own words.
  final String storyWords;

  /// How they first heard of Gandhibhavan.
  final String heardVia;

  /// Where they want their gifts to go, e.g. "Food & meals".
  final List<String> caresFor;

  /// When the story was last recorded.
  final DateTime? storyAt;

  // ------------------------------------------------------- About them

  /// Their photo in storage, and a short-lived link to show it.
  final String? photoPath;
  final String? photoUrl;
  final VisitorGender gender;
  final YearlyDay? birthday;

  /// Wedding anniversary.
  final YearlyDay? anniversary;

  /// Only when different from [phone].
  final String whatsapp;
  final String altPhone;
  final String address;
  final String occupation;
  final List<String> languages;
  final ContactWay preferredContact;

  /// What a volunteer can help with, e.g. "Music", "Teaching".
  final List<String> skills;
  final List<FamilyMember> family;

  /// The number to WhatsApp.
  String get whatsappNumber => whatsapp.isNotEmpty ? whatsapp : phone;

  int? ageOn(DateTime now) {
    final b = birthday;
    if (b == null || b.year == null) return null;
    var age = now.year - b.year!;
    if (now.month < b.month || (now.month == b.month && now.day < b.day)) age--;
    return age < 0 ? null : age;
  }

  /// Every yearly occasion — theirs, their family's, and dates they mark
  /// with us — soonest first.
  List<Occasion> occasions(DateTime now) {
    final out = <Occasion>[
      if (birthday != null)
        Occasion(
            title: kind == DonorKind.organisation ? 'Founding day' : 'Birthday',
            date: birthday!.nextFrom(now),
            kind: 'birthday',
            turning: birthday!.turning(now)),
      if (anniversary != null)
        Occasion(
            title: 'Wedding anniversary',
            date: anniversary!.nextFrom(now),
            kind: 'anniversary',
            turning: anniversary!.turning(now)),
      for (final f in family)
        if (f.birthday != null)
          Occasion(
              title: '${f.relation.isEmpty ? f.name : '${f.relation} ${f.name}'}’s birthday',
              date: f.birthday!.nextFrom(now),
              kind: 'family',
              turning: f.birthday!.turning(now)),
      for (final r in remember)
        Occasion(title: r.label, date: r.nextFrom(now), kind: 'remember'),
    ];
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  /// What's still missing from a complete profile, most useful first.
  List<String> get missingDetails => [
        if (photoPath == null) 'a photo',
        if (phone.isEmpty) 'a phone number',
        if (birthday == null && kind != DonorKind.organisation) 'birthday',
        if (place.isEmpty && address.isEmpty) 'where they live',
        if (languages.isEmpty) 'languages',
        if (preferredContact == ContactWay.none) 'how to reach them',
        if (kind == DonorKind.person && occupation.isEmpty) 'occupation',
      ];

  /// 0–100: how complete the profile is.
  int get completeness {
    const total = 7;
    final missing = missingDetails.length;
    return (((total - missing) / total) * 100).round().clamp(0, 100);
  }

  bool get hasStory =>
      storyOk && (storyReasons.isNotEmpty || storyWords.isNotEmpty);

  String get who => organisation.isNotEmpty ? organisation : name;

  String get initials {
    final parts = who
        .replaceAll(RegExp(r'[^A-Za-z ]'), ' ')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Donor copyWith({
    String? name,
    DonorKind? kind,
    String? phone,
    String? organisation,
    String? place,
    String? email,
    List<String>? tags,
    List<RememberDate>? remember,
    String? notes,
    bool? okToContact,
    bool? anonymous,
    bool? storyOk,
    List<String>? storyReasons,
    String? storyWords,
    String? heardVia,
    List<String>? caresFor,
    DateTime? storyAt,
    String? photoPath,
    String? photoUrl,
    VisitorGender? gender,
    YearlyDay? birthday,
    YearlyDay? anniversary,
    String? whatsapp,
    String? altPhone,
    String? address,
    String? occupation,
    List<String>? languages,
    ContactWay? preferredContact,
    List<String>? skills,
    List<FamilyMember>? family,
  }) =>
      Donor(
        id: id,
        since: since,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        phone: phone ?? this.phone,
        organisation: organisation ?? this.organisation,
        place: place ?? this.place,
        email: email ?? this.email,
        tags: tags ?? this.tags,
        remember: remember ?? this.remember,
        notes: notes ?? this.notes,
        okToContact: okToContact ?? this.okToContact,
        anonymous: anonymous ?? this.anonymous,
        storyOk: storyOk ?? this.storyOk,
        storyReasons: storyReasons ?? this.storyReasons,
        storyWords: storyWords ?? this.storyWords,
        heardVia: heardVia ?? this.heardVia,
        caresFor: caresFor ?? this.caresFor,
        storyAt: storyAt ?? this.storyAt,
        photoPath: photoPath ?? this.photoPath,
        photoUrl: photoUrl ?? this.photoUrl,
        gender: gender ?? this.gender,
        birthday: birthday ?? this.birthday,
        anniversary: anniversary ?? this.anniversary,
        whatsapp: whatsapp ?? this.whatsapp,
        altPhone: altPhone ?? this.altPhone,
        address: address ?? this.address,
        occupation: occupation ?? this.occupation,
        languages: languages ?? this.languages,
        preferredContact: preferredContact ?? this.preferredContact,
        skills: skills ?? this.skills,
        family: family ?? this.family,
      );
}

/// Reasons people give — chips in the donor form.
const donorReasons = [
  'In memory of someone',
  'Birthday or celebration',
  'Faith or a vow',
  'Gratitude for a blessing',
  'Family was cared for here',
  'Saw the work on a visit',
  'Wants to help elders',
  'Company / CSR',
  'Zakat / tithe / charity duty',
];

/// How they first heard of Gandhibhavan.
const donorHeardVia = [
  'Friend or family',
  'Visited the home',
  'Social media',
  'Website',
  'News / TV',
  'Church, temple or mosque',
  'Workplace',
  'Event or programme',
];

/// Languages they speak, for choosing who welcomes them.
const visitorLanguages = ['Malayalam', 'English', 'Hindi', 'Tamil', 'Kannada', 'Telugu', 'Arabic'];

/// What a volunteer can help with.
const visitorSkills = [
  'Music & singing', 'Teaching', 'Medical / nursing', 'Cooking',
  'Driving', 'Haircut & grooming', 'Art & craft', 'Counselling',
  'Prayer & reading', 'Cleaning', 'Photography', 'Tech help',
];

/// Relations for the family list.
const familyRelations = ['Wife', 'Husband', 'Son', 'Daughter', 'Mother', 'Father', 'Grandchild', 'Brother', 'Sister'];

/// Causes a gift can go to.
const donorCauses = [
  'Where most needed',
  'Food & meals',
  'Medicines & care',
  'Clothes & bedding',
  'Medical College project',
  'Celebrations with residents',
];

/// Lifetime totals for a donor, computed from their visits.
@immutable
class DonorStats {
  const DonorStats({
    required this.visits,
    required this.totalGiven,
    required this.meals,
    required this.itemGifts,
    required this.lastVisit,
    required this.upcoming,
    this.sent = 0,
  });

  /// Times they came to the house.
  final int visits;

  /// Gifts that arrived without a visit (UPI, bank, post, delivery).
  final int sent;
  final int totalGiven;
  final int meals;
  final int itemGifts;
  final DateTime? lastVisit;
  final int upcoming;
}
