import 'dart:io';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import 'seed.dart' show Seed;

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Residents on Supabase: profiles, admissions, family visits, approved
/// visitors, conditions, vitals, care notes and documents.
///
/// The database decides who sees what: front office gets who the resident is
/// and their visitors; the care team (super admin, manager, nurse) also
/// gets health, notes and documents. Safeguarding rules (one visitor at a
/// time; children meet approved visitors only) are enforced there too.
///
/// `Resident.id` is the register number (GB-E-0001); the database row id
/// is kept here for writes.
class ResidentsApi {
  ResidentsApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _photos = 'resident-photos';
  static const _docs = 'resident-documents';
  static const _linkSeconds = 60 * 60 * 24 * 7;

  // Links named explicitly: resident_medicines also points at
  // resident_documents (the prescription), which would otherwise give two
  // routes from residents to documents and the whole query fails.
  static const _select = '*, resident_care(*), resident_conditions(*), '
      'resident_vitals(*), resident_notes(*), '
      'resident_documents!resident_documents_resident_id_fkey(*), '
      'approved_visitors(*), resident_visits(*), '
      'resident_medicines!resident_medicines_resident_id_fkey(*)';

  /// register number → database id.
  final _uuid = <String, String>{};

  /// attachment id → path in the documents bucket.
  final _docPaths = <String, String>{};

  /// Database id for a register number (for other tables' writes).
  String dbId(String registerNo) => _rid(registerNo);

  String _rid(String registerNo) =>
      _uuid[registerNo] ?? (throw ApiException('Resident $registerNo not found'));

  // ------------------------------------------------------------- Mapping

