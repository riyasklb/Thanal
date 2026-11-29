import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../guests/donor.dart';
import '../guests/guest_visit.dart';
import '../models.dart';

/// Plain-language summaries written from a person's record: donors,
/// visitors and residents. Rules only — nothing leaves the device, and
/// every sentence can be traced back to something staff recorded.

enum InsightTone { good, steady, watch, alert, quiet }

@immutable
class InsightLine {
  const InsightLine(this.icon, this.text);
  final IconData icon;
  final String text;
}

@immutable
class Insight {
  const Insight({
    required this.status,
    required this.tone,
    required this.lines,
    this.next,
  });

  /// Short label: "Regular", "Due", "Here now"…
  final String status;
  final InsightTone tone;
  final List<InsightLine> lines;

  /// One suggested next step for staff, if any.
  final String? next;
}

// ================================================================ Donors

abstract final class DonorInsight {
  static Insight of(Donor d, List<GuestVisit> record, DateTime now) {
    final past = record
        .where((g) =>
            (g.status == GuestStatus.done ||
                g.status == GuestStatus.inHouse) &&
            g.checkIn != null)
        .toList()
      ..sort((a, b) => b.checkIn!.compareTo(a.checkIn!));
    final booked =
        record.where((g) => g.status == GuestStatus.expected).toList();
    final gifts = past.where(_isGift).toList();
    final money = gifts.where((g) => g.amount > 0).toList();
    final inPerson = past.where((g) => g.inPerson).length;
    final lines = <InsightLine>[];

    // ---- Relationship
    if (past.isEmpty) {
      lines.add(InsightLine(Icons.person_add_alt_outlined,
          'Profile saved in ${_monthYear(d.since)}. Nothing recorded yet.'));
    } else {
      final first = past.last.checkIn!;
      final parts = [
        if (gifts.isNotEmpty) _plural(gifts.length, 'gift'),
        if (inPerson > 0) _plural(inPerson, 'visit'),
      ].join(' and ');
      lines.add(InsightLine(
        Icons.handshake_outlined,
        now.difference(first).inDays < 31
            ? '${past.last.inPerson ? 'First came' : 'First gave'} ${_ago(first, now)} — $parts so far.'
            : 'With us since ${_monthYear(first)} — $parts over ${_span(first, now)}.',
      ));
    }

    // ---- Money
    if (money.isNotEmpty) {
      final total = money.fold(0, (s, g) => s + g.amount);
      final year = money
          .where((g) => now.difference(g.checkIn!).inDays <= 365)
          .fold(0, (s, g) => s + g.amount);
      final typical = _median([for (final g in money) g.amount]);
      lines.add(InsightLine(
        Icons.currency_rupee_rounded,
        [
          '${Formatters.inr(total)} given in all',
          if (year > 0 && year != total)
            '${Formatters.inr(year)} in the last 12 months',
        ].join(', ') +
            (money.length >= 2
                ? '. A typical gift is about ${Formatters.inr(_round(typical))}.'
                : '.'),
      ));
      final mode = _mostCommon([
        for (final g in money)
          if (g.payMode != null) g.payMode!.label
      ]);
      final sent = money.where((g) => !g.inPerson).length;
      if (mode != null) {
        lines.add(InsightLine(
          Icons.account_balance_wallet_outlined,
          money.length == 1
              ? 'Gave by $mode, ${sent == 1 ? 'sent without a visit' : 'in person at the desk'}.'
              : 'Usually gives by $mode, '
                  '${sent * 2 > money.length ? 'mostly sent without a visit' : 'mostly in person at the desk'}.',
        ));
      }
    }

    // ---- Rhythm
    final every = _every([for (final g in gifts) g.checkIn!]);
    if (every != null) {
      lines.add(InsightLine(Icons.event_repeat_outlined, 'Gives $every.'));
    }
    final season = _season([for (final g in gifts) g.checkIn!]);
    if (season != null) {
      lines.add(InsightLine(
          Icons.calendar_month_outlined, 'Often gives in $season.'));
    }

    // ---- Meals and things
    final meals =
        gifts.where((g) => g.purpose == GuestPurpose.sponsorMeal).toList();
    if (meals.isNotEmpty) {
      final slot = _mostCommon(
          [for (final g in meals) if (g.meal != null) g.meal!.label]);
      final why = _mostCommon([
        for (final g in meals)
          if (g.occasion.trim().isNotEmpty) g.occasion.split('·').first.trim()
      ]);
      lines.add(InsightLine(
        Icons.restaurant_outlined,
        'Sponsored ${_plural(meals.length, 'meal')}'
        '${slot == null ? '' : ' — mostly ${slot.toLowerCase()}'}'
        '${why == null ? '' : ', often for $why'}.',
      ));
    }
    final things = gifts.where((g) => g.items.isNotEmpty).toList();
    if (things.isNotEmpty) {
      final top = _top([for (final g in things) ...g.items], 3);
      lines.add(InsightLine(
        Icons.inventory_2_outlined,
        'Gave things ${_times(things.length)} — ${top.join(', ').toLowerCase()}.',
      ));
    }

    // ---- What they care about
    if (d.caresFor.isNotEmpty) {
      lines.add(InsightLine(Icons.favorite_border_rounded,
          'Wants their gifts to go to ${_list(d.caresFor).toLowerCase()}.'));
    }
    if (d.heardVia.isNotEmpty) {
      lines.add(InsightLine(Icons.campaign_outlined,
          'Heard of Gandhibhavan through ${_heard(d.heardVia)}.'));
    }

    // ---- Dates
    final dates = [...d.remember]
      ..sort((a, b) => a.daysFrom(now).compareTo(b.daysFrom(now)));
    if (dates.isNotEmpty) {
      final r = dates.first;
      final days = r.daysFrom(now);
      lines.add(InsightLine(
        Icons.cake_outlined,
        '${r.label} on ${r.day} ${_months[r.month - 1].substring(0, 3)} — '
        '${days == 0 ? 'today' : days == 1 ? 'tomorrow' : 'in $days days'}.',
      ));
    }

    if (past.isNotEmpty) {
      final last = past.first;
      lines.add(InsightLine(
        Icons.history_rounded,
        'Last ${last.inPerson ? 'came' : 'sent a gift'} ${_ago(last.checkIn!, now)}'
        '${last.amount > 0 ? ' (${Formatters.inr(last.amount)})' : ''}.',
      ));
    }

    // ---- Status
    final lastDays =
        past.isEmpty ? null : now.difference(past.first.checkIn!).inDays;
    final gap = _avgGap([for (final g in gifts) g.checkIn!]);
    final yearGifts =
        gifts.where((g) => now.difference(g.checkIn!).inDays <= 365).length;
    final (String status, InsightTone tone) = switch (lastDays) {
      _ when past.any((g) => g.status == GuestStatus.inHouse) =>
        ('Here now', InsightTone.good),
      null => ('New profile', InsightTone.quiet),
      final int l when l > 365 => ('Quiet for a year', InsightTone.watch),
      _ when gifts.length <= 1 &&
              now.difference(past.last.checkIn!).inDays <= 120 =>
        ('New', InsightTone.good),
      final int l when gap != null && l > gap * 1.5 && l > 45 =>
        ('Due', InsightTone.watch),
      _ when yearGifts >= 3 => ('Regular', InsightTone.good),
      _ => ('Occasional', InsightTone.steady),
    };

    // ---- Next step
    final canContact = d.okToContact && d.phone.length == 10;
    String? next;
    final soon = dates
        .where((r) => r.daysFrom(now) <= 21)
        .where((r) => !booked.any((b) =>
            b.expectedAt != null &&
            b.expectedAt!.difference(r.nextFrom(now)).inDays.abs() <= 3))
        .firstOrNull;
    final lastGift = gifts.firstOrNull;
    if (soon != null && canContact) {
      final days = soon.daysFrom(now);
      next = '${soon.label} is ${days == 0 ? 'today' : 'in $days days'} '
          'and nothing is booked — call to plan the meal.';
    } else if (lastGift != null &&
        !lastGift.thanked &&
        canContact &&
        now.difference(lastGift.checkIn!).inDays <= 30) {
      next = 'Send a thank-you for the '
          '${lastGift.amount > 0 ? Formatters.inr(lastGift.amount) : 'gift'} '
          'on ${Formatters.shortDate(lastGift.checkIn!)}.';
    } else if (status == 'Due' && canContact && every != null) {
      next = 'They usually give ${every.replaceFirst('about ', '')}. '
          'A warm call with news of the home (no ask) could be nice.';
    } else if (status == 'Quiet for a year' && canContact) {
      next = 'Not heard from them for ${_ago(past.first.checkIn!, now).replaceAll(' ago', '')}. '
          'A friendly call to share how the residents are.';
    } else if (!d.storyOk && past.isNotEmpty) {
      next = 'Next time you talk, ask gently why they give — '
          'and note it if they’re happy to share.';
    }

    return Insight(status: status, tone: tone, lines: lines, next: next);
  }

