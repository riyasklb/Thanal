import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../data/care/care_models.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../care/care_sheets.dart';
import '../events/event_parts.dart' show eventDateLine;
import '../events/events_screen.dart';
import '../donors/donor_profile_screen.dart';
import '../donors/donors_screen.dart';
import '../medication/medication_round_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../team/member_screen.dart';
import '../team/team_screen.dart';
import '../visitors/visitors_screen.dart';

const _healthTab = 1;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
String _clock(DateTime t) => Formatters.timeOfDay(t.hour, t.minute);

/// What needs someone on this shift, built from the live records and
/// filtered to the signed-in person's role. Overdue first, then today,
/// then coming up. Each item opens the screen where it gets done.
List<AttentionItem> shiftNotices(AppState app, DateTime now) {
  final role = app.auth.role;
  final today = _day(now);
  final out = <AttentionItem>[
    ..._specialDonors(app),
    ..._requests(app),
    ..._events(app, now),
  ];

  if (role.seesCare) {
    out
      ..addAll(_rounds(app, now))
      ..addAll(_hospital(app, now))
      ..addAll(_appointments(app, now))
      ..addAll(medicineStockEnabled ? _stock(app) : const [])
      ..addAll(_courses(app, today))
      ..addAll(_alerts(app));
  }
  if (role.seesResidents) out.addAll(_birthdays(app, now));
  out.addAll(_teamBirthdays(app, now));
  if (role.seesVisitors) out.addAll(_visitors(app, now));
  if (role.seesDonations) out.addAll(_thanks(app, now));

  final rank = {Urgency.overdue: 0, Urgency.today: 1, Urgency.upcoming: 2};
  out.sort((a, b) => rank[a.urgency]!.compareTo(rank[b.urgency]!));
  return out;
}

/// The bell's count: only what needs doing now (overdue and today).
int noticeCount(List<AttentionItem> items) =>
    items.where((i) => i.urgency != Urgency.upcoming).length;

// -------------------------------------------------------------- requests

/// Colleagues asking me (or my role) for something, and ones I took on.
List<AttentionItem> _requests(AppState app) {
  final team = app.team;
  void open(BuildContext c) => TeamScreen.open(c, requests: true);
  return [
    for (final r in team.waitingForMe)
      AttentionItem(
        title: '${r.kind.label} · ${r.fromName}',
        detail: [
          if (r.toGroup) 'To every ${r.toRole!.label.toLowerCase()}',
          if (r.place.isNotEmpty) r.place,
          if (r.message.isNotEmpty) r.message,
        ].join(' · ').ifEmptyThen('Waiting for your answer'),
        urgency: r.urgent ? Urgency.overdue : Urgency.today,
        icon: r.kind.icon,
        when: Formatters.ago(r.createdAt),
        actionLabel: 'Answer',
        open: open,
      ),
    for (final r in team.onMyList)
      AttentionItem(
        title: '${r.kind.label} · for ${r.fromName}',
        detail: 'You said you’re on it — mark it done when it’s sorted',
        urgency: Urgency.today,
        icon: r.kind.icon,
        when: Formatters.ago(r.updatedAt),
        actionLabel: 'Open',
        open: open,
      ),
  ];
}

// ---------------------------------------------------------------- events

/// Checklist items given to me, and events I'm in charge of that aren't
/// ready yet. Due now when the event is today or tomorrow; coming up when
/// it is within the week. Further out stays in Events, not here.
List<AttentionItem> _events(AppState app, DateTime now) {
  final me = app.team.myId;
  if (me == null) return const [];
  final today = _day(now);
  int daysTo(DateTime d) => _day(d).difference(today).inDays;
  String when(int d) => switch (d) {
        <= 0 => 'Event today',
        1 => 'Event tomorrow',
        _ => 'In $d days',
      };
  Urgency? urgency(int d) => d <= 1
      ? Urgency.today
      : d <= 7
          ? Urgency.upcoming
          : null;

  final out = <AttentionItem>[];
  for (final (e, t) in app.events.myTasks(me, now)) {
    final d = daysTo(e.startsAt);
    final u = urgency(d);
    if (u == null) continue;
    out.add(AttentionItem(
      title: t.title,
      detail: 'Your task for ${e.title} · ${eventDateLine(e)}',
      urgency: u,
      icon: Icons.checklist_rounded,
      when: when(d),
      actionLabel: 'Open',
      open: (c) => EventsScreen.open(c, eventId: e.id),
    ));
  }
  for (final e in app.events.upcoming(now)) {
    if (e.inCharge != me || e.tasks.isEmpty) continue;
    final left = e.tasks.where((t) => !t.done).length;
    if (left == 0) continue;
    final d = daysTo(e.startsAt);
    final u = urgency(d);
    if (u == null) continue;
    final ready = e.tasks.length - left;
    out.add(AttentionItem(
      title: 'You’re in charge · ${e.title}',
      detail: '$ready of ${e.tasks.length} ready · ${eventDateLine(e)}',
      urgency: u,
      icon: e.kind.icon,
      when: when(d),
      actionLabel: 'Check',
      open: (c) => EventsScreen.open(c, eventId: e.id),
    ));
  }
  return out;
}

