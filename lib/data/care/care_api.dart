import 'package:flutter/material.dart' show TimeOfDay;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart';
import 'care_models.dart';

/// Daily care on Supabase: the medicine record and stock, hospital trips,
/// appointments, shift handover and leaving the home. Care team only —
/// the database enforces it.
class CareApi {
  CareApi(this.residents, {SupabaseClient? client}) : _client = client;

  final ResidentsApi residents;
  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _reg = 'residents(register_no)';

  // ------------------------------------------------------------- helpers

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _hm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static TimeOfDay _time(String s) {
    final p = s.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  static DateTime _ts(Object? v) => DateTime.parse(v as String).toLocal();
  static DateTime? _tsOrNull(Object? v) => v == null ? null : _ts(v);
  static DateTime? _dateOrNull(Object? v) =>
      v == null ? null : DateTime.parse(v as String);

  static String _regOf(Map<String, dynamic> r) =>
      (r['residents'] as Map?)?['register_no'] as String? ?? '';

  static List<String> _strings(Object? v) =>
      [for (final x in (v as List? ?? const [])) '$x'];

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException')) {
      throw ApiException('No internet connection. Please try again.');
    }
    if (e is PostgrestException && e.code == 'P0001') {
      throw ApiException(e.message);
    }
    throw ApiException(fallback);
  }

  // ----------------------------------------------------------- medicines

  Future<List<DoseRecord>> doses({required DateTime from}) async {
    try {
      final rows = await _db
          .from('med_doses')
          .select('*, $_reg')
          .gte('day', _day(from))
          .order('at', ascending: true);
      return [for (final r in rows) _dose(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load the medicine record.');
    }
  }

  DoseRecord _dose(Map<String, dynamic> r) => DoseRecord(
        id: r['id'] as String,
        residentId: _regOf(r),
        day: DateTime.parse(r['day'] as String),
        medName: r['med_name'] as String,
        dose: r['dose'] as String? ?? '',
        due: _time(r['due'] as String),
        state: DoseState.values.byName(r['status'] as String),
        note: r['note'] as String? ?? '',
        byName: r['by_name'] as String? ?? '',
        at: _tsOrNull(r['at']),
      );

  HospitalTrip _trip(Map<String, dynamic> r) => HospitalTrip(
        id: r['id'] as String,
        residentId: _regOf(r),
        hospital: r['hospital'] as String,
        reason: r['reason'] as String? ?? '',
        urgent: r['urgent'] as bool? ?? false,
        escort: r['escort'] as String? ?? '',
        leftAt: _ts(r['left_at']),
        expectedBack: _dateOrNull(r['expected_back']),
        returnedAt: _tsOrNull(r['returned_at']),
        outcome: r['outcome'] as String? ?? '',
      );

  /// Everything on record for one resident, for the full-record PDF:
  /// every hospital trip and appointment, and the medicine record since
  /// [dosesFrom].
  Future<(List<HospitalTrip>, List<CareAppointment>, List<DoseRecord>)>
      historyOf(String registerNo, {required DateTime dosesFrom}) async {
    final uuid = residents.dbId(registerNo);
    try {
      final r = await Future.wait([
        _db
            .from('hospital_trips')
            .select('*, $_reg')
            .eq('resident_id', uuid)
            .order('left_at', ascending: false),
        _db
            .from('care_appointments')
            .select('*, $_reg')
            .eq('resident_id', uuid)
            .order('at', ascending: false),
        _db
            .from('med_doses')
            .select('*, $_reg')
            .eq('resident_id', uuid)
            .gte('day', _day(dosesFrom))
            .order('at', ascending: true),
      ]);
      return (
        [for (final x in r[0]) _trip(x)],
        [for (final x in r[1]) _appointment(x)],
        [for (final x in r[2]) _dose(x)],
      );
    } catch (e) {
      _fail(e, 'Couldn’t load their care history.');
    }
  }

  Future<void> markDose(DoseRecord d) async {
    try {
      await _db.from('med_doses').upsert({
        'resident_id': residents.dbId(d.residentId),
        'day': _day(d.day),
        'med_name': d.medName,
        'dose': d.dose,
        'due': _hm(d.due),
        'status': d.state.name,
        'note': d.note,
        'by_name': d.byName,
        'at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'resident_id,day,med_name,due');
    } catch (e) {
      _fail(e, 'Couldn’t save that dose. Please try again.');
    }
  }

  Future<void> clearDose(
      String residentId, DateTime day, String med, TimeOfDay due) async {
    try {
      await _db
          .from('med_doses')
          .delete()
          .eq('resident_id', residents.dbId(residentId))
          .eq('day', _day(day))
          .eq('med_name', med)
          .eq('due', _hm(due));
    } catch (e) {
      _fail(e, 'Couldn’t undo that dose.');
    }
  }

  Future<List<MedStock>> stock() async {
    try {
      final rows = await _db.from('med_stock').select('*, $_reg');
      return [
        for (final r in rows)
          MedStock(
            residentId: _regOf(r),
            medName: r['med_name'] as String,
            count: r['count'] as int? ?? 0,
            unit: r['unit'] as String? ?? 'tablets',
            updatedAt: _tsOrNull(r['updated_at']),
          ),
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load medicine stock.');
    }
  }

  Future<void> setStock(MedStock s) async {
    try {
      await _db.from('med_stock').upsert({
        'resident_id': residents.dbId(s.residentId),
        'med_name': s.medName,
        'count': s.count < 0 ? 0 : s.count,
        'unit': s.unit,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'resident_id,med_name');
    } catch (e) {
      _fail(e, 'Couldn’t save the stock.');
    }
  }

  // ------------------------------------------------------------ hospital

  Future<List<HospitalTrip>> trips({required DateTime since}) async {
    try {
      final rows = await _db
          .from('hospital_trips')
          .select('*, $_reg')
          .or('returned_at.is.null,left_at.gte.${since.toUtc().toIso8601String()}')
          .order('left_at', ascending: false);
      return [
        for (final r in rows)
          HospitalTrip(
            id: r['id'] as String,
            residentId: _regOf(r),
            hospital: r['hospital'] as String,
            reason: r['reason'] as String? ?? '',
            urgent: r['urgent'] as bool? ?? false,
            escort: r['escort'] as String? ?? '',
            leftAt: _ts(r['left_at']),
            expectedBack: _dateOrNull(r['expected_back']),
            returnedAt: _tsOrNull(r['returned_at']),
            outcome: r['outcome'] as String? ?? '',
          ),
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load hospital trips.');
    }
  }

  Future<void> sendToHospital({
    required String residentId,
    required String hospital,
    String reason = '',
    bool urgent = false,
    String escort = '',
    DateTime? expectedBack,
  }) async {
    if (hospital.trim().isEmpty) throw ApiException('Which hospital?');
    try {
      await _db.rpc('send_to_hospital', params: {
        'p_resident': residents.dbId(residentId),
        'p_hospital': hospital.trim(),
        'p_reason': reason.trim(),
        'p_urgent': urgent,
        'p_escort': escort.trim(),
        'p_expected': expectedBack == null ? null : _day(expectedBack),
      });
    } catch (e) {
      if (e.toString().contains('hospital_trips_one_open')) {
        throw ApiException('They are already marked as in hospital.');
      }
      _fail(e, 'Couldn’t save. Please try again.');
    }
  }

  Future<void> backFromHospital(String tripId, String outcome) async {
    try {
      await _db.rpc('back_from_hospital',
          params: {'p_trip': tripId, 'p_outcome': outcome.trim()});
    } catch (e) {
      _fail(e, 'Couldn’t save. Please try again.');
    }
  }

  // -------------------------------------------------------- appointments

  CareAppointment _appointment(Map<String, dynamic> r) => CareAppointment(
        id: r['id'] as String,
        residentId: _regOf(r),
        kind: AppointmentKind.values.byName(r['kind'] as String),
        at: _ts(r['at']),
        title: r['title'] as String? ?? '',
        place: r['place'] as String? ?? '',
        withWhom: r['with_whom'] as String? ?? '',
        notes: r['notes'] as String? ?? '',
        status: AppointmentStatus.values.byName(r['status'] as String),
        outcome: r['outcome'] as String? ?? '',
      );

  Future<List<CareAppointment>> appointments(
      {required DateTime from, required DateTime to}) async {
    try {
      final rows = await _db
          .from('care_appointments')
          .select('*, $_reg')
          .or('status.eq.planned,and(at.gte.${from.toUtc().toIso8601String()},at.lte.${to.toUtc().toIso8601String()})')
          .order('at', ascending: true);
      return [for (final r in rows) _appointment(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load appointments.');
    }
  }

  Future<void> saveAppointment(CareAppointment a) async {
    final row = {
      'resident_id': residents.dbId(a.residentId),
      'kind': a.kind.name,
      'title': a.title.trim(),
      'at': a.at.toUtc().toIso8601String(),
      'place': a.place.trim(),
      'with_whom': a.withWhom.trim(),
      'notes': a.notes.trim(),
      'status': a.status.name,
      'outcome': a.outcome.trim(),
    };
    try {
      if (a.id.isEmpty) {
        await _db.from('care_appointments').insert(row);
      } else {
        await _db.from('care_appointments').update(row).eq('id', a.id);
      }
    } catch (e) {
      _fail(e, 'Couldn’t save the appointment.');
    }
  }

  Future<void> setAppointmentStatus(
      String id, AppointmentStatus status, String outcome) async {
    try {
      await _db.from('care_appointments').update(
          {'status': status.name, 'outcome': outcome.trim()}).eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t save the appointment.');
    }
  }

  // ------------------------------------------------------------ handover

  Future<List<HandoverNote>> handover({required DateTime since}) async {
    try {
      final rows = await _db
          .from('handover_notes')
          .select()
          .gte('at', since.toUtc().toIso8601String())
          .order('at', ascending: false);
      return [
        for (final r in rows)
          HandoverNote(
            id: r['id'] as String,
            shift: Shift.values.byName(r['shift'] as String),
            body: r['body'] as String,
            at: _ts(r['at']),
            urgent: r['urgent'] as bool? ?? false,
            residents: _strings(r['residents']),
            authorName: r['author_name'] as String? ?? '',
            seenBy: _strings(r['seen_by']),
          ),
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load the handover.');
    }
  }

  Future<void> addHandover({
    required Shift shift,
    required String body,
    required bool urgent,
    required List<String> residentIds,
    required String authorName,
  }) async {
    if (body.trim().isEmpty) throw ApiException('Write what the next shift needs to know.');
    try {
      await _db.from('handover_notes').insert({
        'shift': shift.name,
        'body': body.trim(),
        'urgent': urgent,
        'residents': residentIds,
        'author_name': authorName,
      });
    } catch (e) {
      _fail(e, 'Couldn’t save the handover.');
    }
  }

  Future<void> ackHandover(String id, String name) async {
    try {
      await _db.rpc('ack_handover', params: {'p_id': id, 'p_name': name});
    } catch (e) {
      _fail(e, 'Couldn’t save.');
    }
  }

  // ------------------------------------------------------------- leaving

  Future<void> leave({
    required String residentId,
    required ExitKind kind,
    required DateTime at,
    required String notes,
    required List<String> done,
  }) async {
    try {
      await _db.rpc('resident_leave', params: {
        'p_resident': residents.dbId(residentId),
        'p_kind': kind.name,
        'p_at': at.toUtc().toIso8601String(),
        'p_notes': notes.trim(),
        'p_checklist': done,
      });
    } catch (e) {
      _fail(e, 'Couldn’t save. Please try again.');
    }
  }

  Future<void> welcomeBack(String residentId) async {
    try {
      await _db.rpc('resident_return',
          params: {'p_resident': residents.dbId(residentId)});
    } catch (e) {
      _fail(e, 'Couldn’t save. Please try again.');
    }
  }

  // ---------------------------------------------------------------- live

  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('daily-care');
    for (final table in const [
      'med_doses',
      'med_stock',
      'hospital_trips',
      'care_appointments',
      'handover_notes',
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
