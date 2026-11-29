import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'my_profile.dart';

/// Each person's own details (`public.profiles`). The database lets people
/// read and change only their own row (Super Admin and managers can read
/// everyone's). Photos go to the staff-photos bucket under
/// `self/<user id>/`, so a person on the staff list shows the same face
/// there.
class ProfileApi {
  ProfileApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _bucket = 'staff-photos';
  static const _linkSeconds = 60 * 60 * 24 * 7;

  static const _offline =
      'Can’t reach the server. Check the internet and try again.';

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('TimeoutException')) {
      throw ApiException(_offline);
    }
    if (s.contains('emergency_phone') || s.contains('whatsapp')) {
      throw ApiException('Phone numbers should be 10 digits.');
    }
    if (s.contains('email')) {
      throw ApiException('That email address doesn’t look right.');
    }
    throw ApiException(fallback);
  }

  Future<String?> _link(String? path) async {
    if (path == null) return null;
    try {
      return await _db.storage.from(_bucket).createSignedUrl(path, _linkSeconds);
    } catch (_) {
      return null; // No photo is better than no profile.
    }
  }

  /// The signed-in person's profile (empty if they haven't saved one).
  Future<MyProfile> mine(String userId) async {
    try {
      final row = await _db
          .from('profiles')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) return MyProfile.empty;
      return MyProfile.fromRow(row,
          photoUrl: await _link(row['photo_path'] as String?));
    } catch (e) {
      _fail(e, 'Couldn’t load your profile.');
    }
  }

  /// Saves every field (creates the row the first time).
  Future<MyProfile> save(String userId, MyProfile p) async {
    try {
      final row = await _db
          .from('profiles')
          .upsert({'user_id': userId, ...p.toRow()})
          .select()
          .single();
      return MyProfile.fromRow(row,
          photoUrl: p.photoPath == row['photo_path']
              ? p.photoUrl ?? await _link(row['photo_path'] as String?)
              : await _link(row['photo_path'] as String?));
    } catch (e) {
      _fail(e, 'Couldn’t save your details. Please try again.');
    }
  }

  /// Uploads a photo taken or chosen on this phone; returns its path.
  Future<String> uploadPhoto(String userId, String filePath) async {
    final ext = filePath.split('.').last.toLowerCase();
    final type = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
    final path = 'self/$userId/${DateTime.now().millisecondsSinceEpoch}.'
        '${type == 'image/jpeg' ? 'jpg' : ext}';
    try {
      final file = File(filePath);
      if (await file.length() > 5 * 1024 * 1024) {
        throw ApiException('That photo is too big. Please choose a smaller one.');
      }
      await _db.storage.from(_bucket).upload(path, file,
          fileOptions: FileOptions(contentType: type, upsert: true));
      return path;
    } catch (e) {
      _fail(e, 'Couldn’t upload the photo. Please try again.');
    }
  }

  /// Signed link for a photo path.
  Future<String?> link(String? path) => _link(path);

  /// Removes an old photo file (best effort — never blocks a save).
  void forget(String? path) {
    if (path == null || !path.startsWith('self/')) return;
    _db.storage
        .from(_bucket)
        .remove([path])
        .then<void>((_) {}, onError: (Object _) {});
  }

  /// Photos for the Logins list (admins can read everyone's profile).
  Future<Map<String, String>> photosFor(Iterable<String> userIds) async {
    final ids = userIds.toList();
    if (ids.isEmpty) return const {};
    try {
      final rows = await _db
          .from('profiles')
          .select('user_id, photo_path')
          .inFilter('user_id', ids)
          .not('photo_path', 'is', null);
      final byPath = {
        for (final r in rows) r['photo_path'] as String: r['user_id'] as String
      };
      if (byPath.isEmpty) return const {};
      final res = await _db.storage
          .from(_bucket)
          .createSignedUrlsResult(byPath.keys.toList(), _linkSeconds);
      return {
        for (final r in res.whereType<SignedUrlSuccess>())
          if (byPath[r.path] != null) byPath[r.path]!: r.signedUrl
      };
    } catch (_) {
      return const {};
    }
  }
}