extension on String {
  String ifEmptyThen(String other) => isEmpty ? other : this;
}

// ---------------------------------------------------------------- rounds

List<AttentionItem> _rounds(AppState app, DateTime now) {
  final care = app.care;
  final today = _day(now);
  final out = <AttentionItem>[];
  for (final slot in RoundSlot.values) {
    if (now.hour < slot.fromHour) break; // not started yet
    final current = now.hour < slot.toHour;
    var total = 0, given = 0, recorded = 0;
    for (final r in app.residents) {
      for (final m in r.medications) {
        if (!slot.contains(m.time)) continue;
        final due = DateTime(
            today.year, today.month, today.day, m.time.hour, m.time.minute);
        final rec = care.dose(r.id, today, m);
        final away = care.wasAwayAt(r.id, due) ||
            (r.status != ResidentStatus.present &&
                care.openTripFor(r.id) == null);
        if (away && rec == null) continue;
        total++;
        if (rec != null) recorded++;
        if (rec?.state == DoseState.given) given++;
      }
    }
    final left = total - recorded;
    if (total == 0 || left == 0) continue;
    void open(BuildContext c) => MedicationRoundScreen.open(c, slot: slot);
    if (current) {
      out.add(AttentionItem(
        title: '${slot.label} medicine round',
        detail: recorded == 0
            ? '$total dose${total == 1 ? '' : 's'} to give'
            : '$given of $total given · $left left',
        urgency: Urgency.today,
        icon: Icons.medication_outlined,
        when: 'Now',
        actionLabel: recorded == 0 ? 'Start' : 'Continue',
        open: open,
      ));
    } else {
      out.add(AttentionItem(
        title: '${slot.label} round not finished',
        detail: '$left dose${left == 1 ? '' : 's'} not recorded',
        urgency: Urgency.overdue,
        icon: Icons.medication_outlined,
        when: 'Was due by ${Formatters.timeOfDay(slot.toHour % 24, 0)}',
        actionLabel: 'Open',
        open: open,
      ));
    }
  }
  return out;
}

// -------------------------------------------------------------- hospital

List<AttentionItem> _hospital(AppState app, DateTime now) {
  final out = <AttentionItem>[];
  for (final t in app.care.openTrips) {
    final r = app.residentById(t.residentId);
    if (r == null) continue;
    final days = t.daysAway(now);
    final late = t.expectedBack != null && _day(now).isAfter(_day(t.expectedBack!));
    out.add(AttentionItem(
      title: late
          ? '${r.displayName} not back from hospital'
          : '${r.displayName} is in hospital',
      detail: [
        t.hospital,
        if (t.reason.isNotEmpty) t.reason,
        if (late) 'was expected ${Formatters.relativeDay(t.expectedBack!, now: now).toLowerCase()}',
      ].join(' · '),
      urgency: late || (t.urgent && days == 0) ? Urgency.overdue : Urgency.today,
      icon: Icons.local_hospital_outlined,
      when: t.urgent && days == 0
          ? 'Emergency'
          : days == 0
              ? 'Since ${_clock(t.leftAt)}'
              : 'Day ${days + 1}',
      actionLabel: 'Back home',
      open: (c) => showBackFromHospitalSheet(c, r, t),
    ));
  }
  return out;
}

// ---------------------------------------------------------- appointments

