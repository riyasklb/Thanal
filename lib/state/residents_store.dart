import 'package:flutter/foundation.dart';

import '../data/api/alert_engine.dart';
import '../data/api/residents_api.dart';
import '../data/models.dart';

/// Client-side cache over [ResidentsApi]. Screens listen to this; every
/// write goes through the API and the cache is updated from its response.
class ResidentsStore extends ChangeNotifier {
  ResidentsStore({ResidentsApi? api}) : api = api ?? ResidentsApi();

  final ResidentsApi api;

  List<Resident> _items = const [];
  List<Resident> get items => _items;

  bool loading = false;
  Object? error;

  List<AiAlert> _alerts = const [];
  bool analysing = false;
  final _reviewed = <String>{};
  final _celebrations = <String>{};

  bool get loaded => _items.isNotEmpty;

  Resident? byId(String id) {
    for (final r in _items) {
      if (r.id == id) return r;
    }
    return null;
  }

  // ---------------------------------------------------------------- Loads

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      _items = await api.listResidents();
      loading = false;
      notifyListeners();
      await analyse();
    } catch (e) {
      error = e;
      loading = false;
      notifyListeners();
    }
  }

  Future<void> analyse() async {
    analysing = true;
    notifyListeners();
    try {
      _alerts = await api.analyse();
    } finally {
      analysing = false;
      notifyListeners();
    }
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
    return _items.where((r) => r.daysToBirthday(now) <= days).toList()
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

  // ----------------------------------------------------------------- Visits

  List<(Resident, Visit)> get visitsInProgress => [
        for (final r in _items)
          if (r.activeVisit != null) (r, r.activeVisit!),
      ];

  List<(Resident, Visit)> visitsOn(DateTime day) => [
        for (final r in _items)
          for (final v in r.visits)
            if (v.checkIn.year == day.year &&
                v.checkIn.month == day.month &&
                v.checkIn.day == day.day)
              (r, v),
      ]..sort((a, b) => b.$2.checkIn.compareTo(a.$2.checkIn));

  // ----------------------------------------------------------------- Writes


  /// Set by AppState: records who did what in the activity log.
  void Function(String action, String detail)? audit;

  Future<Resident> _apply(Future<Resident> call, [String? action]) async {
    final updated = await call;
    if (action != null) {
      final id = updated.id;
      audit?.call(action, 'Resident ••${id.substring(id.length - 4)}');
    }
    _items = [for (final r in _items) r.id == updated.id ? updated : r];
    if (!_items.any((r) => r.id == updated.id)) _items = [updated, ..._items];
    _reanalyse(updated);
    notifyListeners();
    return updated;
  }

  Future<Resident> admit(Resident r) => _apply(api.admit(r), 'Admitted resident');

  Future<Resident> checkIn(String id,
          {required String visitorName,
          required String relation,
          required VisitPurpose purpose,
          String notes = ''}) =>
      _apply(api.checkIn(id,
          visitorName: visitorName,
          relation: relation,
          purpose: purpose,
          notes: notes), 'Family visit in');

  Future<Resident> checkOut(String id, String visitId, {String notes = ''}) =>
      _apply(api.checkOut(id, visitId, notes: notes), 'Family visit out');

  Future<Resident> addApprovedVisitor(String id,
          {required String name,
          required String relation,
          required String phone,
          required IdProof idProof,
          String idNumber = '',
          bool isGuardian = false}) =>
      _apply(api.addApprovedVisitor(id,
          name: name,
          relation: relation,
          phone: phone,
          idProof: idProof,
          idNumber: idNumber,
          isGuardian: isGuardian), 'Added approved visitor');

  Future<Resident> removeApprovedVisitor(String id, String visitorId) =>
      _apply(api.removeApprovedVisitor(id, visitorId), 'Removed approved visitor');

  Future<Resident> saveCondition(String id, MedicalCondition c) =>
      _apply(api.saveCondition(id, c), 'Updated a health condition');

  String newConditionId(String id) => api.newConditionId(id);

  Future<Resident> recordVitals(String id, Vitals v) =>
      _apply(api.recordVitals(id, v), 'Recorded vitals');

  Future<Resident> addNote(String id, String text) =>
      _apply(api.addNote(id, text), 'Added care note');

  Future<Resident> addAttachments(String id, List<Attachment> files) =>
      _apply(api.addAttachments(id, files), 'Added documents');

  Future<Resident> removeAttachment(String id, String attachmentId) =>
      _apply(api.removeAttachment(id, attachmentId), 'Removed a document');
}
