import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/chat/chat.dart';
import '../data/chat/chat_api.dart';

/// Staff chat: the chat list, the messages of opened chats, read receipts,
/// who is typing and who is online — all live. Started after sign-in,
/// cleared on sign-out.
class ChatStore extends ChangeNotifier {
  ChatStore({ChatApi? api}) : api = api ?? ChatApi() {
    _life = AppLifecycleListener(
      onResume: () {
        _foreground = true;
        final t = activeThread;
        if (t != null) markRead(t);
        loadInbox();
      },
      onPause: () => _foreground = false,
    );
  }

  final ChatApi api;
  late final AppLifecycleListener _life;
  bool _foreground = true;

  String? _me;
  RealtimeChannel? _rows;
  RealtimeChannel? _live;
  Timer? _inboxSoon;
  Timer? _typingSweep;
  DateTime _typingSentAt = DateTime(2000);

  List<ChatThread> threads = const [];
  bool loaded = false;
  String? error;

  final _messages = <String, List<ChatMessage>>{};
  final _olderLeft = <String, bool>{};
  final _members = <String, List<ChatMember>>{};
  final _typing = <String, Map<String, DateTime>>{};

  /// Signed links to photos, by storage path.
  final photoUrls = <String, String>{};

  /// People with Thanal open right now.
  Set<String> online = const {};

  /// The chat on screen — new messages there are read straight away.
  String? activeThread;

  String? get me => _me;

  // ------------------------------------------------------------ Start/stop

  Future<void> start(String me) async {
    _me = me;
    _rows ??= api.watch(
      onMessage: _onMessage,
      onMember: _onMember,
      onThread: _inboxLater,
    );
    _live ??= api.live(
      me: me,
      onOnline: (ids) {
        online = ids;
        notifyListeners();
      },
      onTyping: _onTyping,
    );
    await loadInbox();
  }

  void stop() {
    _inboxSoon?.cancel();
    _typingSweep?.cancel();
    for (final ch in [_rows, _live]) {
      if (ch != null) api.unwatch(ch).catchError((_) {});
    }
    _rows = null;
    _live = null;
    _me = null;
    threads = const [];
    loaded = false;
    error = null;
    activeThread = null;
    online = const {};
    _messages.clear();
    _olderLeft.clear();
    _members.clear();
    _typing.clear();
    photoUrls.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _life.dispose();
    stop();
    super.dispose();
  }

  // ------------------------------------------------------------------ List

