import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/care/care_api.dart';
import '../data/care/care_models.dart';
import '../data/models.dart';

/// Today's care work, kept live across tablets: medicine record (last two
/// weeks), stock, hospital trips, appointments and shift handover.
class CareStore extends ChangeNotifier {
  CareStore(this.api);

  final CareApi api;

  /// Who is signed in — stamped on doses and handover notes.
  String Function() whoAmI = () => '';

  /// Called after changes that also change residents (hospital, leaving).
  Future<void> Function()? onResidentsChanged;

  /// Records actions in the activity log.
  void Function(String action, String detail)? audit;

  final _doses = <String, DoseRecord>{};
  List<MedStock> _stock = const [];
  List<HospitalTrip> _trips = const [];
  List<CareAppointment> _appointments = const [];
  List<HandoverNote> _handover = const [];

  bool loaded = false;
  bool loading = false;
  Object? error;

  RealtimeChannel? _live;
  Timer? _debounce;

  // ----------------------------------------------------------- lifecycle

  void start() {
    load();
    _live ??= api.watch(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 700), () => load(quiet: true));
    });
  }

  void stop() {
    _debounce?.cancel();
    final ch = _live;
    _live = null;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    _doses.clear();
    _stock = const [];
    _trips = const [];
    _appointments = const [];
    _handover = const [];
    loaded = false;
    notifyListeners();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      loading = true;
      error = null;
      notifyListeners();
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    try {
      final r = await Future.wait([
        api.doses(from: today.subtract(const Duration(days: 13))),
        medicineStockEnabled
            ? api.stock()
            : Future.value(const <MedStock>[]),
        api.trips(since: today.subtract(const Duration(days: 180))),
        api.appointments(
            from: today.subtract(const Duration(days: 60)),
            to: today.add(const Duration(days: 120))),
        handoverEnabled
            ? api.handover(since: today.subtract(const Duration(days: 3)))
            : Future.value(const <HandoverNote>[]),
      ]);
      _doses
        ..clear()
        ..addEntries([
          for (final d in r[0] as List<DoseRecord>) MapEntry(d.key, d)
        ]);
      _stock = r[1] as List<MedStock>;
      _trips = r[2] as List<HospitalTrip>;
      _appointments = r[3] as List<CareAppointment>;
      _handover = r[4] as List<HandoverNote>;
      loaded = true;
      error = null;
    } catch (e) {
      if (!quiet) error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------- medicines

  DoseRecord? dose(String residentId, DateTime day, Medication m) =>
      _doses[doseKey(residentId, day, m.name, m.time)];

  /// The first day this home saved a medicine round (in the loaded window).
  /// Days before it are shown blank, not as missed doses.
  DateTime? get trackingSince {
    DateTime? first;
    for (final d in _doses.values) {
      if (first == null || d.day.isBefore(first)) first = d.day;
    }
    return first;
  }

  /// Whether the resident was out at a hospital at [t].
  bool wasAwayAt(String residentId, DateTime t) => tripsFor(residentId).any(
      (trip) =>
          !trip.leftAt.isAfter(t) &&
          (trip.returnedAt == null || trip.returnedAt!.isAfter(t)));

  /// How many of a resident's medicines are marked given today.
  int givenToday(Resident r, [DateTime? now]) {
    final n = now ?? DateTime.now();
    final day = DateTime(n.year, n.month, n.day);
    return r.medications
        .where((m) => dose(r.id, day, m)?.state == DoseState.given)
        .length;
  }

  /// Every dose record for a resident, newest day first.
  List<DoseRecord> dosesFor(String residentId) => _doses.values
      .where((d) => d.residentId == residentId)
      .toList()
    ..sort((a, b) => b.day.compareTo(a.day));

  Future<void> markDose(Resident r, Medication m, DoseState? state,
      {DateTime? day, String note = ''}) async {
    final now = DateTime.now();
    final d = day ?? DateTime(now.year, now.month, now.day);
    final key = doseKey(r.id, d, m.name, m.time);
    final before = _doses[key];
    final record = state == null
        ? null
        : DoseRecord(
            residentId: r.id,
            day: d,
            medName: m.name,
            dose: m.dose,
            due: m.time,
            state: state,
            note: note,
            byName: whoAmI(),
            at: now,
          );
    // Show it at once; put it back if the save fails.
    record == null ? _doses.remove(key) : _doses[key] = record;
    _adjustStock(r.id, m.name,
        (before?.state == DoseState.given ? 1 : 0) -
            (record?.state == DoseState.given ? 1 : 0));
    notifyListeners();
    try {
      if (record == null) {
        await api.clearDose(r.id, d, m.name, m.time);
      } else {
        await api.markDose(record);
      }
    } catch (_) {
      before == null ? _doses.remove(key) : _doses[key] = before;
      _adjustStock(r.id, m.name,
          (record?.state == DoseState.given ? 1 : 0) -
              (before?.state == DoseState.given ? 1 : 0));
      notifyListeners();
      rethrow;
    }
  }

  void _adjustStock(String residentId, String med, int by) {
    if (by == 0) return;
    _stock = [
      for (final s in _stock)
        s.residentId == residentId && s.medName == med
            ? MedStock(
                residentId: s.residentId,
                medName: s.medName,
                count: s.count + by < 0 ? 0 : s.count + by,
                unit: s.unit,
                updatedAt: DateTime.now())
            : s
    ];
  }

  MedStock? stockOf(String residentId, String med) => _stock
      .where((s) => s.residentId == residentId && s.medName == med)
      .firstOrNull;

  Future<void> setStock(Resident r, Medication m, int count,
      {String unit = 'tablets'}) async {
    await api.setStock(
        MedStock(residentId: r.id, medName: m.name, count: count, unit: unit));
    audit?.call('Updated medicine stock', '${r.displayName} · ${m.name} · $count');
    await load(quiet: true);
  }

  /// Medicines with a week or less left (doses a day from the plan).
  List<(Resident, Medication, MedStock, int)> lowStock(
      List<Resident> residents) {
    final out = <(Resident, Medication, MedStock, int)>[];
    if (!medicineStockEnabled) return out;
    for (final r in residents) {
      final perDay = <String, int>{};
      for (final m in r.medications) {
        perDay[m.name] = (perDay[m.name] ?? 0) + 1;
      }
      for (final m in r.medications) {
        if (out.any((x) => x.$1.id == r.id && x.$2.name == m.name)) continue;
        final s = stockOf(r.id, m.name);
        if (s == null) continue;
        final days = s.daysLeft(perDay[m.name]!);
        if (days <= 7) out.add((r, m, s, days));
      }
    }
    out.sort((a, b) => a.$4.compareTo(b.$4));
    return out;
  }

  // ------------------------------------------------------------ hospital

  List<HospitalTrip> get openTrips => _trips.where((t) => t.open).toList();

  HospitalTrip? openTripFor(String residentId) =>
      _trips.where((t) => t.open && t.residentId == residentId).firstOrNull;

  List<HospitalTrip> tripsFor(String residentId) =>
      _trips.where((t) => t.residentId == residentId).toList();

  Future<void> sendToHospital({
    required Resident resident,
    required String hospital,
    String reason = '',
    bool urgent = false,
    String escort = '',
    DateTime? expectedBack,
  }) async {
    await api.sendToHospital(
      residentId: resident.id,
      hospital: hospital,
      reason: reason,
      urgent: urgent,
      escort: escort,
      expectedBack: expectedBack,
    );
    audit?.call('Sent to hospital', '${resident.displayName} · $hospital');
    await Future.wait([load(quiet: true), ?onResidentsChanged?.call()]);
  }

  Future<void> backFromHospital(Resident resident, HospitalTrip trip,
      String outcome) async {
    await api.backFromHospital(trip.id, outcome);
    audit?.call('Back from hospital', '${resident.displayName} · ${trip.hospital}');
    await Future.wait([load(quiet: true), ?onResidentsChanged?.call()]);
  }

  // -------------------------------------------------------- appointments

  List<CareAppointment> get appointments => _appointments;

  List<CareAppointment> appointmentsOn(DateTime day) => _appointments
      .where((a) =>
          a.status != AppointmentStatus.cancelled &&
          a.at.year == day.year &&
          a.at.month == day.month &&
          a.at.day == day.day)
      .toList()
    ..sort((a, b) => a.at.compareTo(b.at));

  List<CareAppointment> upcoming(DateTime now, {int days = 14}) => _appointments
      .where((a) =>
          a.status == AppointmentStatus.planned &&
          a.at.isBefore(now.add(Duration(days: days))))
      .toList()
    ..sort((a, b) => a.at.compareTo(b.at));

  List<CareAppointment> appointmentsFor(String residentId) => _appointments
      .where((a) => a.residentId == residentId)
      .toList()
    ..sort((a, b) => b.at.compareTo(a.at));

  Future<void> saveAppointment(CareAppointment a, String who) async {
    await api.saveAppointment(a);
    audit?.call(a.id.isEmpty ? 'Booked appointment' : 'Changed appointment',
        '$who · ${a.label}');
    await load(quiet: true);
  }

  Future<void> setAppointmentStatus(CareAppointment a, AppointmentStatus s,
      {String outcome = '', String who = ''}) async {
    await api.setAppointmentStatus(a.id, s, outcome);
    audit?.call('Appointment ${s.label.toLowerCase()}', '$who · ${a.label}');
    await Future.wait([
      load(quiet: true),
      if (s == AppointmentStatus.done) ?onResidentsChanged?.call(),
    ]);
  }

  // ------------------------------------------------------------ handover

  List<HandoverNote> get handover => _handover;

  /// Notes from the shift before this one (and anything urgent since).
  List<HandoverNote> forShift(DateTime now) {
    final shift = Shift.at(now);
    final start = shift.startOn(now);
    final prevStart = start.subtract(const Duration(hours: 8));
    return _handover
        .where((h) => h.at.isAfter(prevStart))
        .toList();
  }

  int unseen(DateTime now) {
    final me = whoAmI();
    return forShift(now)
        .where((h) => h.authorName != me && !h.seenBy.contains(me))
        .length;
  }

  Future<void> addHandover({
    required Shift shift,
    required String body,
    required bool urgent,
    required List<String> residentIds,
  }) async {
    await api.addHandover(
        shift: shift,
        body: body,
        urgent: urgent,
        residentIds: residentIds,
        authorName: whoAmI());
    audit?.call('Wrote shift handover', '${shift.label} shift');
    await load(quiet: true);
  }

  Future<void> markSeen(HandoverNote h) async {
    final me = whoAmI();
    if (me.isEmpty || h.seenBy.contains(me) || h.authorName == me) return;
    _handover = [
      for (final x in _handover)
        x.id == h.id
            ? HandoverNote(
                id: x.id,
                shift: x.shift,
                body: x.body,
                at: x.at,
                urgent: x.urgent,
                residents: x.residents,
                authorName: x.authorName,
                seenBy: [...x.seenBy, me])
            : x
    ];
    notifyListeners();
    try {
      await api.ackHandover(h.id, me);
    } catch (_) {}
  }

  // ------------------------------------------------------------- leaving

  Future<void> leave({
    required Resident resident,
    required ExitKind kind,
    required DateTime at,
    required String notes,
    required List<String> done,
  }) async {
    await api.leave(
        residentId: resident.id,
        kind: kind,
        at: at,
        notes: notes,
        done: done);
    audit?.call('Recorded leaving', '${resident.displayName} · ${kind.label}');
    await Future.wait([load(quiet: true), ?onResidentsChanged?.call()]);
  }

  Future<void> welcomeBack(Resident resident) async {
    await api.welcomeBack(resident.id);
    audit?.call('Welcomed back', resident.displayName);
    await onResidentsChanged?.call();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final ch = _live;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    super.dispose();
  }
}