  static bool _isGift(GuestVisit g) =>
      g.status == GuestStatus.done &&
      (g.amount > 0 || g.items.isNotEmpty || g.meal != null);
}

// ============================================================== Visitors

/// Everyone who has come to the house, one record per person (or group):
/// guests at the gate and family visiting a resident.
@immutable
class VisitorRecord {
  const VisitorRecord({
    required this.key,
    required this.name,
    required this.subtitle,
    required this.entries,
    this.phone = '',
    this.donorId,
    this.resident,
    this.relation = '',
  });

  final String key;
  final String name;
  final String subtitle;
  final String phone;
  final String? donorId;

  /// Set for family visitors: who they come to see.
  final Resident? resident;
  final String relation;

  /// Newest first.
  final List<VisitorEntry> entries;

  bool get family => resident != null;
  DateTime get last => entries.first.at;
  DateTime get first => entries.last.at;
  bool get hereNow => entries.any((e) => e.active);

  /// Main purpose label, for lists.
  String get mainPurpose =>
      _mostCommon([for (final e in entries) e.purpose]) ?? '';

  /// Groups guest visits and family visits into one record per person.
  static List<VisitorRecord> group({
    required List<GuestVisit> guests,
    required List<Resident> residents,
    required List<Donor> donors,
  }) {
    final byPhone = {
      for (final d in donors)
        if (d.phone.length == 10) d.phone: d.id
    };
    final donorById = {for (final d in donors) d.id: d};
    final buckets = <String, List<VisitorEntry>>{};
    final heads = <String, VisitorRecord>{};

    for (final g in guests) {
      final at = g.checkIn;
      if (at == null ||
          !g.inPerson ||
          (g.status != GuestStatus.done && g.status != GuestStatus.inHouse)) {
        continue;
      }
      final donorId = g.donorId ?? byPhone[g.phone];
      final who = g.who.trim();
      if (who.isEmpty && donorId == null && g.phone.isEmpty) continue;
      final key = donorId != null
          ? 'd:$donorId'
          : g.phone.length == 10
              ? 'p:${g.phone}'
              : 'n:${who.toLowerCase()}';
      (buckets[key] ??= []).add(VisitorEntry.guest(g));
      final donor = donorById[donorId];
      heads[key] ??= VisitorRecord(
        key: key,
        name: donor?.who ?? (who.isEmpty ? 'Visitor' : who),
        subtitle: donor != null
            ? 'Donor profile'
            : g.organisation.isNotEmpty && g.name.isNotEmpty
                ? g.name
                : '',
        phone: donor?.phone ?? g.phone,
        donorId: donorId,
        entries: const [],
      );
    }

    for (final r in residents) {
      for (final v in r.visits) {
        final name = v.visitorName.trim();
        if (name.isEmpty) continue;
        final key = 'f:${r.id}:${name.toLowerCase()}';
        (buckets[key] ??= []).add(VisitorEntry.family(v));
        heads[key] ??= VisitorRecord(
          key: key,
          name: name,
          subtitle: '${v.relation} of ${r.displayName}',
          resident: r,
          relation: v.relation,
          entries: const [],
        );
      }
    }

    return [
      for (final e in buckets.entries)
        VisitorRecord(
          key: e.key,
          name: heads[e.key]!.name,
          subtitle: heads[e.key]!.subtitle,
          phone: heads[e.key]!.phone,
          donorId: heads[e.key]!.donorId,
          resident: heads[e.key]!.resident,
          relation: heads[e.key]!.relation,
          entries: e.value..sort((a, b) => b.at.compareTo(a.at)),
        ),
    ]..sort((a, b) => b.last.compareTo(a.last));
  }
}

