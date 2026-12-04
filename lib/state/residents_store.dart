import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/api/alert_engine.dart';
import '../data/api/residents_api.dart';
import '../data/models.dart';

/// Client-side cache over [ResidentsApi]. Screens listen to this; every
/// write goes through the database and the cache is updated from its answer.
/// Alerts and birthdays are worked out on the phone from the real records.
class ResidentsStore extends ChangeNotifier {
  ResidentsStore({ResidentsApi? api}) : api = api ?? ResidentsApi();

  final ResidentsApi api;

  List<Resident> _list = const [];
  List<Resident>? _active;

  List<Resident> get _all => _list;

  /// Every change to the list also clears the cached "living here now"
  /// list, so it can never hold an older (or empty) list.
  set _all(List<Resident> v) {
    _list = v;
    _active = null;
  }

  /// Everyone living in the home now (in hospital and on leave included).
  List<Resident> get items =>
      _active ??= [for (final r in _all) if (!r.hasLeft) r];

  /// People who have left the home — kept for the record.
  List<Resident> get former => [for (final r in _all) if (r.hasLeft) r]
    ..sort((a, b) => (b.leftOn ?? b.admittedOn).compareTo(a.leftOn ?? a.admittedOn));

  bool loading = false;
  Object? error;
  bool _loaded = false;

  /// True once the list has come back — even when it is empty.
  bool get loaded => _loaded;

  List<AiAlert> _alerts = const [];
  bool analysing = false;
  final _reviewed = <String>{};
  final _celebrations = <String>{};

  RealtimeChannel? _live;
  Timer? _debounce;

  Resident? byId(String id) {
    for (final r in _all) {
      if (r.id == id) return r;
    }
    return null;
  }

  // ---------------------------------------------------------------- Loads

