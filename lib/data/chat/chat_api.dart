import 'dart:async';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'chat.dart';

/// Staff chat over Supabase. Who may read and write a chat is decided by
/// the database (members only); the app only explains.
class ChatApi {
  ChatApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _bucket = 'chat-photos';
  static const _linkSeconds = 60 * 60 * 24;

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
      throw ApiException('Can’t reach the server. Check the internet and try again.');
    }
    if (e is PostgrestException) {
      final m = e.message;
      for (final known in const [
        'Give the group a name',
        'Add at least one colleague',
        'Only the group admin can add people',
        'Only the group admin can rename it',
        'You can only delete your own messages',
        'Messages can be deleted for a day after sending',
        'This person no longer has a login',
      ]) {
        if (m.contains(known)) throw ApiException('$known.');
      }
      if (e.code == '42501') {
        throw ApiException('You’re not in this chat any more.');
      }
    }
    throw ApiException(fallback);
  }

  // --------------------------------------------------------------- Read

  Future<List<ChatThread>> inbox() async {
    try {
      final rows = (await _db.rpc('chat_inbox') as List).cast<Map<String, dynamic>>();
      DateTime? at(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();
      return [
        for (final r in rows)
          ChatThread(
            id: r['thread_id'] as String,
            isGroup: r['is_group'] as bool? ?? false,
            title: r['title'] as String?,
            otherUser: r['other_user'] as String?,
            members: [for (final m in (r['members'] as List? ?? const [])) '$m'],
            createdAt: at(r['created_at'])!,
            lastAt: at(r['last_message_at']),
            lastPreview: r['last_preview'] as String?,
            lastSender: r['last_sender'] as String?,
            lastKind: r['last_kind'] as String?,
            unread: (r['unread'] as num?)?.toInt() ?? 0,
            muted: r['muted'] as bool? ?? false,
            isAdmin: r['is_admin'] as bool? ?? false,
            othersReadAt: at(r['others_read_at']),
          ),
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load your chats.');
    }
  }

  /// The newest [limit] messages (or those before [before]), oldest first.
  Future<List<ChatMessage>> messages(String threadId,
      {DateTime? before, int limit = 60}) async {
    try {
      var q = _db.from('chat_messages').select().eq('thread_id', threadId);
      if (before != null) {
        q = q.lt('created_at', before.toUtc().toIso8601String());
      }
      final rows = await q.order('created_at', ascending: false).limit(limit);
      return [for (final r in rows.reversed) ChatMessage.fromRow(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load the messages.');
    }
  }

  Future<List<ChatMember>> members(String threadId) async {
    try {
      final rows = await _db
          .from('chat_members')
          .select('user_id, is_admin, last_read_at, joined_at')
          .eq('thread_id', threadId)
          .order('joined_at');
      return [for (final r in rows) ChatMember.fromRow(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load who is in this chat.');
    }
  }

  /// Short-lived links to chat photos.
  Future<Map<String, String>> photoLinks(List<String> paths) async {
    if (paths.isEmpty) return const {};
    try {
      final res = await _db.storage.from(_bucket).createSignedUrlsResult(paths, _linkSeconds);
      return {for (final r in res.whereType<SignedUrlSuccess>()) r.path: r.signedUrl};
    } catch (_) {
      return const {};
    }
  }

  // -------------------------------------------------------------- Write

  Future<void> send(ChatMessage m) async {
    try {
      await _db.from('chat_messages').insert({
        'id': m.id,
        'thread_id': m.threadId,
        'sender': m.sender,
        'kind': m.kind.name,
        'body': m.body,
        'photo_path': m.photoPath,
        'reply_to': m.replyTo,
      });
    } catch (e) {
      // Sent already (a retry after a lost answer): nothing to do.
      if (e is PostgrestException && e.code == '23505') return;
      _fail(e, 'Message not sent. Tap to try again.');
    }
  }

  /// Uploads a picked photo into the chat's folder; returns its path.
  Future<String> uploadPhoto(String threadId, XFile file) async {
    try {
      final name = file.name.toLowerCase();
      final ext = name.endsWith('.png')
          ? 'png'
          : name.endsWith('.webp')
              ? 'webp'
              : name.endsWith('.heic')
                  ? 'heic'
                  : 'jpg';
      final path = '$threadId/${newId()}.$ext';
      await _db.storage.from(_bucket).uploadBinary(
            path,
            await file.readAsBytes(),
            fileOptions: FileOptions(
                contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext'),
          );
      return path;
    } catch (e) {
      _fail(e, 'Photo not sent. Tap to try again.');
    }
  }

  Future<String> openDirect(String other) async {
    try {
      return await _db.rpc('chat_open_direct', params: {'p_other': other}) as String;
    } catch (e) {
      _fail(e, 'Couldn’t open the chat.');
    }
  }

  Future<String> createGroup(String title, List<String> members) async {
    try {
      return await _db.rpc('chat_create_group',
          params: {'p_title': title, 'p_members': members}) as String;
    } catch (e) {
      _fail(e, 'Couldn’t create the group.');
    }
  }

  Future<void> addMembers(String threadId, List<String> members) =>
      _call('chat_add_members', {'p_thread': threadId, 'p_members': members},
          'Couldn’t add them.');

  Future<void> rename(String threadId, String title) =>
      _call('chat_rename', {'p_thread': threadId, 'p_title': title},
          'Couldn’t rename the group.');

  Future<void> leave(String threadId) =>
      _call('chat_leave', {'p_thread': threadId}, 'Couldn’t leave the group.');

  Future<void> markRead(String threadId) =>
      _call('chat_mark_read', {'p_thread': threadId}, '');

  Future<void> setMuted(String threadId, bool muted) => _call(
      'chat_set_muted', {'p_thread': threadId, 'p_muted': muted},
      'Couldn’t change notifications.');

  Future<void> delete(ChatMessage m) async {
    final path = m.photoPath;
    if (path != null) {
      try {
        await _db.storage.from(_bucket).remove([path]);
      } catch (_) {
        // The message still goes; an orphan file is only seen by no one.
      }
    }
    await _call('chat_delete_message', {'p_id': m.id}, 'Couldn’t delete it.');
  }

  Future<void> _call(String fn, Map<String, dynamic> params, String fallback) async {
    try {
      await _db.rpc(fn, params: params);
    } catch (e) {
      if (fallback.isEmpty) return; // quiet (read receipts)
      _fail(e, fallback);
    }
  }

  // --------------------------------------------------------------- Live

  /// Every change to my chats (the database only sends rows I may see).
  RealtimeChannel watch({
    required void Function(Map<String, dynamic> row, bool isNew) onMessage,
    required void Function(Map<String, dynamic> row) onMember,
    required void Function() onThread,
  }) {
    final ch = _db.channel('chat-rows');
    ch
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'chat_messages',
        callback: (p) => onMessage(p.newRecord, true),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'chat_messages',
        callback: (p) => onMessage(p.newRecord, false),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'chat_members',
        callback: (p) {
          if (p.newRecord.isNotEmpty) onMember(p.newRecord);
          onThread();
        },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'chat_threads',
        callback: (_) => onThread(),
      );
    return ch..subscribe();
  }

  /// Who is online, and who is typing where. Typing events carry only ids.
  RealtimeChannel live({
    required String me,
    required void Function(Set<String> online) onOnline,
    required void Function(String threadId, String userId) onTyping,
  }) {
    final ch = _db.channel('chat-live',
        opts: RealtimeChannelConfig(key: me));
    ch
      ..onPresenceSync((_) {
        final ids = <String>{};
        for (final s in ch.presenceState()) {
          for (final p in s.presences) {
            final u = p.payload['user'];
            if (u is String) ids.add(u);
          }
          ids.add(s.key);
        }
        onOnline(ids);
      })
      ..onBroadcast(
        event: 'typing',
        callback: (payload) {
          final t = payload['thread'];
          final u = payload['user'];
          if (t is String && u is String && u != me) onTyping(t, u);
        },
      );
    ch.subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        ch.track({'user': me}).catchError((_) => ChannelResponse.error);
      }
    });
    return ch;
  }

  void typing(RealtimeChannel live, String threadId, String me) {
    live
        .sendBroadcastMessage(
            event: 'typing', payload: {'thread': threadId, 'user': me})
        .catchError((_) => ChannelResponse.error);
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