@immutable
class VisitorEntry {
  const VisitorEntry({
    required this.at,
    required this.purpose,
    required this.icon,
    this.stay,
    this.active = false,
    this.groupSize = 1,
    this.amount = 0,
    this.items = const [],
    this.activity = '',
    this.detail = '',
    this.guest,
  });

  factory VisitorEntry.guest(GuestVisit g) => VisitorEntry(
        at: g.checkIn!,
        purpose: g.purpose.label,
        icon: g.purpose.icon,
        stay: g.checkOut == null ? null : g.checkOut!.difference(g.checkIn!),
        active: g.status == GuestStatus.inHouse,
        groupSize: g.groupSize,
        amount: g.amount,
        items: g.items,
        activity: g.activity,
        detail: [
          if (g.summary.trim().isNotEmpty && g.summary != g.purpose.label)
            g.summary,
          if (g.notes.trim().isNotEmpty) g.notes.trim(),
        ].join(' · '),
        guest: g,
      );

  factory VisitorEntry.family(Visit v) => VisitorEntry(
        at: v.checkIn,
        purpose: v.purpose.label,
        icon: v.purpose.icon,
        stay: v.checkOut == null ? null : v.duration,
        active: v.isActive,
        detail: v.notes,
      );

  final DateTime at;
  final String purpose;
  final IconData icon;
  final Duration? stay;
  final bool active;
  final int groupSize;
  final int amount;
  final List<String> items;
  final String activity;
  final String detail;
  final GuestVisit? guest;
}

