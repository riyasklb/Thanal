import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'staff.dart';

/// The staff list on Supabase (`public.staff`), with photos in the private
/// `staff-photos` bucket. Everyone with a login can read; the Super Admin
/// and managers add and edit; only the Super Admin removes. The database
/// enforces this — the app just shows the friendly message.
class StaffApi {
  StaffApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _bucket = 'staff-photos';

  /// How long a photo link works before the list is loaded again.
  static const _linkSeconds = 60 * 60 * 24 * 7;

  /// staff id → photo path in the bucket.
  final _paths = <String, String>{};

  // ------------------------------------------------------------- Mapping

  /// `elderCare` → `elder_care` (the database's department names).
  static String deptKey(Department d) => d.name
      .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  static Department deptFrom(Object? key) => Department.values
      .firstWhere((d) => deptKey(d) == key, orElse: () => Department.office);

  static String? _day(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  Staff _staff(Map<String, dynamic> r, String? photoUrl) {
    final id = '${r['id']}';
    final path = r['photo_path'] as String?;
    if (path == null) {
      _paths.remove(id);
    } else {
      _paths[id] = path;
    }
    return Staff(
      id: id,
      name: r['name'] as String,
      role: r['job'] as String,
      department: deptFrom(r['department']),
      phone: r['phone'] as String,
      responsibilities: [
        for (final x in (r['responsibilities'] as List? ?? const [])) '$x'
      ],
      isHead: r['is_head'] as bool? ?? false,
      workPlace: r['work_place'] as String? ?? '',
      qualification: r['qualification'] as String? ?? '',
      joined: r['joined_on'] == null
          ? null
          : DateTime.parse(r['joined_on'] as String),
      emergencyName: r['emergency_name'] as String? ?? '',
      emergencyPhone: r['emergency_phone'] as String? ?? '',
      photoUrl: photoUrl,
      notes: r['notes'] as String? ?? '',
    );
  }

  Map<String, dynamic> _row(Staff s) => {
        'name': s.name.trim(),
        'job': s.role.trim(),
        'department': deptKey(s.department),
        'phone': s.phone,
        'responsibilities': s.responsibilities,
        'is_head': s.isHead,
        'work_place': s.workPlace.trim(),
        'qualification': s.qualification.trim(),
        'joined_on': _day(s.joined),
        'emergency_name': s.emergencyName.trim(),
        'emergency_phone': s.emergencyPhone.trim(),
        'notes': s.notes.trim(),
      };

  // ------------------------------------------------------------- Errors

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
      if (e.code == '23505') {
        throw ApiException('Someone in the staff list already uses this phone number.');
      }
      if (e.code == '42501') {
        throw ApiException('Only managers can change the staff list.');
      }
      if (e.code == '23514') {
        throw ApiException('Please check the name, job and phone numbers.');
      }
    }
    if (e is StorageException) {
      throw ApiException('The details were saved, but the photo couldn’t be uploaded. Try adding it again.');
    }
    throw ApiException(fallback);
  }

  void _validate(Staff s) {
    if (s.name.trim().length < 3) throw ApiException('Enter their full name.');
    if (s.role.trim().length < 2) throw ApiException('Choose their job.');
    if (!RegExp(r'^\d{10}$').hasMatch(s.phone)) {
      throw ApiException('Phone should be 10 digits.');
    }
    if (s.emergencyPhone.isNotEmpty &&
        !RegExp(r'^\d{10}$').hasMatch(s.emergencyPhone)) {
      throw ApiException('Emergency phone should be 10 digits.');
    }
  }

  // ------------------------------------------------------------- Photos

  Future<Map<String, String>> _links(Iterable<String> paths) async {
    final list = paths.toList();
    if (list.isEmpty) return const {};
    try {
      final res =
          await _db.storage.from(_bucket).createSignedUrlsResult(list, _linkSeconds);
      return {
        for (final r in res.whereType<SignedUrlSuccess>()) r.path: r.signedUrl
      };
    } catch (_) {
      return const {}; // No photos is better than no list.
    }
  }

  /// A photo picked on this phone (a file path) is uploaded; a link to an
  /// existing photo is kept.
  Future<String?> _uploadIfNew(String id, String? photo) async {
    if (photo == null || !photo.startsWith('/')) return null;
    final ext = photo.split('.').last.toLowerCase();
    final type = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
    final path = '$id/${DateTime.now().millisecondsSinceEpoch}.'
        '${type == 'image/jpeg' ? 'jpg' : ext}';
    await _db.storage.from(_bucket).upload(path, File(photo),
        fileOptions: FileOptions(contentType: type, upsert: true));
    return path;
  }

  Future<Staff> _attachPhoto(String id, Staff s, Map<String, dynamic> row) async {
    final old = _paths[id];
    final path = await _uploadIfNew(id, s.photoUrl);
    if (path == null) {
      final links = await _links([?row['photo_path'] as String?]);
      return _staff(row, links[row['photo_path']]);
    }
    final updated = await _db
        .from('staff')
        .update({'photo_path': path})
        .eq('id', int.parse(id))
        .select()
        .single();
    if (old != null && old != path) {
      _db.storage.from(_bucket).remove([old]).then((_) {}).catchError((_) {});
    }
    final links = await _links([path]);
    return _staff(updated, links[path]);
  }

  // --------------------------------------------------------------- CRUD

  Future<List<Staff>> list() async {
    try {
      final rows = await _db.from('staff').select().order('name', ascending: true);
      final links = await _links(
          rows.map((r) => r['photo_path']).whereType<String>());
      return [for (final r in rows) _staff(r, links[r['photo_path']])];
    } catch (e) {
      _fail(e, 'Couldn’t load the staff list.');
    }
  }

  Future<Staff> add(Staff s) async {
    _validate(s);
    Map<String, dynamic> row;
    try {
      row = await _db.from('staff').insert(_row(s)).select().single();
    } catch (e) {
      _fail(e, 'Couldn’t add this person. Please try again.');
    }
    try {
      return await _attachPhoto('${row['id']}', s, row);
    } catch (e) {
      _fail(e, 'Saved, but the photo couldn’t be uploaded.');
    }
  }

  Future<Staff> update(Staff s) async {
    _validate(s);
    Map<String, dynamic> row;
    try {
      row = await _db
          .from('staff')
          .update(_row(s))
          .eq('id', int.parse(s.id))
          .select()
          .single();
    } catch (e) {
      _fail(e, 'Couldn’t save the changes. Please try again.');
    }
    try {
      return await _attachPhoto(s.id, s, row);
    } catch (e) {
      _fail(e, 'Saved, but the photo couldn’t be uploaded.');
    }
  }

  /// Takes someone off the list (they left the house).
  Future<void> remove(String id) async {
    final path = _paths[id];
    try {
      final gone = await _db
          .from('staff')
          .delete()
          .eq('id', int.parse(id))
          .select('id');
      if (gone.isEmpty) {
        throw ApiException('Only the Super Admin can remove people.');
      }
    } catch (e) {
      _fail(e, 'Couldn’t remove this person. Please try again.');
    }
    _paths.remove(id);
    if (path != null) {
      _db.storage.from(_bucket).remove([path]).then((_) {}).catchError((_) {});
    }
  }
}
