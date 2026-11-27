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
      );
}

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