abstract final class VisitorInsight {
  static Insight of(VisitorRecord v, DateTime now) {
    final e = v.entries;
    final n = e.length;
    final lines = <InsightLine>[];

    if (v.family) {
      lines.add(InsightLine(Icons.family_restroom_outlined,
          'Visits ${v.resident!.displayName}'
          '${v.relation.isEmpty ? '' : ' (${v.relation.toLowerCase()})'}.'));
    }
    lines.add(InsightLine(
      Icons.how_to_reg_outlined,
      n == 1
          ? 'One visit, ${_ago(v.last, now)}.'
          : '$n visits since ${_monthYear(v.first)} — last ${_ago(v.last, now)}.',
    ));

    final every = _every([for (final x in e) x.at]);
    if (every != null) {
      lines.add(InsightLine(Icons.event_repeat_outlined, 'Comes $every.'));
    }

    final purposes = <String, int>{};
    for (final x in e) {
      purposes[x.purpose] = (purposes[x.purpose] ?? 0) + 1;
    }
    if (n > 1 && purposes.length > 1) {
      final sorted = purposes.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      lines.add(InsightLine(
        Icons.category_outlined,
        'Mostly ${sorted.first.key.toLowerCase()} (${sorted.first.value} of $n); '
        'also ${_list([for (final s in sorted.skip(1)) s.key.toLowerCase()])}.',
      ));
    } else if (!v.family) {
      lines.add(InsightLine(Icons.category_outlined,
          '${n == 1 ? 'Came' : 'Always comes'} ${_purposePhrase(e.first.purpose)}.'));
    }

    final stays = [
      for (final x in e)
        if (x.stay != null && x.stay!.inMinutes > 0) x.stay!.inMinutes
    ];
    if (stays.isNotEmpty) {
      lines.add(InsightLine(Icons.timer_outlined,
          '${stays.length == 1 ? 'Stayed' : 'Usually stays'} about ${_minutes(_median(stays).round())}.'));
    }

    final groups = [for (final x in e) if (x.groupSize > 1) x.groupSize];
    if (groups.isNotEmpty) {
      final total = groups.fold(0, (s, x) => s + x);
      lines.add(InsightLine(
        Icons.groups_outlined,
        groups.length == 1
            ? 'Came as a group of $total.'
            : 'Comes in groups of about ${_median(groups).round()} — $total people in all.',
      ));
    }

    final money = e.fold(0, (s, x) => s + x.amount);
    final things = e.where((x) => x.items.isNotEmpty).length;
    if (money > 0 || things > 0) {
      lines.add(InsightLine(
        Icons.volunteer_activism_outlined,
        'Gave while visiting: ${[
          if (money > 0) Formatters.inr(money),
          if (things > 0) 'things ${_times(things)}',
        ].join(' and ')}.',
      ));
    }

    final acts = _top([
      for (final x in e)
        if (x.activity.trim().isNotEmpty) x.activity.trim()
    ], 3);
    if (acts.isNotEmpty) {
      lines.add(InsightLine(Icons.diversity_3_outlined,
          'Helped with ${_list(acts).toLowerCase()}.'));
    }

    // ---- Status
    final recent = e.where((x) => now.difference(x.at).inDays <= 120).length;
    final lastDays = now.difference(v.last).inDays;
    final gap = _avgGap([for (final x in e) x.at]);
    final (String status, InsightTone tone) = switch (n) {
      _ when v.hereNow => ('Here now', InsightTone.good),
      _ when recent >= 3 => ('Regular', InsightTone.good),
      _ when v.family && gap != null && lastDays > gap * 2 && lastDays > 30 =>
        ('Not seen lately', InsightTone.watch),
      1 => ('First visit', InsightTone.quiet),
      _ => ('Returning', InsightTone.steady),
    };

    // ---- Next step
    String? next;
    final enquiry = e.where((x) => x.purpose == GuestPurpose.enquiry.label);
    if (n == 1 &&
        enquiry.isNotEmpty &&
        lastDays <= 30 &&
        v.phone.length == 10) {
      next = 'They came to enquire ${_ago(v.last, now)}. '
          'A follow-up call would help.';
    } else if (v.donorId == null &&
        !v.family &&
        (money > 0 || things > 0) &&
        v.phone.length == 10) {
      next = 'They give when they visit — with their OK, save a donor '
          'profile so their gifts and dates stay together.';
    } else if (status == 'Not seen lately') {
      next = 'Used to visit ${every ?? 'often'}; last ${_ago(v.last, now)}. '
          'A call from the home could help ${v.resident!.firstName}.';
    }

    return Insight(status: status, tone: tone, lines: lines, next: next);
  }
}