List<AttentionItem> _appointments(AppState app, DateTime now) {
  final today = _day(now);
  final out = <AttentionItem>[];
  for (final a in app.care.upcoming(now, days: 2)) {
    final r = app.residentById(a.residentId);
    if (r == null) continue;
    final day = _day(a.at);
    final where = [r.displayName, if (a.place.isNotEmpty) a.place].join(' · ');
    if (a.overdue(now) && day.isBefore(today)) {
      out.add(AttentionItem(
        title: 'Update: ${a.label}',
        detail: '$where · was ${Formatters.relativeDay(a.at, now: now).toLowerCase()}',
        urgency: Urgency.overdue,
        icon: a.kind.icon,
        when: 'Not updated',
        actionLabel: 'Update',
        open: (c) => showFinishAppointmentSheet(c, a),
      ));
    } else if (day == today) {
      final past = a.at.isBefore(now);
      out.add(AttentionItem(
        title: past ? 'How did it go? ${a.label}' : a.label,
        detail: where,
        urgency: Urgency.today,
        icon: a.kind.icon,
        when: _clock(a.at),
        actionLabel: past ? 'Update' : 'View',
        open: past
            ? (c) => showFinishAppointmentSheet(c, a)
            : (c) => ResidentProfileScreen.open(c, r.id, tab: _healthTab),
      ));
    } else {
      out.add(AttentionItem(
        title: a.label,
        detail: where,
        urgency: Urgency.upcoming,
        icon: a.kind.icon,
        when: 'Tomorrow ${_clock(a.at)}',
        actionLabel: 'View',
        open: (c) => ResidentProfileScreen.open(c, r.id, tab: _healthTab),
      ));
    }
  }
  return out;
}

// ----------------------------------------------------------------- stock

List<AttentionItem> _stock(AppState app) => [
      for (final (r, m, s, days) in app.care.lowStock(app.residents))
        AttentionItem(
          title: days == 0
              ? '${m.name} has run out'
              : '${m.name} running low',
          detail: '${r.displayName} · ${s.count} ${s.unit} left',
          urgency: days == 0
              ? Urgency.overdue
              : days <= 3
                  ? Urgency.today
                  : Urgency.upcoming,
          icon: Icons.inventory_2_outlined,
          when: days == 0 ? 'Order today' : '$days day${days == 1 ? '' : 's'} left',
          actionLabel: 'Count',
          open: (c) => showStockSheet(c, r, m),
        ),
    ];

// --------------------------------------------------------------- courses

List<AttentionItem> _courses(AppState app, DateTime today) => [
      for (final r in app.residents)
        for (final m in r.currentMedicines)
          if (m.endOn != null && _day(m.endOn!) == today)
            AttentionItem(
              title: 'Last day of ${m.name}',
              detail: '${r.displayName} · course ends today',
              urgency: Urgency.upcoming,
              icon: Icons.event_available_outlined,
              when: 'Today',
              actionLabel: 'View',
              open: (c) => ResidentProfileScreen.open(c, r.id, tab: _healthTab),
            ),
    ];

// ---------------------------------------------------------------- alerts

List<AttentionItem> _alerts(AppState app) => [
      for (final a in app.store.alerts)
        if (a.severity.rank <= AlertSeverity.high.rank)
          if (app.residentById(a.residentId) case final r?)
            AttentionItem(
              title: a.title,
              detail: r.displayName,
              urgency: a.severity == AlertSeverity.critical
                  ? Urgency.overdue
                  : Urgency.today,
              icon: a.kind.icon,
              when: a.severity.label,
              actionLabel: 'View',
              open: (c) =>
                  ResidentProfileScreen.open(c, r.id, tab: _healthTab),
            ),
    ];

// ------------------------------------------------------------- birthdays

List<AttentionItem> _birthdays(AppState app, DateTime now) => [
      for (final r in app.store.upcomingBirthdays(1))
        AttentionItem(
          title: r.daysToBirthday(now) == 0
              ? '${r.displayName} turns ${r.age} today'
              : '${r.displayName}’s birthday tomorrow',
          detail: r.daysToBirthday(now) == 0
              ? 'A wish from the team goes a long way'
              : 'Turning ${r.age + 1}',
          urgency: r.daysToBirthday(now) == 0 ? Urgency.today : Urgency.upcoming,
          icon: Icons.cake_outlined,
          when: r.daysToBirthday(now) == 0 ? 'Birthday' : 'Tomorrow',
          actionLabel: 'View',
          open: (c) => ResidentProfileScreen.open(c, r.id),
        ),
    ];

/// Colleagues' birthdays today and tomorrow (only those who share them),
/// and a wish for you on your own.
List<AttentionItem> _teamBirthdays(AppState app, DateTime now) {
  final out = <AttentionItem>[];
  for (final (who, days) in app.team.upcomingBirthdays(1, now)) {
    if (app.team.isMe(who.userId)) {
      if (days == 0) {
        out.add(AttentionItem(
          title: 'Happy birthday, ${who.name}! 🎂',
          detail: 'From everyone at Gandhibhavan',
          urgency: Urgency.today,
          icon: Icons.cake_outlined,
          when: 'Birthday',
        ));
      }
      continue;
    }
    out.add(AttentionItem(
      title: days == 0
          ? '${who.name}’s birthday today'
          : '${who.name}’s birthday tomorrow',
      detail: days == 0
          ? '${who.role.label} · send a wish'
          : '${who.role.label} · a card or a cake?',
      urgency: days == 0 ? Urgency.today : Urgency.upcoming,
      icon: Icons.celebration_outlined,
      when: days == 0 ? 'Birthday' : 'Tomorrow',
      actionLabel: 'Wish',
      open: (c) => MemberScreen.open(c, who.userId),
    ));
  }
  return out;
}

