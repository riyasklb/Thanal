import 'dart:math';

import '../models.dart';
import 'alert_engine.dart';
import 'seed.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dummy REST-style backend for residents, held in memory.
///
/// Every call is async with realistic latency and enforces the same rules a
/// real server would (e.g. children may only meet approved visitors). Swap
/// this class for an HTTP/Supabase client later — the store and screens
/// depend only on these method signatures.
class ResidentsApi {
  ResidentsApi({DateTime? now}) {
    final t = now ?? DateTime.now();
    for (final r in Seed.residents(t)) {
      _db[r.id] = r;
    }
  }

  final _db = <String, Resident>{};
  final _rand = Random(7);
  int _seq = 1000;

  Future<void> _latency([int base = 350]) =>
      Future<void>.delayed(Duration(milliseconds: base + _rand.nextInt(300)));

  String _id(String prefix) => '$prefix-${_seq++}';

  Resident _get(String id) {
    final r = _db[id];
    if (r == null) throw ApiException('Resident $id not found');
    return r;
  }

  // ----------------------------------------------------------------- Reads

  /// GET /residents
  Future<List<Resident>> listResidents() async {
    await _latency(500);
    return _db.values.toList();
  }

  /// GET /residents/:id
  Future<Resident> getResident(String id) async {
    await _latency(250);
    return _get(id);
  }

  /// POST /alerts/analyse — runs the alerts service over every resident.
  Future<List<AiAlert>> analyse() async {
    await _latency(900);
    final now = DateTime.now();
    return [for (final r in _db.values) ...AlertEngine.analyse(r, now)]
      ..sort((a, b) => a.severity.rank.compareTo(b.severity.rank));
  }

  // ---------------------------------------------------------------- Writes

  /// POST /residents
  Future<Resident> admit(Resident r) async {
    await _latency();
    _db[r.id] = r;
    return r;
  }

  /// POST /residents/:id/visits
  Future<Resident> checkIn(
    String residentId, {
    required String visitorName,
    required String relation,
    required VisitPurpose purpose,
    String notes = '',
  }) async {
    await _latency();
    final r = _get(residentId);
    if (r.activeVisit != null) {
      throw ApiException(
          '${r.firstName} already has a visitor (${r.activeVisit!.visitorName}). Check them out first.');
    }
    final approved = r.approvedVisitors
        .any((v) => v.name.toLowerCase() == visitorName.toLowerCase());
    if (r.isMinor && !approved && purpose != VisitPurpose.official) {
      throw ApiException(
          'Children can only meet approved visitors. Add ${visitorName.isEmpty ? 'the visitor' : visitorName} to the approved list first.');
    }
    final visit = Visit(
      id: _id('V'),
      residentId: residentId,
      visitorName: visitorName,
      relation: relation,
      purpose: purpose,
      checkIn: DateTime.now(),
      notes: notes,
    );
    return _db[residentId] = r.copyWith(visits: [visit, ...r.visits]);
  }

  /// PATCH /residents/:id/visits/:visitId
  Future<Resident> checkOut(String residentId, String visitId,
      {String notes = ''}) async {
    await _latency();
    final r = _get(residentId);
    return _db[residentId] = r.copyWith(visits: [
      for (final v in r.visits)
        v.id == visitId
            ? v.copyWith(
                checkOut: DateTime.now(),
                notes: notes.isEmpty ? v.notes : notes)
            : v,
    ]);
  }

  /// POST /residents/:id/approved-visitors
  Future<Resident> addApprovedVisitor(
    String residentId, {
    required String name,
    required String relation,
    required String phone,
    required IdProof idProof,
    String idNumber = '',
    bool isGuardian = false,
  }) async {
    await _latency();
    final r = _get(residentId);
    if (phone.replaceAll(RegExp(r'\D'), '').length < 10) {
      throw ApiException('Enter a valid 10-digit phone number.');
    }
    String last4(String s) {
      final d = s.replaceAll(RegExp(r'\D'), '');
      return d.length <= 4 ? d : d.substring(d.length - 4);
    }

    final v = ApprovedVisitor(
      id: _id('AV'),
      name: name.trim(),
      relation: relation.trim(),
      phoneLast4: last4(phone),
      idProof: idProof,
      idLast4: last4(idNumber),
      approvedOn: DateTime.now(),
      isGuardian: isGuardian,
    );
    return _db[residentId] =
        r.copyWith(approvedVisitors: [...r.approvedVisitors, v]);
  }

  /// DELETE /residents/:id/approved-visitors/:visitorId
  Future<Resident> removeApprovedVisitor(
      String residentId, String visitorId) async {
    await _latency();
    final r = _get(residentId);
    return _db[residentId] = r.copyWith(
        approvedVisitors:
            r.approvedVisitors.where((v) => v.id != visitorId).toList());
  }

  /// PUT /residents/:id/conditions/:conditionId (creates when id is new)
  Future<Resident> saveCondition(
      String residentId, MedicalCondition c) async {
    await _latency();
    final r = _get(residentId);
    final exists = r.conditions.any((x) => x.id == c.id);
    return _db[residentId] = r.copyWith(
      conditions: exists
          ? [for (final x in r.conditions) x.id == c.id ? c : x]
          : [...r.conditions, c],
    );
  }

  String newConditionId(String residentId) => _id('MC');

  /// POST /residents/:id/vitals
  Future<Resident> recordVitals(String residentId, Vitals v) async {
    await _latency();
    final r = _get(residentId);
    if (v.systolic != null &&
        v.diastolic != null &&
        v.diastolic! >= v.systolic!) {
      throw ApiException('Diastolic must be lower than systolic.');
    }
    return _db[residentId] =
        r.copyWith(vitalsHistory: [...r.vitalsHistory, v]);
  }

  /// POST /residents/:id/notes
  Future<Resident> addNote(String residentId, String text) async {
    await _latency();
    final r = _get(residentId);
    return _db[residentId] = r.copyWith(timeline: [
      ActivityItem(
        kind: ActivityKind.note,
        title: 'Care note',
        detail: text.trim(),
        at: DateTime.now(),
      ),
      ...r.timeline,
    ]);
  }

  Future<Resident> addAttachments(
      String residentId, List<Attachment> files) async {
    await _latency();
    final r = _get(residentId);
    return _db[residentId] = r.copyWith(
      attachments: [...r.attachments, ...files],
      timeline: [
        ActivityItem(
          kind: ActivityKind.note,
          title: '${files.length} file${files.length == 1 ? '' : 's'} added',
          detail: files.map((f) => f.category).toSet().join(', '),
          at: DateTime.now(),
        ),
        ...r.timeline,
      ],
    );
  }

  Future<Resident> removeAttachment(String residentId, String attachmentId) async {
    await _latency();
    final r = _get(residentId);
    return _db[residentId] = r.copyWith(
        attachments: [
      for (final a in r.attachments)
        if (a.id != attachmentId) a,
    ]);
  }
}