  /// After sign-in: load the list and follow changes from other phones.
  void start() {
    load();
    _live ??= api.watch(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 800), _quietReload);
    });
  }

  /// After sign-out: forget everything.
  void stop() {
    _debounce?.cancel();
    final ch = _live;
    _live = null;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    _all = const [];
    _alerts = const [];
    _reviewed.clear();
    _celebrations.clear();
    _loaded = false;
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      _all = await api.listResidents();
      _loaded = true;
      analyse();
    } catch (e, st) {
      error = e;
      // Shows in the debug console, so a failed load is never silent.
      FlutterError.reportError(FlutterErrorDetails(
          exception: e, stack: st, library: 'residents'));
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Reload without spinners — after a change made elsewhere.
  Future<void> refresh() => _quietReload();

  /// Reload without spinners, for live updates.
  Future<void> _quietReload() async {
    try {
      _all = await api.listResidents();
      _loaded = true;
      error = null;
      analyse();
      notifyListeners();
    } catch (_) {
      // Keep what's on screen; the next change or pull-to-refresh retries.
    }
  }

  /// Checks every resident's records for things that need attention.
  void analyse() {
    final now = DateTime.now();
    _alerts = [for (final r in items) ...AlertEngine.analyse(r, now)]
      ..sort((a, b) => a.severity.rank.compareTo(b.severity.rank));
  }

  // ----------------------------------------------------------------- Alerts

  /// Open alerts (not yet reviewed), most severe first.
  List<AiAlert> get alerts =>
      _alerts.where((a) => !_reviewed.contains(a.id)).toList();

  List<AiAlert> alertsFor(String residentId) =>
      alerts.where((a) => a.residentId == residentId).toList();

  bool isReviewed(String alertId) => _reviewed.contains(alertId);

  void markReviewed(String alertId) {
    _reviewed.add(alertId);
    notifyListeners();
  }

  void undoReviewed(String alertId) {
    _reviewed.remove(alertId);
    notifyListeners();
  }

  /// Re-checks one resident instantly after a change (no network wait).
  void _reanalyse(Resident r) {
    _alerts = [
      ..._alerts.where((a) => a.residentId != r.id),
      ...AlertEngine.analyse(r, DateTime.now()),
    ]..sort((a, b) => a.severity.rank.compareTo(b.severity.rank));
  }

  // -------------------------------------------------------------- Birthdays

  /// Residents with a birthday in the next [days] days, soonest first.
  List<Resident> upcomingBirthdays([int days = 60]) {
    final now = DateTime.now();
    return items.where((r) => r.daysToBirthday(now) <= days).toList()
      ..sort((a, b) => a.daysToBirthday(now).compareTo(b.daysToBirthday(now)));
  }

  bool isCelebrationPlanned(String residentId) =>
      _celebrations.contains(residentId);

  void toggleCelebration(String residentId) {
    _celebrations.contains(residentId)
        ? _celebrations.remove(residentId)
        : _celebrations.add(residentId);
    final alert = 'birthday-$residentId';
    if (_celebrations.contains(residentId)) {
      _reviewed.add(alert);
    } else {
      _reviewed.remove(alert);
    }
    notifyListeners();
  }

  // ----------------------------------------------------------------- Counts

  int count(ResidentStatus s) => items.where((r) => r.status == s).length;

  // ----------------------------------------------------------------- Visits

  List<(Resident, Visit)> get visitsInProgress => [
        for (final r in _all)
          if (r.activeVisit != null) (r, r.activeVisit!),
      ];

  List<(Resident, Visit)> visitsOn(DateTime day) => [
        for (final r in _all)
          for (final v in r.visits)
            if (v.checkIn.year == day.year &&
                v.checkIn.month == day.month &&
                v.checkIn.day == day.day)
              (r, v),
      ]..sort((a, b) => b.$2.checkIn.compareTo(a.$2.checkIn));

  // ----------------------------------------------------------------- Writes

  /// Set by AppState: records who did what in the activity log.
  void Function(String action, String detail)? audit;

  void _put(Resident updated, String? action) {
    if (action != null) {
      final id = updated.id;
      audit?.call(action, 'Resident ••${id.substring(id.length - 4)}');
    }
    _all = [for (final r in _all) r.id == updated.id ? updated : r];
    if (!_all.any((r) => r.id == updated.id)) {
      _all = [..._all, updated]
        ..sort((a, b) => a.fullName.compareTo(b.fullName));
    }
    _reanalyse(updated);
    notifyListeners();
  }

  Future<Resident> _apply(Future<Resident> call, [String? action]) async {
    final updated = await call;
    _put(updated, action);
    return updated;
  }

  /// Admits and returns the saved resident with their register number.
  /// If only the photo or papers failed, the resident is still added and
  /// [PartialSave] is thrown so the screen can say what to redo.
  Future<Resident> admit(Resident r) async {
    try {
      return await _apply(api.admit(r), 'Admitted resident');
    } on PartialSave catch (e) {
      _put(e.resident, 'Admitted resident');
      rethrow;
    }
  }

  Future<Resident> checkIn(String id,
          {required String visitorName,
          required String relation,
          required VisitPurpose purpose,
          String notes = ''}) =>
      _apply(
          api.checkIn(id,
              visitorName: visitorName,
              relation: relation,
              purpose: purpose,
              notes: notes),
          'Family visit in');

  Future<Resident> checkOut(String id, String visitId, {String notes = ''}) =>
      _apply(api.checkOut(id, visitId, notes: notes), 'Family visit out');

  Future<Resident> addApprovedVisitor(String id,
          {required String name,
          required String relation,
          required String phone,
          required IdProof idProof,
          String idNumber = '',
          bool isGuardian = false}) =>
      _apply(
          api.addApprovedVisitor(id,
              name: name,
              relation: relation,
              phone: phone,
              idProof: idProof,
              idNumber: idNumber,
              isGuardian: isGuardian),
          'Added approved visitor');

  Future<Resident> removeApprovedVisitor(String id, String visitorId) =>
      _apply(api.removeApprovedVisitor(id, visitorId),
          'Removed approved visitor');

  Future<Resident> saveCondition(String id, MedicalCondition c) =>
      _apply(api.saveCondition(id, c), 'Updated a health condition');

  String newConditionId(String id) => api.newConditionId(id);

  Future<Resident> recordVitals(String id, Vitals v) =>
      _apply(api.recordVitals(id, v), 'Recorded vitals');

  /// Adds or changes a medicine. A [prescription] photo, if given, is
  /// filed under Medical records and linked to the medicine.
  Future<Resident> saveMedicine(String id, MedicinePlan m,
      {Attachment? prescription}) async {
    var plan = m;
    if (prescription != null) {
      final before = {for (final a in byId(id)?.attachments ?? const <Attachment>[]) a.id};
      final withDoc = await addAttachments(id, [prescription]);
      final doc = withDoc.attachments
          .where((a) => !before.contains(a.id))
          .lastOrNull;
      if (doc != null) plan = plan.copyWith(prescriptionDocId: () => doc.id);
    }
    return _apply(api.saveMedicine(id, plan),
        m.isNew ? 'Started a medicine' : 'Changed a medicine');
  }

  Future<Resident> stopMedicine(String id, String medicineId,
          {String reason = ''}) =>
      _apply(api.stopMedicine(id, medicineId, reason: reason),
          'Stopped a medicine');

  Future<Resident> restartMedicine(String id, String medicineId) =>
      _apply(api.stopMedicine(id, medicineId, restart: true),
          'Restarted a medicine');

  Future<Resident> saveHealthDetails(
    String id, {
    required List<String> allergies,
    required String diet,
    required Mobility mobility,
    required String bloodGroup,
  }) =>
      _apply(
          api.saveHealthDetails(id,
              allergies: allergies,
              diet: diet,
              mobility: mobility,
              bloodGroup: bloodGroup),
          'Updated health details');

  Future<Resident> addNote(String id, String text) =>
      _apply(api.addNote(id, text), 'Added care note');

  Future<Resident> logJourney(String id, String title, String detail) =>
      _apply(api.logJourney(id, title, detail));

  Future<Resident> addAttachments(String id, List<Attachment> files) =>
      _apply(api.addAttachments(id, files), 'Added documents');

  Future<Resident> removeAttachment(String id, String attachmentId) =>
      _apply(api.removeAttachment(id, attachmentId), 'Removed a document');

  Future<Resident> updateDetails(
    String id, {
    required String fullName,
    required DateTime dateOfBirth,
    required bool dobApproximate,
    required String gender,
    required CareType careType,
    required String nativePlace,
    required String language,
    required String caseWorker,
    DateTime? admittedOn,
    bool legalChanged = false,
    LegalInfo? legalValue,
  }) =>
      _apply(
          api.updateDetails(id,
              fullName: fullName,
              dateOfBirth: dateOfBirth,
              dobApproximate: dobApproximate,
              gender: gender,
              careType: careType,
              nativePlace: nativePlace,
              language: language,
              caseWorker: caseWorker,
              admittedOn: admittedOn,
              legalChanged: legalChanged,
              legalValue: legalValue),
          'Changed a resident’s details');

  Future<Resident> changePhoto(String id, String localPath) =>
      _apply(api.changePhoto(id, localPath), 'Changed a resident’s photo');

  Future<Resident> updateDocument(String id, Attachment a) =>
      _apply(api.updateDocument(id, a), 'Changed a document’s details');

  Future<Resident> savePapers(String id,
          {required List<String> needed,
          required Map<String, String> unavailable}) =>
      _apply(api.savePapers(id, needed: needed, unavailable: unavailable),
          'Updated papers to keep');

  @override
  void dispose() {
    _debounce?.cancel();
    final ch = _live;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    super.dispose();
  }
}