  static String _snake(String camel) => camel.replaceAllMapped(
      RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  static T _enum<T extends Enum>(List<T> values, Object? key, T fallback) =>
      values.where((v) => _snake(v.name) == key).firstOrNull ?? fallback;

  static DateTime _time(Object? v, [DateTime? fallback]) => v == null
      ? (fallback ?? DateTime.now())
      : DateTime.parse(v as String).toLocal();

  static DateTime _date(Object? v) =>
      v == null ? DateTime.now() : DateTime.parse(v as String);

  static String? _dayOrNull(DateTime? d) => d == null ? null : _day(d);

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static List<Map<String, dynamic>> _rows(Object? v) => [
        for (final x in (v as List? ?? const []))
          if (x is Map<String, dynamic>) x
      ];

  static TimeOfDay _tod(String v) {
    final p = v.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  static String _clock(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  static MedicinePlan _medicine(Map<String, dynamic> m) => MedicinePlan(
        id: m['id'] as String,
        name: m['name'] as String,
        dose: m['dose'] as String? ?? '',
        form: _enum(MedicineForm.values, m['form'], MedicineForm.other),
        times: [
          for (final t in (m['times'] as List? ?? const [])) _tod('$t'),
        ]..sort((a, b) =>
            (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute)),
        asNeeded: m['as_needed'] as bool? ?? false,
        instructions: m['instructions'] as String? ?? '',
        purpose: m['purpose'] as String? ?? '',
        prescribedBy: m['prescribed_by'] as String? ?? '',
        startOn: _date(m['start_on']),
        endOn: m['end_on'] == null ? null : _date(m['end_on']),
        stoppedOn: m['stopped_on'] == null ? null : _date(m['stopped_on']),
        stopReason: m['stop_reason'] as String? ?? '',
        prescriptionDocId: m['prescription_doc'] as String?,
        addedAt: m['created_at'] == null ? null : _time(m['created_at']),
      );

  Resident _resident(Map<String, dynamic> r, Map<String, String> links) {
    final reg = r['register_no'] as String;
    _uuid[reg] = r['id'] as String;
    final care = r['resident_care'] is Map<String, dynamic>
        ? r['resident_care'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final type = _enum(CareType.values, r['care_type'], CareType.elders);
    final name = r['full_name'] as String;
    final legal = care['legal'] is Map ? care['legal'] as Map : null;

    final docs = _rows(r['resident_documents'])
      ..sort((a, b) => _time(a['added_at']).compareTo(_time(b['added_at'])));
    for (final d in docs) {
      _docPaths[d['id'] as String] = d['storage_path'] as String;
    }

    return Resident(
      id: reg,
      fullName: name,
      dateOfBirth: _date(r['date_of_birth']),
      dobApproximate: r['dob_approximate'] as bool? ?? false,
      gender: r['gender'] as String? ?? '',
      careType: type,
      room: r['room'] as String? ?? '',
      roomId: r['room_id'] as String?,
      admittedBy: r['created_by'] as String?,
      papersNeeded: [for (final x in (r['papers_needed'] as List? ?? const [])) '$x'],
      papersUnavailable: {
        if (r['papers_unavailable'] is Map)
          for (final e in (r['papers_unavailable'] as Map).entries)
            '${e.key}': '${e.value}',
      },
      bedNo: (r['bed_no'] as num?)?.toInt(),
      admittedOn: _time(r['admitted_on']),
      status: _enum(ResidentStatus.values, r['status'], ResidentStatus.present),
      leftOn: r['left_on'] == null ? null : _time(r['left_on']),
      exitKind: r['exit_kind'] as String?,
      exitNotes: r['exit_notes'] as String? ?? '',
      mobility: _enum(Mobility.values, care['mobility'], Mobility.independent),
      bloodGroup: care['blood_group'] as String? ?? '',
      diet: care['diet'] as String? ?? '',
      caseWorker: r['case_worker'] as String? ?? '',
      photoUrl: links['photo:${r['photo_path']}'] ?? Seed.avatar(name, type),
      nativePlace: r['native_place'] as String? ?? '',
      language: r['language'] as String? ?? 'Malayalam',
      allergies: [for (final a in (care['allergies'] as List? ?? const [])) '$a'],
      belongings: [for (final b in (care['belongings'] as List? ?? const [])) '$b'],
      medicines: [
        for (final m in _rows(r['resident_medicines'])) _medicine(m),
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      goals: [
        for (final g in (care['goals'] as List? ?? const []))
          if (g is Map)
            CareGoal(
                title: '${g['title'] ?? ''}',
                progress: ((g['progress'] as num?) ?? 0).toDouble()),
      ],
      legal: legal == null
          ? null
          : LegalInfo(
              authority: '${legal['authority'] ?? ''}',
              caseNumber: '${legal['case_number'] ?? ''}',
              status: '${legal['status'] ?? ''}',
              nextHearing: legal['next_hearing'] == null
                  ? DateTime.now().add(const Duration(days: 14))
                  : DateTime.parse('${legal['next_hearing']}'),
              guardian: legal['guardian'] as String?,
            ),
      conditions: [
        for (final c in _rows(r['resident_conditions']))
          MedicalCondition(
            id: c['id'] as String,
            name: c['name'] as String,
            severity: _enum(ConditionSeverity.values, c['severity'],
                ConditionSeverity.moderate),
            since: _date(c['since']),
            notes: c['notes'] as String? ?? '',
            active: c['active'] as bool? ?? true,
            by: c['created_by'] as String?,
          ),
      ],
      vitalsHistory: [
        for (final v in _rows(r['resident_vitals']))
          Vitals(
            takenAt: _time(v['taken_at']),
            systolic: v['systolic'] as int?,
            diastolic: v['diastolic'] as int?,
            sugar: v['sugar'] as int?,
            pulse: v['pulse'] as int?,
            spo2: v['spo2'] as int?,
            weight: (v['weight'] as num?)?.toDouble(),
            takenBy: v['taken_by'] as String? ?? '',
            by: v['created_by'] as String?,
          ),
      ]..sort((a, b) => a.takenAt.compareTo(b.takenAt)),
      approvedVisitors: [
        for (final v in _rows(r['approved_visitors']))
          ApprovedVisitor(
            id: v['id'] as String,
            name: v['name'] as String,
            relation: v['relation'] as String? ?? '',
            phoneLast4: v['phone_last4'] as String? ?? '',
            idProof: _enum(IdProof.values, v['id_proof'], IdProof.none),
            idLast4: v['id_last4'] as String? ?? '',
            approvedOn: _time(v['approved_on']),
            isGuardian: v['is_guardian'] as bool? ?? false,
            by: v['created_by'] as String?,
          ),
      ],
      visits: [
        for (final v in _rows(r['resident_visits']))
          Visit(
            id: v['id'] as String,
            residentId: reg,
            visitorName: v['visitor_name'] as String,
            relation: v['relation'] as String? ?? '',
            purpose: _enum(VisitPurpose.values, v['purpose'], VisitPurpose.family),
            checkIn: _time(v['check_in']),
            checkOut: v['check_out'] == null ? null : _time(v['check_out']),
            notes: v['notes'] as String? ?? '',
            by: v['created_by'] as String?,
            checkedOutBy: v['checked_out_by'] as String?,
            autoCheckedOut: v['auto_checked_out'] as bool? ?? false,
          ),
      ]..sort((a, b) => b.checkIn.compareTo(a.checkIn)),
      timeline: [
        for (final n in _rows(r['resident_notes']))
          ActivityItem(
            kind: _enum(ActivityKind.values, n['kind'], ActivityKind.note),
            title: n['title'] as String,
            detail: n['detail'] as String? ?? '',
            at: _time(n['at']),
            by: n['created_by'] as String?,
          ),
      ]..sort((a, b) => b.at.compareTo(a.at)),
      attachments: [
        for (final d in docs)
          Attachment(
            id: d['id'] as String,
            category: d['category'] as String? ?? '',
            kind: _enum(AttachmentKind.values, d['kind'], AttachmentKind.document),
            // A link that works for a week; reloaded with the list.
            path: links['doc:${d['storage_path']}'] ?? '',
            name: d['name'] as String? ?? '',
            addedAt: _time(d['added_at']),
            sizeBytes: (d['size_bytes'] as num?)?.toInt() ?? 0,
            by: d['created_by'] as String?,
            title: d['title'] as String? ?? '',
            docDate: d['doc_date'] == null ? null : _date(d['doc_date']),
            expiresOn: d['expires_on'] == null ? null : _date(d['expires_on']),
            notes: d['notes'] as String? ?? '',
            updatedBy: d['updated_by'] as String?,
          ),
      ],
    );
  }

  /// Signed links for every photo and document in [rows].
  Future<Map<String, String>> _links(List<Map<String, dynamic>> rows) async {
    final photos = <String>{};
    final docs = <String>{};
    for (final r in rows) {
      final p = r['photo_path'];
      if (p is String) photos.add(p);
      for (final d in _rows(r['resident_documents'])) {
        docs.add(d['storage_path'] as String);
      }
    }
    // Reuse links that still have a day left: a new link is a new address,
    // and every picture behind it would download again after each save.
    final fresh = DateTime.now().add(const Duration(days: 1));
    Future<void> sign(String bucket, Set<String> paths, String tag) async {
      final need = [
        for (final p in paths)
          if (!(_signed['$tag:$p']?.$2.isAfter(fresh) ?? false)) p
      ];
      if (need.isEmpty) return;
      try {
        final res = await _db.storage
            .from(bucket)
            .createSignedUrlsResult(need, _linkSeconds);
        final until = DateTime.now().add(const Duration(seconds: _linkSeconds));
        for (final s in res.whereType<SignedUrlSuccess>()) {
          _signed['$tag:${s.path}'] = (s.signedUrl, until);
        }
      } catch (_) {
        // Missing pictures are better than a missing list.
      }
    }

    await Future.wait([
      sign(_photos, photos, 'photo'),
      sign(_docs, docs, 'doc'),
    ]);
    return {
      for (final e in _signed.entries) e.key: e.value.$1,
    };
  }

  /// Signed links by "photo:path" / "doc:path", with when they run out.
  final _signed = <String, (String, DateTime)>{};

  // ------------------------------------------------------------- Errors

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException')) {
      throw ApiException(
          'Can’t reach the server. Check the internet and try again.');
    }
    if (e is PostgrestException) {
      // Our own safeguarding messages are written for people already.
      if (e.code == 'P0001') throw ApiException(e.message);
      if (e.code == '42501') {
        throw ApiException('Your role can’t make this change.');
      }
      if (e.code == '23514') {
        throw ApiException('Please check the values entered.');
      }
    }
    if (e is StorageException) {
      throw ApiException(
          'Saved, but a file couldn’t be uploaded. Try adding it again.');
    }
    throw ApiException(fallback);
  }

  // ----------------------------------------------------------------- Reads

  Future<List<Resident>> listResidents() async {
    try {
      final rows = _rows(await _db
          .from('residents')
          .select(_select)
          .order('full_name', ascending: true));
      final links = await _links(rows);
      return [for (final r in rows) _resident(r, links)];
    } catch (e) {
      _fail(e, 'Couldn’t load the residents.');
    }
  }

  Future<Resident> getResident(String registerNo) => _fetch(_rid(registerNo));

  Future<Resident> _fetch(String uuid) async {
    try {
      final row =
          await _db.from('residents').select(_select).eq('id', uuid).single();
      final links = await _links([row]);
      return _resident(row, links);
    } catch (e) {
      _fail(e, 'Couldn’t load this resident.');
    }
  }

  // ---------------------------------------------------------------- Files

  static String _ext(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? 'bin' : path.substring(dot + 1).toLowerCase();
  }

  static String _type(String ext) => switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        'pdf' => 'application/pdf',
        'mp4' => 'video/mp4',
        'mov' => 'video/quicktime',
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        _ => 'application/octet-stream',
      };

  /// Corrects who they are and how they came here. The database checks the
  /// values and writes "Details changed" (with who did it) on their journey.
  /// [admittedOn] only when a manager changed it; [legal] only when changed
  /// (null [legalValue] removes the case details).
  Future<Resident> updateDetails(
    String registerNo, {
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
  }) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('residents').update({
        'full_name': fullName.trim(),
        'date_of_birth': _day(dateOfBirth),
        'dob_approximate': dobApproximate,
        'gender': gender,
        'care_type': _snake(careType.name),
        'native_place': nativePlace.trim(),
        'language': language.trim(),
        'case_worker': caseWorker.trim(),
        if (admittedOn != null)
          'admitted_on': admittedOn.toUtc().toIso8601String(),
      }).eq('id', uuid);
      if (legalChanged) {
        final l = legalValue;
        await _db.from('resident_care').upsert({
          'resident_id': uuid,
          'legal': l == null
              ? null
              : {
                  'authority': l.authority.trim(),
                  'case_number': l.caseNumber.trim(),
                  'status': l.status.trim(),
                  'next_hearing': _day(l.nextHearing),
                  'guardian': l.guardian?.trim(),
                },
        }, onConflict: 'resident_id');
      }
    } catch (e) {
      _fail(e, 'Couldn’t save the changes.');
    }
    return _fetch(uuid);
  }

