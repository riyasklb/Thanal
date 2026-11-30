import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import '../auth/app_role.dart';
import '../auth/auth_api.dart';
import '../staff/staff_api.dart';
import 'team.dart';

/// The team directory (`team_directory()`, work details of every active
/// login) and colleague requests (`team_requests`). Who may see and answer
/// a request is decided by the database; the app only explains.
class TeamApi {
  TeamApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _bucket = 'staff-photos';
  static const _linkSeconds = 60 * 60 * 24 * 7;

  // -------------------------------------------------------------- Errors

  static bool _offline(Object e) {
    final s = e.toString();
    return s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException');
  }

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    if (_offline(e)) {
      throw ApiException(
          'Can’t reach the server. Check the internet and try again.');
    }
    if (e is PostgrestException) {
      final m = e.message;
      if (m.contains('already answered')) {
        throw ApiException('Someone else has already taken this request.');
      }
      if (m.contains('Already closed')) {
        throw ApiException('This request is already closed.');
      }
      if (m.contains('isn\'t for you') || e.code == '42501') {
        throw ApiException('This request isn’t for you any more.');
      }
      if (m.contains('only be taken')) {
        throw ApiException('Requests to a whole group can’t be declined — just leave it for someone else.');
      }
      if (e.code == 'P0002') throw ApiException('This request was removed.');
    }
    throw ApiException(fallback);
  }

  // ----------------------------------------------------------- Directory

  Future<List<TeamMember>> directory() async {
    try {
      final rows = await _db.rpc('team_directory') as List;
      final members = [
        for (final r in rows.cast<Map<String, dynamic>>()) _member(r)
      ];
      final paths = members.map((m) => m.photoPath).whereType<String>().toSet();
      if (paths.isEmpty) return members;
      final links = await _links(paths.toList());
      return [for (final m in members) m.withPhoto(links[m.photoPath])];
    } catch (e) {
      _fail(e, 'Couldn’t load the team.');
    }
  }

  /// Colleagues' birthdays (day and month only), for those who share them.
  Future<Map<String, (int, int)>> birthdays() async {
    try {
      final rows = (await _db.rpc('team_birthdays') as List)
          .cast<Map<String, dynamic>>();
      return {
        for (final r in rows)
          r['user_id'] as String: (
            (r['birth_month'] as num).toInt(),
            (r['birth_day'] as num).toInt(),
          ),
      };
    } catch (e) {
      _fail(e, 'Couldn’t load birthdays.');
    }
  }

  /// Everyone who has ever had a login (names, roles, photos), so every
  /// record can say who made it.
  Future<Map<String, Who>> people() async {
    try {
      final rows = (await _db.rpc('people_names') as List)
          .cast<Map<String, dynamic>>();
      final paths = rows
          .map((r) => r['photo_path'] as String?)
          .whereType<String>()
          .toList();
      final links = paths.isEmpty ? const <String, String>{} : await _links(paths);
      return {
        for (final r in rows)
          r['user_id'] as String: Who(
            userId: r['user_id'] as String,
            name: (r['name'] as String?)?.trim().isNotEmpty == true
                ? (r['name'] as String).trim()
                : 'Someone',
            fullName: r['full_name'] as String? ?? '',
            role: AuthApi.roleFrom(r['role']),
            active: r['active'] as bool? ?? false,
            photoUrl: links[r['photo_path']],
          ),
      };
    } catch (e) {
      _fail(e, 'Couldn’t load names.');
    }
  }

  Future<Map<String, String>> _links(List<String> paths) async {
    try {
      final res = await _db.storage
          .from(_bucket)
          .createSignedUrlsResult(paths, _linkSeconds);
      return {
        for (final r in res.whereType<SignedUrlSuccess>()) r.path: r.signedUrl
      };
    } catch (_) {
      return const {}; // Initials are better than no team.
    }
  }

  static TeamMember _member(Map<String, dynamic> r) => TeamMember(
        userId: r['user_id'] as String,
        name: (r['name'] as String?)?.trim() ?? '',
        preferredName: r['preferred_name'] as String?,
        role: AuthApi.roleFrom(r['role']),
        phone: r['phone'] as String? ?? '',
        whatsapp: r['whatsapp'] as String?,
        email: r['email'] as String?,
        languages: [for (final l in (r['languages'] as List? ?? const [])) '$l'],
        qualification: r['qualification'] as String?,
        photoPath: r['photo_path'] as String?,
        staffId: r['staff_id'] == null ? null : '${r['staff_id']}',
        job: r['job'] as String?,
        department: r['department'] == null
            ? null
            : StaffApi.deptFrom(r['department']),
        workPlace: r['work_place'] as String?,
        isHead: r['is_head'] as bool? ?? false,
        joined: r['joined_on'] == null
            ? null
            : DateTime.parse(r['joined_on'] as String),
        responsibilities: [
          for (final x in (r['responsibilities'] as List? ?? const [])) '$x'
        ],
      );

  // ------------------------------------------------------------ Requests

  static TeamRequest _request(Map<String, dynamic> r) => TeamRequest(
        id: (r['id'] as num).toInt(),
        fromUser: r['from_user'] as String,
        fromName: r['from_name'] as String? ?? '',
        toUser: r['to_user'] as String?,
        toRole: r['to_role'] == null ? null : AuthApi.roleFrom(r['to_role']),
        kind: RequestKind.from(r['kind']),
        message: r['message'] as String? ?? '',
        place: r['place'] as String? ?? '',
        urgent: r['urgent'] as bool? ?? false,
        status: RequestStatus.from(r['status']),
        takenBy: r['taken_by'] as String?,
        takenName: r['taken_name'] as String?,
        closedBy: r['closed_by'] as String?,
        reply: r['reply'] as String? ?? '',
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
        updatedAt: DateTime.parse(r['updated_at'] as String).toLocal(),
      );

  /// Requests this person sent or may answer (the database filters).
  /// Open ones of any age; closed ones from the last two weeks.
  Future<List<TeamRequest>> requests() async {
    try {
      final since = DateTime.now()
          .subtract(const Duration(days: 14))
          .toUtc()
          .toIso8601String();
      final rows = await _db
          .from('team_requests')
          .select()
          .or('status.in.(open,accepted),updated_at.gte.$since')
          .order('created_at', ascending: false)
          .limit(300);
      return [for (final r in rows) _request(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load requests.');
    }
  }

  Future<void> send({
    required String fromUser,
    String? toUser,
    AppRole? toRole,
    required RequestKind kind,
    String message = '',
    String place = '',
    bool urgent = false,
  }) async {
    if ((toUser == null) == (toRole == null)) {
      throw ApiException('Choose who the request is for.');
    }
    if (kind == RequestKind.other && message.trim().isEmpty) {
      throw ApiException('Write what you need.');
    }
    try {
      await _db.from('team_requests').insert({
        'from_user': fromUser,
        'from_name': '',
        'to_user': toUser,
        'to_role': toRole?.key,
        'kind': kind.key,
        'message': message.trim(),
        'place': place.trim(),
        'urgent': urgent,
      });
    } catch (e) {
      _fail(e, 'Couldn’t send the request. Please try again.');
    }
  }

  /// accept · decline · done · cancel
  Future<void> respond(int id, String action, {String reply = ''}) async {
    try {
      await _db.rpc('respond_team_request',
          params: {'p_id': id, 'p_action': action, 'p_reply': reply.trim()});
    } catch (e) {
      _fail(e, 'Couldn’t save your answer. Please try again.');
    }
  }

  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('team');
    ch.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'team_requests',
      callback: (_) => onChange(),
    );
    return ch..subscribe();
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