// ============================================================= Residents

abstract final class ResidentInsight {
  static Insight of(Resident r, List<AiAlert> alerts, DateTime now,
      {int? givenToday}) {
    final lines = <InsightLine>[];

    lines.add(InsightLine(
      r.careType.icon,
      r.hasLeft && r.leftOn != null
          ? '${r.dobApproximate ? 'About ' : ''}${r.age} · ${r.careType.singular} · '
              'was at Gandhibhavan for ${_span(r.admittedOn, r.leftOn!)} '
              '(${_monthYear(r.admittedOn)} – ${_monthYear(r.leftOn!)}).'
          : '${r.dobApproximate ? 'About ' : ''}${r.age} · ${r.careType.singular}'
              '${r.room.isEmpty ? '' : ' · ${r.room}'} · '
              'at Gandhibhavan for ${_span(r.admittedOn, now)} '
              '(since ${_monthYear(r.admittedOn)}).',
    ));
    if (r.hasLeft) {
      final how = switch (r.exitKind) {
        'family' => 'Went home with family',
        'transferred' => 'Moved to another home or hospital',
        'recovered' => 'Discharged to live on their own',
        'passed' => 'Passed away',
        'absconded' => 'Left without telling us',
        _ => 'Left the home',
      };
      lines.add(InsightLine(
          Icons.logout_rounded,
          '$how${r.leftOn == null ? '' : ' on ${Formatters.fullDate(r.leftOn!)}'}'
          '${r.exitNotes.isEmpty ? '.' : ' — ${r.exitNotes}'}'));
    } else if (r.status != ResidentStatus.present) {
      lines.add(InsightLine(
          Icons.local_hospital_outlined, '${r.status.label} right now.'));
    }
    lines.add(InsightLine(
      r.mobility.icon,
      [
        r.mobility.label,
        if (r.diet.isNotEmpty) '${r.diet} diet',
        if (r.allergies.isNotEmpty)
          'allergic to ${_list(r.allergies).toLowerCase()}',
      ].join(' · '),
    ));

    final active = r.activeConditions;
    lines.add(InsightLine(
      Icons.health_and_safety_outlined,
      active.isEmpty
          ? 'No active conditions recorded.'
          : '${_plural(active.length, 'active condition')}: ${_list([
              for (final c in active)
                c.severity == ConditionSeverity.severe
                    ? '${c.name} (severe)'
                    : c.name
            ])}.',
    ));
    if (r.medications.isNotEmpty && !r.hasLeft) {
      final total = r.medications.length;
      final perDay = '${_plural(total, 'medicine')} a day';
      lines.add(InsightLine(
        Icons.medication_outlined,
        r.status != ResidentStatus.present
            ? '$perDay — paused while away.'
            : givenToday == null
                ? '$perDay.'
                : '$perDay — $givenToday of $total given so far today.',
      ));
    }

    final v = r.vitals;
    if (r.careType.tracksVitals) {
      if (v == null) {
        lines.add(const InsightLine(
            Icons.monitor_heart_outlined, 'No vitals recorded yet.'));
      } else {
        lines.add(InsightLine(
          Icons.monitor_heart_outlined,
          'Last vitals ${_ago(v.takenAt, now)}: BP ${v.bloodPressure}'
          '${v.sugar == null ? '' : ', sugar ${v.sugar}'}'
          '${v.spo2 == null ? '' : ', SpO₂ ${v.spo2}%'}.'
          '${_bpTrend(r.vitalsHistory)}',
        ));
        final w = _weightChange(r.vitalsHistory, now);
        if (w != null) {
          lines.add(InsightLine(Icons.monitor_weight_outlined, w));
        }
      }
    }

    // Family contact
    final family = r.visits
        .where((x) => x.purpose == VisitPurpose.family)
        .toList()
      ..sort((a, b) => b.checkIn.compareTo(a.checkIn));
    final recent =
        family.where((x) => now.difference(x.checkIn).inDays <= 90).length;
    if (family.isEmpty) {
      lines.add(InsightLine(
        Icons.family_restroom_outlined,
        r.approvedVisitors.isEmpty
            ? 'No family visits or approved visitors recorded.'
            : 'No family visits yet · ${_plural(r.approvedVisitors.length, 'approved visitor')}.',
      ));
    } else {
      final last = family.first;
      lines.add(InsightLine(
        Icons.family_restroom_outlined,
        '${recent == 0 ? 'No family visit in the last 3 months' : '${_plural(recent, 'family visit')} in the last 3 months'}'
        ' — last by ${last.visitorName} (${last.relation.toLowerCase()}) ${_ago(last.checkIn, now)}.',
      ));
    }

    if (r.goals.isNotEmpty) {
      final p = r.goals.fold(0.0, (s, g) => s + g.progress) / r.goals.length;
      lines.add(InsightLine(Icons.flag_outlined,
          '${_plural(r.goals.length, 'care goal')}, about ${(p * 100).round()}% of the way.'));
    }
    if (r.legal != null) {
      final l = r.legal!;
      lines.add(InsightLine(Icons.gavel_rounded,
          '${l.authority} case ${l.caseNumber} · next hearing ${Formatters.shortDate(l.nextHearing)}.'));
    }
    final notes = r.timeline
        .where((t) => now.difference(t.at).inDays <= 30)
        .length;
    if (notes > 0) {
      lines.add(InsightLine(Icons.edit_note_rounded,
          '${_plural(notes, 'note')} in the last 30 days.'));
    }

    // ---- Status
    final worst = alerts.isEmpty
        ? null
        : alerts.reduce((a, b) => a.severity.rank <= b.severity.rank ? a : b);
    final newHere = now.difference(r.admittedOn).inDays <= 60;
    final (String status, InsightTone tone) = switch (worst) {
      _ when r.status == ResidentStatus.hospital =>
        ('In hospital', InsightTone.alert),
      final w? when w.severity.rank <= AlertSeverity.high.rank =>
        ('Needs attention', InsightTone.alert),
      final w? when w.severity.rank <= AlertSeverity.medium.rank =>
        ('Keep an eye', InsightTone.watch),
      _ when newHere => ('Settling in', InsightTone.steady),
      _ => ('Stable', InsightTone.good),
    };

    String? next;
    if (worst != null && worst.severity.rank <= AlertSeverity.medium.rank) {
      next = '${worst.kind.actionLabel}: ${worst.title.toLowerCase()}.';
    } else if (family.isNotEmpty && recent == 0) {
      next = 'No family visit in 3 months — a call to '
          '${family.first.visitorName} could help.';
    } else if (newHere) {
      next = 'New here — check how ${r.firstName} is settling in, and '
          'note what they enjoy.';
    }

    return Insight(status: status, tone: tone, lines: lines, next: next);
  }

  static String _bpTrend(List<Vitals> history) {
    final sys = [
      for (final v in history)
        if (v.systolic != null) v.systolic!
    ];
    if (sys.length < 4) return '';
    final half = sys.length ~/ 2;
    final before = sys.take(half).reduce((a, b) => a + b) / half;
    final after =
        sys.skip(sys.length - half).reduce((a, b) => a + b) / half;
    if (after - before >= 10) return ' BP has been rising lately.';
    if (before - after >= 10) return ' BP has come down lately.';
    return '';
  }

  static String? _weightChange(List<Vitals> history, DateTime now) {
    final w = [
      for (final v in history)
        if (v.weight != null && now.difference(v.takenAt).inDays <= 120) v
    ];
    if (w.length < 2) return null;
    final diff = w.last.weight! - w.first.weight!;
    if (diff.abs() < 2) return null;
    return 'Weight ${diff < 0 ? 'down' : 'up'} ${diff.abs().toStringAsFixed(1)} kg '
        'since ${Formatters.shortDate(w.first.takenAt)}.';
  }
}