  /// A new photo of the resident (the old one stays in storage).
  Future<Resident> changePhoto(String registerNo, String localPath) async {
    final uuid = _rid(registerNo);
    try {
      await _uploadPhoto(uuid, localPath);
    } catch (e) {
      _fail(e, 'Couldn’t save the photo. Check the internet and try again.');
    }
    return _fetch(uuid);
  }

  Future<void> _uploadPhoto(String uuid, String local) async {
    final ext = _ext(local);
    final path = '$uuid/photo-${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _db.storage.from(_photos).upload(path, File(local),
        fileOptions: FileOptions(contentType: _type(ext), upsert: true));
    await _db.from('residents').update({'photo_path': path}).eq('id', uuid);
  }

  Future<void> _uploadDocs(String uuid, List<Attachment> files) async {
    final rows = <Map<String, dynamic>>[];
    for (final (i, f) in files.indexed) {
      if (!f.path.startsWith('/')) continue; // already uploaded
      final ext = _ext(f.path);
      final path = '$uuid/${DateTime.now().millisecondsSinceEpoch}-$i.$ext';
      await _db.storage.from(_docs).upload(path, File(f.path),
          fileOptions: FileOptions(contentType: _type(ext)));
      rows.add({
        'resident_id': uuid,
        'category': f.category,
        'kind': f.kind.name,
        'storage_path': path,
        'name': f.name,
        'size_bytes': f.sizeBytes,
        'added_at': f.addedAt.toUtc().toIso8601String(),
        'title': f.title.trim(),
        'doc_date': _dayOrNull(f.docDate),
        'expires_on': _dayOrNull(f.expiresOn),
        'notes': f.notes.trim(),
      });
    }
    if (rows.isNotEmpty) await _db.from('resident_documents').insert(rows);
  }

  // ---------------------------------------------------------------- Writes

  /// Admission: the whole record at once, then photo and papers.
  /// Returns the saved resident with their new register number.
  Future<Resident> admit(Resident r) async {
    String uuid;
    try {
      final res = await _db.rpc('admit_resident', params: {
        'p': {
          'full_name': r.fullName.trim(),
          'date_of_birth': _day(r.dateOfBirth),
          'dob_approximate': r.dobApproximate,
          'gender': r.gender,
          'care_type': _snake(r.careType.name),
          'room': r.room,
          'room_id': r.roomId,
          'bed_no': r.bedNo,
          'admitted_on': r.admittedOn.toUtc().toIso8601String(),
          'status': r.status.name,
          'native_place': r.nativePlace,
          'language': r.language,
          'case_worker': r.caseWorker,
          'mobility': r.mobility.name,
          'blood_group': r.bloodGroup,
          'diet': r.diet,
          'allergies': r.allergies,
          'belongings': r.belongings,
          'medications': const <Object>[], // see resident_medicines
          'goals': [
            for (final g in r.goals) {'title': g.title, 'progress': g.progress}
          ],
          'legal': r.legal == null
              ? null
              : {
                  'authority': r.legal!.authority,
                  'case_number': r.legal!.caseNumber,
                  'status': r.legal!.status,
                  'next_hearing': _day(r.legal!.nextHearing),
                  'guardian': r.legal!.guardian,
                },
          'conditions': [
            for (final c in r.conditions)
              {'name': c.name, 'severity': c.severity.name, 'notes': c.notes}
          ],
          'approved_visitors': [
            for (final v in r.approvedVisitors)
              {
                'name': v.name,
                'relation': v.relation,
                'phone_last4': RegExp(r'^\d{0,4}$').hasMatch(v.phoneLast4)
                    ? v.phoneLast4
                    : '',
                'is_guardian': v.isGuardian,
              }
          ],
          'timeline': [
            for (final t in r.timeline)
              {
                'kind': t.kind.name,
                'title': t.title,
                'detail': t.detail,
                'at': t.at.toUtc().toIso8601String(),
              }
          ],
        },
      });
      uuid = (res as Map)['id'] as String;
      if (r.papersNeeded.isNotEmpty) {
        await _db
            .from('residents')
            .update({'papers_needed': r.papersNeeded}).eq('id', uuid);
      }
    } catch (e) {
      _fail(e, 'Couldn’t admit. Please try again.');
    }
    // Photo and papers after the record exists. If one fails, the
    // admission still stands and the message says what to redo.
    try {
      final photo = r.photoUrl;
      if (photo != null && photo.startsWith('/')) {
        await _uploadPhoto(uuid, photo);
      }
      await _uploadDocs(uuid, r.attachments);
    } catch (e) {
      final saved = await _fetch(uuid);
      throw PartialSave(saved,
          'Admitted as ${saved.id}, but some photos or papers didn’t upload. Add them again from the profile.');
    }
    return _fetch(uuid);
  }

  Future<Resident> checkIn(
    String registerNo, {
    required String visitorName,
    required String relation,
    required VisitPurpose purpose,
    String notes = '',
  }) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_visits').insert({
        'resident_id': uuid,
        'visitor_name': visitorName.trim(),
        'relation': relation.trim(),
        'purpose': purpose.name,
        'notes': notes.trim(),
      });
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw ApiException(
            'Someone is already visiting. Check them out first.');
      }
      _fail(e, 'Couldn’t check the visitor in.');
    } catch (e) {
      _fail(e, 'Couldn’t check the visitor in.');
    }
    return _fetch(uuid);
  }

  Future<Resident> checkOut(String registerNo, String visitId,
      {String notes = ''}) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_visits').update({
        'check_out': DateTime.now().toUtc().toIso8601String(),
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
      }).eq('id', visitId);
    } catch (e) {
      _fail(e, 'Couldn’t check the visitor out.');
    }
    return _fetch(uuid);
  }

  Future<Resident> addApprovedVisitor(
    String registerNo, {
    required String name,
    required String relation,
    required String phone,
    required IdProof idProof,
    String idNumber = '',
    bool isGuardian = false,
  }) async {
    final uuid = _rid(registerNo);
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      throw ApiException('Enter a valid 10-digit phone number.');
    }
    String last4(String s) {
      final d = s.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
      return d.length <= 4 ? d : d.substring(d.length - 4);
    }

    try {
      await _db.from('approved_visitors').insert({
        'resident_id': uuid,
        'name': name.trim(),
        'relation': relation.trim(),
        'phone_last4': digits.substring(digits.length - 4),
        'id_proof': _snake(idProof.name),
        'id_last4': last4(idNumber),
        'is_guardian': isGuardian,
      });
    } catch (e) {
      _fail(e, 'Couldn’t add the visitor.');
    }
    return _fetch(uuid);
  }

  Future<Resident> removeApprovedVisitor(
      String registerNo, String visitorId) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('approved_visitors').delete().eq('id', visitorId);
    } catch (e) {
      _fail(e, 'Couldn’t remove the visitor.');
    }
    return _fetch(uuid);
  }

  static final _isUuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

  /// New conditions get a temporary id until saved.
  String newConditionId(String registerNo) =>
      'new-${DateTime.now().microsecondsSinceEpoch}';

  Future<Resident> saveCondition(String registerNo, MedicalCondition c) async {
    final uuid = _rid(registerNo);
    final row = {
      'name': c.name.trim(),
      'severity': c.severity.name,
      'since': _day(c.since),
      'notes': c.notes.trim(),
      'active': c.active,
    };
    try {
      if (_isUuid.hasMatch(c.id)) {
        await _db.from('resident_conditions').update(row).eq('id', c.id);
      } else {
        await _db
            .from('resident_conditions')
            .insert({...row, 'resident_id': uuid});
      }
    } catch (e) {
      _fail(e, 'Couldn’t save the condition.');
    }
    return _fetch(uuid);
  }

  Future<Resident> recordVitals(String registerNo, Vitals v) async {
    final uuid = _rid(registerNo);
    if (v.systolic != null &&
        v.diastolic != null &&
        v.diastolic! >= v.systolic!) {
      throw ApiException('Diastolic must be lower than systolic.');
    }
    try {
      await _db.from('resident_vitals').insert({
        'resident_id': uuid,
        'taken_at': v.takenAt.toUtc().toIso8601String(),
        'systolic': v.systolic,
        'diastolic': v.diastolic,
        'sugar': v.sugar,
        'pulse': v.pulse,
        'spo2': v.spo2,
        'weight': v.weight,
        'taken_by': v.takenBy,
      });
    } catch (e) {
      _fail(e, 'Couldn’t save the vitals.');
    }
    return _fetch(uuid);
  }

  /// Adds a medicine to the chart, or saves changes to one.
  Future<Resident> saveMedicine(String registerNo, MedicinePlan m) async {
    final uuid = _rid(registerNo);
    final row = {
      'name': m.name.trim(),
      'dose': m.dose.trim(),
      'form': m.form.name,
      'times': m.asNeeded ? const <String>[] : [for (final t in m.times) _clock(t)],
      'as_needed': m.asNeeded,
      'instructions': m.instructions.trim(),
      'purpose': m.purpose.trim(),
      'prescribed_by': m.prescribedBy.trim(),
      'start_on': _day(m.startOn),
      'end_on': m.endOn == null ? null : _day(m.endOn!),
      'prescription_doc': m.prescriptionDocId,
    };
    try {
      if (m.isNew) {
        await _db.from('resident_medicines').insert({...row, 'resident_id': uuid});
      } else {
        await _db.from('resident_medicines').update(row).eq('id', m.id);
      }
    } catch (e) {
      _fail(e, 'Couldn’t save the medicine.');
    }
    return _fetch(uuid);
  }

  /// Takes a medicine off the chart (kept as history), or puts it back.
  Future<Resident> stopMedicine(String registerNo, String medicineId,
      {String reason = '', bool restart = false}) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_medicines').update(restart
          ? {'stopped_on': null, 'stop_reason': '', 'end_on': null}
          : {
              'stopped_on': _day(DateTime.now()),
              'stop_reason': reason.trim(),
            }).eq('id', medicineId);
    } catch (e) {
      _fail(e, 'Couldn’t update the medicine.');
    }
    return _fetch(uuid);
  }

  /// Allergies, food, mobility and blood group.
  Future<Resident> saveHealthDetails(
    String registerNo, {
    required List<String> allergies,
    required String diet,
    required Mobility mobility,
    required String bloodGroup,
  }) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_care').upsert({
        'resident_id': uuid,
        'allergies': [
          for (final a in allergies)
            if (a.trim().isNotEmpty) a.trim()
        ],
        'diet': diet,
        'mobility': _snake(mobility.name),
        'blood_group': bloodGroup,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'resident_id');
    } catch (e) {
      _fail(e, 'Couldn’t save the health details.');
    }
    return _fetch(uuid);
  }

  Future<Resident> addNote(String registerNo, String text) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_notes').insert({
        'resident_id': uuid,
        'kind': 'note',
        'title': 'Care note',
        'detail': text.trim(),
      });
    } catch (e) {
      _fail(e, 'Couldn’t save the note.');
    }
    return _fetch(uuid);
  }

  /// A signed line in the resident's Journey, e.g. "Full record exported".
  Future<Resident> logJourney(
      String registerNo, String title, String detail) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_notes').insert({
        'resident_id': uuid,
        'kind': 'edit',
        'title': title,
        'detail': detail,
      });
    } catch (e) {
      _fail(e, 'Couldn’t save the note.');
    }
    return _fetch(uuid);
  }

  Future<Resident> addAttachments(
      String registerNo, List<Attachment> files) async {
    final uuid = _rid(registerNo);
    try {
      await _uploadDocs(uuid, files);
      await _db.from('resident_notes').insert({
        'resident_id': uuid,
        'kind': 'note',
        'title': '${files.length} file${files.length == 1 ? '' : 's'} added',
        'detail': files.map((f) => f.category).toSet().join(', '),
      });
    } catch (e) {
      _fail(e, 'Couldn’t upload the files.');
    }
    return _fetch(uuid);
  }

  /// Change what a file is called, its kind, dates or note.
  Future<Resident> updateDocument(String registerNo, Attachment a) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('resident_documents').update({
        'category': a.category,
        'title': a.title.trim(),
        'doc_date': _dayOrNull(a.docDate),
        'expires_on': _dayOrNull(a.expiresOn),
        'notes': a.notes.trim(),
      }).eq('id', a.id);
    } catch (e) {
      _fail(e, 'Couldn’t save the details.');
    }
    return _fetch(uuid);
  }

  /// Which papers they should have, and which can't be had (with reason).
  Future<Resident> savePapers(String registerNo,
      {required List<String> needed,
      required Map<String, String> unavailable}) async {
    final uuid = _rid(registerNo);
    try {
      await _db.from('residents').update({
        'papers_needed': needed,
        'papers_unavailable': unavailable,
      }).eq('id', uuid);
    } catch (e) {
      _fail(e, 'Couldn’t save the papers list.');
    }
    return _fetch(uuid);
  }

  Future<Resident> removeAttachment(
      String registerNo, String attachmentId) async {
    final uuid = _rid(registerNo);
    final path = _docPaths[attachmentId];
    try {
      await _db.from('resident_documents').delete().eq('id', attachmentId);
    } catch (e) {
      _fail(e, 'Couldn’t remove the file.');
    }
    if (path != null) {
      _db.storage.from(_docs).remove([path]).then((_) {}).catchError((_) {});
    }
    return _fetch(uuid);
  }

  // ----------------------------------------------------------------- Live

  /// Calls [onChange] when another phone admits someone, records a visit,
  /// vitals or a note. Returns the channel to close on sign-out.
  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('residents');
    for (final table in const [
      'residents',
      'resident_care',
      'resident_conditions',
      'resident_vitals',
      'resident_notes',
      'resident_documents',
      'approved_visitors',
      'resident_visits',
      'resident_medicines',
    ]) {
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onChange(),
      );
    }
    return ch..subscribe();
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}

/// The admission was saved, but some files didn't upload.
class PartialSave extends ApiException {
  PartialSave(this.resident, String message) : super(message);

  final Resident resident;
}