  Future<void> loadInbox() async {
    if (_me == null) return;
    try {
      var list = await api.inbox();
      final open = activeThread;
      if (open != null && _foreground) {
        list = [for (final t in list) t.id == open ? t.copyWith(unread: 0) : t];
      }
      threads = list;
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  void _inboxLater() {
    _inboxSoon?.cancel();
    _inboxSoon = Timer(const Duration(milliseconds: 400), loadInbox);
  }

  ChatThread? thread(String id) {
    for (final t in threads) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Chats with something new (muted ones don't count) — for badges.
  int get unreadChats => threads.where((t) => t.unread > 0 && !t.muted).length;

  /// The existing one-to-one chat with [userId], if there is one.
  ChatThread? directWith(String userId) {
    for (final t in threads) {
      if (!t.isGroup && t.otherUser == userId) return t;
    }
    return null;
  }

  // -------------------------------------------------------------- One chat

  List<ChatMessage> messagesOf(String threadId) => _messages[threadId] ?? const [];
  bool loadedMessages(String threadId) => _messages.containsKey(threadId);
  bool hasOlder(String threadId) => _olderLeft[threadId] ?? false;
  List<ChatMember> membersOf(String threadId) => _members[threadId] ?? const [];

  /// Opens a chat on screen: loads it, and marks it read.
  Future<void> open(String threadId) async {
    activeThread = threadId;
    markRead(threadId);
    final futures = <Future<void>>[_loadMembers(threadId)];
    if (!_messages.containsKey(threadId)) {
      futures.add(_loadLatest(threadId));
    }
    await Future.wait(futures);
  }

  void close(String threadId) {
    if (activeThread == threadId) activeThread = null;
  }

  Future<void> _loadLatest(String threadId) async {
    try {
      final list = await api.messages(threadId);
      _messages[threadId] = list;
      _olderLeft[threadId] = list.length >= 60;
      await _links(list);
    } catch (e) {
      _messages[threadId] ??= [];
      error = '$e';
    }
    notifyListeners();
  }

  Future<void> loadOlder(String threadId) async {
    final list = _messages[threadId];
    if (list == null || list.isEmpty || !(hasOlder(threadId))) return;
    _olderLeft[threadId] = false; // one at a time
    try {
      final older = await api.messages(threadId, before: list.first.createdAt);
      _messages[threadId] = [...older, ...?_messages[threadId]];
      _olderLeft[threadId] = older.length >= 60;
      await _links(older);
      notifyListeners();
    } catch (_) {
      _olderLeft[threadId] = true;
    }
  }

  Future<void> _loadMembers(String threadId) async {
    try {
      _members[threadId] = await api.members(threadId);
      notifyListeners();
    } catch (_) {}
  }

  void markRead(String threadId) {
    final i = threads.indexWhere((t) => t.id == threadId);
    if (i >= 0 && threads[i].unread > 0) {
      threads = [...threads]..[i] = threads[i].copyWith(unread: 0);
      notifyListeners();
    }
    api.markRead(threadId);
  }

  /// Has everyone else in the chat read [m] (my message)?
  bool readByAll(ChatMessage m) {
    final others = [
      for (final x in membersOf(m.threadId))
        if (x.userId != _me) x
    ];
    if (others.isEmpty) {
      final at = thread(m.threadId)?.othersReadAt;
      return at != null && !at.isBefore(m.createdAt);
    }
    return others.every((x) => !x.lastReadAt.isBefore(m.createdAt));
  }

  /// Who has read [m], for "Read by" in groups.
  List<String> readBy(ChatMessage m) => [
        for (final x in membersOf(m.threadId))
          if (x.userId != _me && !x.lastReadAt.isBefore(m.createdAt)) x.userId
      ];

  // ------------------------------------------------------------- Sending

  void _put(ChatMessage m) {
    final list = [...?_messages[m.threadId]];
    final i = list.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      list[i] = m;
    } else {
      list.add(m);
    }
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _messages[m.threadId] = list;
  }

  void _bump(ChatMessage m) {
    final i = threads.indexWhere((t) => t.id == m.threadId);
    if (i < 0) return;
    final preview = m.kind == ChatKind.photo
        ? (m.body.isEmpty ? '📷 Photo' : '📷 ${m.body}')
        : m.body;
    final t = threads[i].copyWith(
        lastAt: m.createdAt, lastPreview: preview, lastSender: m.sender, lastKind: m.kind.name);
    threads = [t, ...threads.where((x) => x.id != t.id)];
  }

  Future<void> send(String threadId, String text, {String? replyTo}) async {
    final body = text.trim();
    if (body.isEmpty || _me == null) return;
    final m = ChatMessage(
      id: newId(),
      threadId: threadId,
      sender: _me,
      kind: ChatKind.text,
      body: body,
      replyTo: replyTo,
      createdAt: DateTime.now(),
      state: SendState.sending,
    );
    _put(m);
    _bump(m);
    notifyListeners();
    await _deliver(m);
  }

  Future<void> sendPhoto(String threadId, XFile file, {String caption = '', String? replyTo}) async {
    if (_me == null) return;
    final m = ChatMessage(
      id: newId(),
      threadId: threadId,
      sender: _me,
      kind: ChatKind.photo,
      body: caption.trim(),
      replyTo: replyTo,
      createdAt: DateTime.now(),
      state: SendState.sending,
      localPhoto: file.path,
    );
    _put(m);
    _bump(m);
    notifyListeners();
    await _deliver(m, file: file);
  }

  final _files = <String, XFile>{};

  Future<void> _deliver(ChatMessage m, {XFile? file}) async {
    try {
      var out = m;
      if (m.kind == ChatKind.photo && m.photoPath == null) {
        final f = file ?? _files[m.id];
        if (f == null) throw StateError('photo missing');
        _files[m.id] = f;
        final path = await api.uploadPhoto(m.threadId, f);
        out = m.copyWith(photoPath: path);
        await _links([out]);
      }
      await api.send(out);
      _files.remove(m.id);
      final now = _messages[m.threadId]?.where((x) => x.id == m.id).firstOrNull;
      if (now != null && now.state != SendState.sent) {
        _put(now.copyWith(state: SendState.sent, photoPath: out.photoPath));
      }
    } catch (_) {
      final now = _messages[m.threadId]?.where((x) => x.id == m.id).firstOrNull ?? m;
      _put(now.copyWith(state: SendState.failed));
    }
    notifyListeners();
  }

  Future<void> retry(ChatMessage m) async {
    _put(m.copyWith(state: SendState.sending, createdAt: DateTime.now()));
    notifyListeners();
    await _deliver(m.copyWith(state: SendState.sending));
  }

  /// A failed message I don't want to send after all.
  void discard(ChatMessage m) {
    _messages[m.threadId]?.removeWhere((x) => x.id == m.id);
    _files.remove(m.id);
    notifyListeners();
  }

  Future<void> delete(ChatMessage m) async {
    await api.delete(m);
  }

  // ------------------------------------------------------- Chats & groups

  Future<String> openDirect(String userId) async {
    final have = directWith(userId);
    if (have != null) return have.id;
    final id = await api.openDirect(userId);
    await loadInbox();
    return id;
  }

  Future<String> createGroup(String title, List<String> members) async {
    final id = await api.createGroup(title, members);
    await loadInbox();
    return id;
  }

  Future<void> addMembers(String threadId, List<String> ids) async {
    await api.addMembers(threadId, ids);
    await Future.wait([loadInbox(), _loadMembers(threadId)]);
  }

  Future<void> rename(String threadId, String title) async {
    await api.rename(threadId, title);
    await loadInbox();
  }

  Future<void> leave(String threadId) async {
    await api.leave(threadId);
    close(threadId);
    _messages.remove(threadId);
    threads = threads.where((t) => t.id != threadId).toList();
    notifyListeners();
  }

  Future<void> setMuted(String threadId, bool muted) async {
    await api.setMuted(threadId, muted);
    final i = threads.indexWhere((t) => t.id == threadId);
    if (i >= 0) {
      threads = [...threads]..[i] = threads[i].copyWith(muted: muted);
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- Live

  void _onMessage(Map<String, dynamic> row, bool isNew) {
    if (row.isEmpty || row['id'] == null) return;
    final m = ChatMessage.fromRow(row);
    final list = _messages[m.threadId];
    if (list != null) {
      final mine = list.where((x) => x.id == m.id).firstOrNull;
      _put(ChatMessage(
        id: m.id,
        threadId: m.threadId,
        sender: m.sender,
        kind: m.kind,
        body: m.body,
        photoPath: m.photoPath,
        replyTo: m.replyTo,
        createdAt: m.createdAt,
        deletedAt: m.deletedAt,
        localPhoto: mine?.localPhoto,
      ));
      _links([m]).then((_) => notifyListeners());
    }
    if (isNew && m.sender != null) {
      _typing[m.threadId]?.remove(m.sender);
      if (m.sender != _me && activeThread == m.threadId && _foreground) {
        markRead(m.threadId);
      }
    }
    _inboxLater();
    notifyListeners();
  }

  void _onMember(Map<String, dynamic> row) {
    final threadId = row['thread_id'] as String?;
    if (threadId == null || row['user_id'] == null) return;
    final list = _members[threadId];
    if (list == null) return;
    final m = ChatMember.fromRow(row);
    final i = list.indexWhere((x) => x.userId == m.userId);
    _members[threadId] = i >= 0 ? ([...list]..[i] = m) : [...list, m];
    notifyListeners();
  }

  /// I'm typing in [threadId] (sent at most every few seconds).
  void typing(String threadId) {
    final ch = _live;
    final me = _me;
    if (ch == null || me == null) return;
    final now = DateTime.now();
    if (now.difference(_typingSentAt) < const Duration(milliseconds: 2500)) return;
    _typingSentAt = now;
    api.typing(ch, threadId, me);
  }

  void _onTyping(String threadId, String userId) {
    (_typing[threadId] ??= {})[userId] = DateTime.now();
    notifyListeners();
    _typingSweep ??= Timer.periodic(const Duration(seconds: 1), (_) {
      final cutoff = DateTime.now().subtract(const Duration(seconds: 4));
      var changed = false;
      for (final m in _typing.values) {
        final before = m.length;
        m.removeWhere((_, at) => at.isBefore(cutoff));
        changed |= m.length != before;
      }
      _typing.removeWhere((_, m) => m.isEmpty);
      if (_typing.isEmpty) {
        _typingSweep?.cancel();
        _typingSweep = null;
      }
      if (changed) notifyListeners();
    });
  }

  /// Who is typing in [threadId] right now.
  List<String> typingIn(String threadId) => _typing[threadId]?.keys.toList() ?? const [];

  // --------------------------------------------------------------- Photos

  Future<void> _links(List<ChatMessage> list) async {
    final need = {
      for (final m in list)
        if (m.photoPath != null && !photoUrls.containsKey(m.photoPath)) m.photoPath!
    };
    if (need.isEmpty) return;
    photoUrls.addAll(await api.photoLinks(need.toList()));
  }
}