// =============================================================== helpers

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

String _monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';

String _plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

String _times(int n) => n == 1 ? 'once' : n == 2 ? 'twice' : '$n times';

String _list(List<String> items) {
  if (items.isEmpty) return '';
  if (items.length == 1) return items.first;
  return '${items.take(items.length - 1).join(', ')} and ${items.last}';
}

/// "3 years", "1 year and 4 months", "5 months", "3 weeks".
String _span(DateTime from, DateTime to) {
  var months = (to.year - from.year) * 12 + to.month - from.month;
  if (to.day < from.day) months--;
  if (months < 1) {
    final days = to.difference(from).inDays;
    if (days < 14) return 'a few days';
    return '${days ~/ 7} weeks';
  }
  final y = months ~/ 12, m = months % 12;
  if (y == 0) return _plural(m, 'month');
  if (m == 0 || y >= 5) return _plural(y, 'year');
  return '${_plural(y, 'year')} and ${_plural(m, 'month')}';
}

String _ago(DateTime t, DateTime now) {
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(t.year, t.month, t.day))
      .inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 14) return '$days days ago';
  if (days < 60) return '${days ~/ 7} weeks ago';
  if (days < 365) return '${days ~/ 30} months ago';
  final y = days ~/ 365;
  return y == 1 ? 'over a year ago' : '$y years ago';
}