// -------------------------------------------------------------- visitors

List<AttentionItem> _visitors(AppState app, DateTime now) {
  final out = <AttentionItem>[];
  final late = app.guests
      .expectedOn(now)
      .where((g) => g.expectedAt!.isBefore(now.subtract(const Duration(minutes: 30))))
      .toList();
  if (late.isNotEmpty) {
    out.add(AttentionItem(
      title: late.length == 1
          ? '${late.first.who.isEmpty ? 'A visitor' : late.first.who} hasn’t arrived'
          : '${late.length} expected visitors haven’t arrived',
      detail: late.length == 1
          ? 'Expected at ${_clock(late.first.expectedAt!)}'
          : 'Call to check, or cancel the booking',
      urgency: Urgency.today,
      icon: Icons.schedule_rounded,
      when: 'Late',
      actionLabel: 'View',
      open: (c) => VisitorsScreen.open(c),
    ));
  }
  // Still signed in after the gate closes for the day.
  if (now.hour >= 18 && app.guests.inHouse.isNotEmpty) {
    final n = app.guests.peopleInHouse;
    out.add(AttentionItem(
      title: '$n visitor${n == 1 ? '' : 's'} still checked in',
      detail: 'Check them out if they have left',
      urgency: Urgency.today,
      icon: Icons.how_to_reg_outlined,
      when: 'Evening',
      actionLabel: 'View',
      open: (c) => VisitorsScreen.open(c),
    ));
  }
  return out;
}

// --------------------------------------------------- donors' special days

/// A donor who came today on their birthday, anniversary or another day
/// that matters to them — for everyone, so whoever meets them can wish
/// them (or be gentle, on a memorial day).
List<AttentionItem> _specialDonors(AppState app) {
  final role = app.auth.role;
  return [
    for (final v in app.guests.specialToday)
      AttentionItem(
        title: v.happy.isEmpty
            ? '${v.who} is here on a day of remembrance'
            : '${v.who} is here — ${v.what} today ${v.emoji}',
        detail: [
          v.happy.isEmpty
              ? 'Please be gentle and kind with them today'
              : 'Please wish them when you meet them',
          if (v.happy.length > 1) 'also ${v.happy.skip(1).map((d) => d.title).join(', ')}',
          if (v.sombre && v.happy.isNotEmpty) 'also a day of remembrance',
        ].join(' · '),
        urgency: v.stillHere ? Urgency.today : Urgency.upcoming,
        icon: v.happy.isEmpty ? Icons.local_florist_outlined : Icons.cake_outlined,
        when: v.stillHere ? 'Here now' : 'Came at ${_clock(v.checkIn)}',
        actionLabel: role.seesDonations ? 'Profile' : (role.seesVisitors ? 'View' : null),
        open: role.seesDonations
            ? (c) => DonorProfileScreen.open(c, v.donorId)
            : role.seesVisitors
                ? (c) => VisitorsScreen.open(c)
                : null,
      ),
  ];
}

// -------------------------------------------------------------- donations

List<AttentionItem> _thanks(AppState app, DateTime now) {
  final waiting = app.guests.gifts
      .where((g) =>
          !g.thanked &&
          g.checkIn != null &&
          now.difference(g.checkIn!).inDays <= 14)
      .toList();
  if (waiting.isEmpty) return const [];
  final g = waiting.first;
  return [
    AttentionItem(
      title: waiting.length == 1
          ? 'Thank ${g.who.isEmpty ? 'a donor' : g.who}'
          : 'Thank ${waiting.length} donors',
      detail: waiting.length == 1
          ? '${g.amount > 0 ? Formatters.inr(g.amount) : g.purpose.label} · ${Formatters.relativeDay(g.checkIn!, now: now)}'
          : 'Gifts from the last two weeks',
      urgency: Urgency.upcoming,
      icon: Icons.favorite_border_rounded,
      when: 'This week',
      actionLabel: 'View',
      open: (c) => DonorsScreen.open(c),
    ),
  ];
}