String _minutes(int m) {
  if (m < 60) return '$m minutes';
  final h = m ~/ 60, r = m % 60;
  if (r < 10) return h == 1 ? 'an hour' : '$h hours';
  return '${h}h ${r}m';
}

double? _avgGap(List<DateTime> dates) {
  if (dates.length < 3) return null;
  final s = [...dates]..sort();
  final span = s.last.difference(s.first).inDays;
  if (span < 14) return null;
  return span / (s.length - 1);
}

/// How often something happens, from its dates (needs 3 or more).
String? _every(List<DateTime> dates) {
  final g = _avgGap(dates);
  if (g == null) return null;
  if (g <= 10) return 'about every week';
  if (g <= 20) return 'about every two weeks';
  if (g <= 45) return 'about once a month';
  if (g <= 75) return 'about every two months';
  if (g <= 120) return 'about every three months';
  if (g <= 220) return 'about twice a year';
  if (g <= 420) return 'about once a year';
  return 'every year or two';
}

/// A month that repeats across at least two different years.
String? _season(List<DateTime> dates) {
  final years = <int, Set<int>>{};
  for (final d in dates) {
    (years[d.month] ??= {}).add(d.year);
  }
  final repeat = years.entries.where((e) => e.value.length >= 2).toList();
  if (repeat.isEmpty) return null;
  final most = repeat.map((e) => e.value.length).reduce((a, b) => a > b ? a : b);
  final months = [
    for (final e in repeat)
      if (e.value.length == most) e.key
  ]..sort();
  return _list([for (final m in months.take(3)) _months[m - 1]]);
}

/// "Volunteer" → "to volunteer", for "Always comes …".
String _purposePhrase(String label) => switch (label) {
      'Volunteer' => 'to volunteer',
      'Group visit' => 'as a group',
      'Enquiry or tour' => 'to enquire or see the home',
      'Donation' => 'to give a donation',
      'Sponsor a meal' => 'to sponsor a meal',
      'Donate items' => 'to give things',
      'Celebrate with residents' => 'to celebrate with residents',
      'Official visit' => 'on official work',
      _ => 'for ${label.toLowerCase()}',
    };

/// "Visited the home" → "a visit to the home".
String _heard(String via) => switch (via) {
      'Friend or family' => 'a friend or family member',
      'Visited the home' => 'a visit to the home',
      'Social media' => 'social media',
      'Website' => 'the website',
      'News / TV' => 'the news',
      'Church, temple or mosque' => 'their church, temple or mosque',
      'Workplace' => 'their workplace',
      'Event or programme' => 'an event or programme',
      _ => via.toLowerCase(),
    };

double _median(List<int> v) {
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2;
}

/// Round a typical amount to something people say: ₹1,000 not ₹987.
int _round(double v) {
  if (v < 100) return v.round();
  if (v < 1000) return (v / 50).round() * 50;
  if (v < 10000) return (v / 100).round() * 100;
  return (v / 1000).round() * 1000;
}

String? _mostCommon(List<String> values) {
  if (values.isEmpty) return null;
  final c = <String, int>{};
  for (final v in values) {
    c[v] = (c[v] ?? 0) + 1;
  }
  return (c.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
      .first
      .key;
}

List<String> _top(List<String> values, int n) {
  final c = <String, int>{};
  for (final v in values) {
    c[v] = (c[v] ?? 0) + 1;
  }
  return [
    for (final e in (c.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(n))
      e.key
  ];
}
