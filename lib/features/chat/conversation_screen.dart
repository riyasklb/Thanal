import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../core/widgets/toast.dart';
import '../../data/chat/chat.dart';
import '../../state/app_scope.dart';
import '../../state/chat_store.dart';
import '../staff/staff_parts.dart' show contactStaff;
import 'chat_info_sheet.dart';
import 'chat_parts.dart';

/// One chat, full screen (phones) or as the right-hand panel (tablets).
class ConversationScreen extends StatelessWidget {
  const ConversationScreen({super.key, required this.threadId});
  final String threadId;

  static Future<void> open(BuildContext context, String threadId) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ConversationScreen(threadId: threadId)));

  @override
  Widget build(BuildContext context) =>
      ConversationView(threadId: threadId, embedded: false);
}

class ConversationView extends StatefulWidget {
  const ConversationView({super.key, required this.threadId, this.embedded = false});
  final String threadId;

  /// Inside the tablet panel (no back button).
  final bool embedded;

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final ChatStore _chat;

  ChatMessage? _replyTo;

  /// Messages that were unread when the chat opened ("3 unread messages").
  int _unreadAtOpen = 0;
  bool _showDown = false;
  int _newBelow = 0;
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    _chat = AppScope.read(context).chat;
    _unreadAtOpen = _chat.thread(widget.threadId)?.unread ?? 0;
    _chat.open(widget.threadId);
    _scroll.addListener(_onScroll);
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _chat.close(widget.threadId);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final away = _scroll.hasClients && _scroll.offset > 400;
    if (away != _showDown) setState(() => _showDown = away);
    if (!away && _newBelow > 0) setState(() => _newBelow = 0);
    // Near the top (the list is reversed): fetch older messages.
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) {
      _chat.loadOlder(widget.threadId);
    }
  }

  void _toBottom() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    setState(() => _newBelow = 0);
  }

  // --------------------------------------------------------------- Sending

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    _chat.send(widget.threadId, text, replyTo: _replyTo?.id);
    _input.clear();
    setState(() => _replyTo = null);
    _toBottom();
  }

  Future<void> _attach() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _AttachChoice(
                icon: Icons.photo_camera_rounded,
                label: 'Camera',
                color: const Color(0xFFD9534F),
                onTap: () => Navigator.pop(s, ImageSource.camera),
              ),
              _AttachChoice(
                icon: Icons.photo_library_rounded,
                label: 'Gallery',
                color: const Color(0xFF7B5CC4),
                onTap: () => Navigator.pop(s, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source, imageQuality: 82, maxWidth: 2000);
    } catch (_) {
      if (mounted) showToast('Couldn’t open the ${source == ImageSource.camera ? 'camera' : 'photos'}.', tone: ToastTone.error);
      return;
    }
    if (file == null || !mounted) return;
    final caption = await Navigator.of(context).push<String>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PhotoPreview(file: file!, initial: _input.text, to: _title()),
    ));
    if (caption == null || !mounted) return;
    _chat.sendPhoto(widget.threadId, file, caption: caption, replyTo: _replyTo?.id);
    _input.clear();
    setState(() => _replyTo = null);
    _toBottom();
  }

  String _title() {
    final t = _chat.thread(widget.threadId);
    return t == null ? 'Chat' : threadTitle(context, t);
  }

  // --------------------------------------------------------------- Actions

  void _reply(ChatMessage m) {
    HapticFeedback.selectionClick();
    setState(() => _replyTo = m);
    _focus.requestFocus();
  }

  Future<void> _actions(ChatMessage m) async {
    final mine = m.sender == _chat.me;
    if (mine && m.state == SendState.failed) return _failed(m);
    if (m.deleted || m.kind == ChatKind.system) return;
    HapticFeedback.mediumImpact();
    final thread = _chat.thread(widget.threadId);
    final canDelete = mine && m.state == SendState.sent &&
        DateTime.now().difference(m.createdAt) < const Duration(days: 1);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.reply_rounded), title: const Text('Reply'), onTap: () => Navigator.pop(s, 'reply')),
            if (m.body.isNotEmpty)
              ListTile(leading: const Icon(Icons.copy_rounded), title: const Text('Copy text'), onTap: () => Navigator.pop(s, 'copy')),
            if (mine && thread?.isGroup == true)
              ListTile(leading: const Icon(Icons.info_outline_rounded), title: const Text('Who has read it'), onTap: () => Navigator.pop(s, 'info')),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.attention),
                title: const Text('Delete for everyone', style: TextStyle(color: AppColors.attention)),
                onTap: () => Navigator.pop(s, 'delete'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'reply':
        _reply(m);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.body));
        if (mounted) showToast('Copied');
      case 'info':
        _readInfo(m);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Delete this message?'),
            content: const Text('It will be removed for everyone in this chat.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.attention),
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (ok != true) return;
        try {
          await _chat.delete(m);
        } catch (e) {
          if (mounted) showToast('$e', tone: ToastTone.error);
        }
    }
  }

  Future<void> _failed(ChatMessage m) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              leading: Icon(Icons.error_outline_rounded, color: AppColors.attention),
              title: Text('Not sent'),
              subtitle: Text('Check the internet, then try again.'),
            ),
            ListTile(leading: const Icon(Icons.refresh_rounded), title: const Text('Try again'), onTap: () => Navigator.pop(s, 'retry')),
            ListTile(leading: const Icon(Icons.delete_outline_rounded), title: const Text('Don’t send'), onTap: () => Navigator.pop(s, 'discard')),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == 'retry') _chat.retry(m);
    if (action == 'discard') _chat.discard(m);
  }

  void _readInfo(ChatMessage m) {
    final read = _chat.readBy(m);
    final waiting = [
      for (final x in _chat.membersOf(m.threadId))
        if (x.userId != _chat.me && !read.contains(x.userId)) x.userId
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (s) {
        final text = Theme.of(s).textTheme;
        Widget person(String id, bool done) => ListTile(
              leading: PersonAvatar(userId: id, size: 40, showOnline: false),
              title: Text(chatName(s, id)),
              trailing: Icon(done ? Icons.done_all_rounded : Icons.done_rounded,
                  color: done ? ChatColors.read : AppColors.muted),
            );
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Text('Read by ${read.length} of ${read.length + waiting.length}', style: text.titleMedium),
              ),
              for (final id in read) person(id, true),
              if (waiting.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('Not read yet', style: text.labelLarge?.copyWith(color: AppColors.muted)),
                ),
                for (final id in waiting) person(id, false),
              ],
            ],
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------------- Build

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final chat = app.chat;
    final thread = chat.thread(widget.threadId);
    final messages = chat.messagesOf(widget.threadId);

    // New messages arrived while scrolled up.
    if (messages.length > _lastCount && _lastCount > 0 && _showDown) {
      final added = messages.skip(_lastCount).where((m) => m.sender != chat.me).length;
      if (added > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _newBelow += added);
        });
      }
    }
    _lastCount = messages.length;

    final body = Column(
      children: [
        _Header(threadId: widget.threadId, embedded: widget.embedded),
        Expanded(
          child: ChatWallpaper(
            child: Stack(
              children: [
                if (!chat.loadedMessages(widget.threadId))
                  const Center(child: CircularProgressIndicator(color: AppColors.forest))
                else if (messages.isEmpty)
                  _Hello(thread: thread)
                else
                  _MessageList(
                    controller: _scroll,
                    messages: messages,
                    isGroup: thread?.isGroup ?? false,
                    unreadAtOpen: _unreadAtOpen,
                    onReply: _reply,
                    onLongPress: _actions,
                    onTapFailed: _failed,
                    onJumpTo: (_) {},
                  ),
                Positioned(
                  right: 14,
                  bottom: 12,
                  child: AnimatedScale(
                    scale: _showDown ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        FloatingActionButton.small(
                          heroTag: null,
                          onPressed: _toBottom,
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.forest,
                          elevation: 3,
                          child: const Icon(Icons.keyboard_double_arrow_down_rounded),
                        ),
                        if (_newBelow > 0)
                          Positioned(top: -6, right: -4, child: CountBadge(_newBelow)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _Composer(
          controller: _input,
          focus: _focus,
          replyTo: _replyTo,
          onCancelReply: () => setState(() => _replyTo = null),
          onSend: _send,
          onAttach: _attach,
          onTyping: () => chat.typing(widget.threadId),
          enabled: thread != null,
        ),
      ],
    );

    if (widget.embedded) return body;
    return Scaffold(backgroundColor: ChatColors.wall, body: body);
  }
}

// ------------------------------------------------------------------ Header

class _Header extends StatelessWidget {
  const _Header({required this.threadId, required this.embedded});
  final String threadId;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final chat = app.chat;
    final t = chat.thread(threadId);
    final typing = chat.typingIn(threadId);

    String subtitle;
    Color subColor = AppColors.textSecondary;
    if (t == null) {
      subtitle = '';
    } else if (typing.isNotEmpty) {
      subtitle = t.isGroup ? '${chatName(context, typing.first)} is typing…' : 'typing…';
      subColor = ChatColors.unread;
    } else if (t.isGroup) {
      final names = [
        for (final id in t.members)
          if (id != chat.me) chatName(context, id)
      ];
      subtitle = names.isEmpty ? 'Only you' : '${names.join(', ')}, You';
    } else if (chat.online.contains(t.otherUser)) {
      subtitle = 'online';
      subColor = ChatColors.unread;
    } else {
      final who = app.team.who(t.otherUser);
      subtitle = who == null ? '' : who.role.label;
    }

    final member = t == null || t.isGroup ? null : app.team.byId(t.otherUser);

    return Material(
      color: AppColors.ivory,
      elevation: 0.5,
      shadowColor: Colors.black26,
      child: SafeArea(
        bottom: false,
        top: !embedded,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              if (!embedded)
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                )
              else
                const SizedBox(width: 14),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: t == null ? null : () => showChatInfo(context, t),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        if (t != null) ThreadAvatar(thread: t, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t == null ? 'Chat' : threadTitle(context, t),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                              if (subtitle.isNotEmpty)
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: Text(subtitle,
                                      key: ValueKey(subtitle),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(fontSize: 12.5, color: subColor)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (member != null && member.phone.isNotEmpty)
                IconButton(
                  tooltip: 'Call ${member.callName}',
                  onPressed: () => contactStaff(context, member.phone),
                  icon: const Icon(Icons.call_outlined, color: AppColors.forest),
                ),
              if (t != null)
                IconButton(
                  tooltip: t.isGroup ? 'Group info' : 'Chat info',
                  onPressed: () => showChatInfo(context, t),
                  icon: const Icon(Icons.more_vert_rounded),
                ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// An empty chat: a friendly start.
class _Hello extends StatelessWidget {
  const _Hello({required this.thread});
  final ChatThread? thread;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = thread;
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t != null) ThreadAvatar(thread: t, size: 72),
            const SizedBox(height: 12),
            Text(t == null ? 'Say hello' : threadTitle(context, t),
                style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              'Messages here are only for the people in this chat.\nSay hello 👋',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- Messages

sealed class _Item {}

class _DayItem extends _Item {
  _DayItem(this.day);
  final DateTime day;
}

class _UnreadItem extends _Item {
  _UnreadItem(this.count);
  final int count;
}

class _MsgItem extends _Item {
  _MsgItem(this.m, {required this.first, required this.last});
  final ChatMessage m;

  /// First / last of a run by the same person (name + tail on the first).
  final bool first;
  final bool last;
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.controller,
    required this.messages,
    required this.isGroup,
    required this.unreadAtOpen,
    required this.onReply,
    required this.onLongPress,
    required this.onTapFailed,
    required this.onJumpTo,
  });

  final ScrollController controller;
  final List<ChatMessage> messages;
  final bool isGroup;
  final int unreadAtOpen;
  final ValueChanged<ChatMessage> onReply;
  final ValueChanged<ChatMessage> onLongPress;
  final ValueChanged<ChatMessage> onTapFailed;
  final ValueChanged<String> onJumpTo;

  static bool _sameRun(ChatMessage a, ChatMessage b) =>
      a.kind != ChatKind.system &&
      b.kind != ChatKind.system &&
      a.sender == b.sender &&
      DateUtils.isSameDay(a.createdAt, b.createdAt) &&
      b.createdAt.difference(a.createdAt).inMinutes.abs() < 3;

  List<_Item> _items(String? me) {
    final out = <_Item>[];
    // Where the "unread" line goes: before the first of the last N
    // messages from others.
    String? unreadFrom;
    if (unreadAtOpen > 0) {
      var n = 0;
      for (final m in messages.reversed) {
        if (m.sender != me && m.kind != ChatKind.system) {
          n++;
          if (n == unreadAtOpen) {
            unreadFrom = m.id;
            break;
          }
        }
      }
    }
    for (var i = 0; i < messages.length; i++) {
      final m = messages[i];
      final prev = i > 0 ? messages[i - 1] : null;
      final next = i < messages.length - 1 ? messages[i + 1] : null;
      if (prev == null || !DateUtils.isSameDay(prev.createdAt, m.createdAt)) {
        out.add(_DayItem(m.createdAt));
      }
      if (m.id == unreadFrom) out.add(_UnreadItem(unreadAtOpen));
      out.add(_MsgItem(m,
          first: prev == null || !_sameRun(prev, m) || m.id == unreadFrom,
          last: next == null || !_sameRun(m, next)));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final chat = AppScope.of(context).chat;
    final items = _items(chat.me).reversed.toList();
    final byId = {for (final m in messages) m.id: m};
    final wide = MediaQuery.sizeOf(context).width;

    return ListView.builder(
      controller: controller,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      itemCount: items.length + (chat.hasOlder(messages.first.threadId) ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= items.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.forest))),
          );
        }
        return switch (items[i]) {
          _DayItem(:final day) => _Chip(label: chatDayLabel(day)),
          _UnreadItem(:final count) => _UnreadBanner(count: count),
          _MsgItem(:final m, :final first, :final last) => m.kind == ChatKind.system
              ? _Chip(label: m.body, system: true)
              : _Bubble(
                  key: ValueKey(m.id),
                  m: m,
                  mine: m.sender == chat.me,
                  showName: isGroup && first && m.sender != chat.me,
                  tail: first,
                  lastInRun: last,
                  quoted: m.replyTo == null ? null : byId[m.replyTo],
                  maxWidth: (wide * 0.74).clamp(220.0, 560.0),
                  onReply: () => onReply(m),
                  onLongPress: () => onLongPress(m),
                  onTapFailed: () => onTapFailed(m),
                ),
        };
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.system = false});
  final String label;
  final bool system;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: system ? const Color(0xFFFFF4D6) : Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1))],
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: system ? AppColors.goldDeep : AppColors.textSecondary,
                  fontWeight: FontWeight.w600)),
        ),
      );
}

class _UnreadBanner extends StatelessWidget {
  const _UnreadBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(vertical: 6),
        color: Colors.white.withValues(alpha: 0.7),
        alignment: Alignment.center,
        child: Text('$count unread message${count == 1 ? '' : 's'}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: ChatColors.unread, fontWeight: FontWeight.w700)),
      );
}

class _Bubble extends StatefulWidget {
  const _Bubble({
    super.key,
    required this.m,
    required this.mine,
    required this.showName,
    required this.tail,
    required this.lastInRun,
    required this.quoted,
    required this.maxWidth,
    required this.onReply,
    required this.onLongPress,
    required this.onTapFailed,
  });

  final ChatMessage m;
  final bool mine;
  final bool showName;
  final bool tail;
  final bool lastInRun;
  final ChatMessage? quoted;
  final double maxWidth;
  final VoidCallback onReply;
  final VoidCallback onLongPress;
  final VoidCallback onTapFailed;

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> {
  double _drag = 0;
  bool _fired = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final chat = AppScope.of(context).chat;
    final m = widget.m;
    final mine = widget.mine;
    final r = const Radius.circular(16);
    final small = const Radius.circular(4);
    final radius = BorderRadius.only(
      topLeft: !mine && widget.tail ? small : r,
      topRight: mine && widget.tail ? small : r,
      bottomLeft: r,
      bottomRight: r,
    );

    final time = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(Formatters.time(m.createdAt),
            style: text.labelSmall?.copyWith(fontSize: 11, color: AppColors.muted)),
        if (mine && !m.deleted) ...[
          const SizedBox(width: 3),
          Ticks(state: m.state, read: m.state == SendState.sent && chat.readByAll(m), size: 15),
        ],
      ],
    );

    final children = <Widget>[];
    if (widget.showName) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
        child: Text(chatName(context, m.sender),
            style: text.labelMedium?.copyWith(
                color: ChatColors.nameColor(m.sender ?? ''), fontWeight: FontWeight.w700)),
      ));
    }
    final q = widget.quoted;
    if (q != null) {
      children.add(_Quote(m: q, mine: mine));
    }
    if (m.deleted) {
      children.add(_TextWithTime(
        text: mine ? '🚫  You deleted this message' : '🚫  This message was deleted',
        italic: true,
        time: time,
      ));
    } else {
      if (m.kind == ChatKind.photo) {
        children.add(_Photo(m: m));
      }
      if (m.body.isNotEmpty) {
        children.add(_TextWithTime(text: m.body, time: time));
      } else {
        children.add(Align(
          alignment: Alignment.centerRight,
          child: Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: time),
        ));
      }
    }

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
      decoration: BoxDecoration(
        color: mine ? ChatColors.mine : ChatColors.theirs,
        borderRadius: radius,
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 1.5, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );

    final row = Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (mine && m.state == SendState.failed)
          IconButton(
            tooltip: 'Not sent — try again',
            onPressed: widget.onTapFailed,
            icon: const Icon(Icons.error_rounded, color: AppColors.attention),
          ),
        Flexible(child: bubble),
      ],
    );

    // Swipe right to reply.
    return GestureDetector(
      onLongPress: widget.onLongPress,
      onTap: mine && m.state == SendState.failed ? widget.onTapFailed : null,
      onHorizontalDragUpdate: m.deleted
          ? null
          : (d) {
              setState(() => _drag = (_drag + d.delta.dx).clamp(0, 80));
              if (_drag > 60 && !_fired) {
                _fired = true;
                HapticFeedback.selectionClick();
              }
            },
      onHorizontalDragEnd: (_) {
        if (_fired) widget.onReply();
        setState(() {
          _drag = 0;
          _fired = false;
        });
      },
      child: Padding(
        padding: EdgeInsets.only(
          top: widget.tail ? 6 : 1.5,
          bottom: widget.lastInRun ? 1.5 : 0,
          left: mine ? 48 : 0,
          right: mine ? 0 : 48,
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Opacity(
              opacity: (_drag / 60).clamp(0, 1),
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: Colors.white70,
                  child: Icon(Icons.reply_rounded, size: 18, color: AppColors.forest),
                ),
              ),
            ),
            AnimatedContainer(
              duration: Duration(milliseconds: _drag == 0 ? 180 : 0),
              transform: Matrix4.translationValues(_drag, 0, 0),
              child: row,
            ),
          ],
        ),
      ),
    );
  }
}

/// Text with the time tucked into the last line, like WhatsApp.
class _TextWithTime extends StatelessWidget {
  const _TextWithTime({required this.text, required this.time, this.italic = false});
  final String text;
  final Widget time;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontSize: 15.5,
          height: 1.32,
          color: italic ? AppColors.muted : AppColors.charcoal,
          fontStyle: italic ? FontStyle.italic : null,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
      child: Stack(
        children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: text, style: style),
            // Room for the time on the last line.
            const WidgetSpan(child: SizedBox(width: 74, height: 14)),
          ])),
          Positioned(right: 0, bottom: 0, child: time),
        ],
      ),
    );
  }
}

/// The message being answered, inside the reply.
class _Quote extends StatelessWidget {
  const _Quote({required this.m, required this.mine});
  final ChatMessage m;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = ChatColors.nameColor(m.sender ?? '');
    final what = m.deleted
        ? 'This message was deleted'
        : m.kind == ChatKind.photo
            ? (m.body.isEmpty ? '📷 Photo' : '📷 ${m.body}')
            : m.body;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: (mine ? AppColors.forest : AppColors.charcoal).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: color),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(chatName(context, m.sender),
                        style: text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
                    Text(what,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.m});
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    final chat = AppScope.of(context).chat;
    final url = m.photoPath == null ? null : chat.photoUrls[m.photoPath];
    final ImageProvider? image = m.localPhoto != null
        ? FileImage(File(m.localPhoto!))
        : url != null
            ? ThrottledNetworkImage(url)
            : null;
    return GestureDetector(
      onTap: image == null
          ? null
          : () => Navigator.of(context).push(PageRouteBuilder<void>(
                opaque: false,
                barrierColor: Colors.black,
                pageBuilder: (_, __, ___) => _PhotoViewer(image: image, tag: m.id, m: m),
                transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
              )),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 280,
          height: 260,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(color: AppColors.cream),
              if (image != null)
                Hero(tag: m.id, child: Image(image: image, fit: BoxFit.cover, gaplessPlayback: true))
              else
                const Center(child: Icon(Icons.image_outlined, size: 40, color: AppColors.muted)),
              if (m.state == SendState.sending)
                Container(
                  color: Colors.black26,
                  alignment: Alignment.center,
                  child: const SizedBox.square(
                      dimension: 38, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.image, required this.tag, required this.m});
  final ImageProvider image;
  final String tag;
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(chatName(context, m.sender), style: text.titleMedium?.copyWith(color: Colors.white)),
            Text('${chatDayLabel(m.createdAt)}, ${Formatters.time(m.createdAt)}',
                style: text.bodySmall?.copyWith(color: Colors.white70)),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(child: Hero(tag: tag, child: Image(image: image))),
            ),
          ),
          if (m.body.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(m.body, style: text.bodyLarge?.copyWith(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Composer

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.replyTo,
    required this.onCancelReply,
    required this.onSend,
    required this.onAttach,
    required this.onTyping,
    required this.enabled,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ChatMessage? replyTo;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onTyping;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.trim().isNotEmpty;
    final r = replyTo;
    return Container(
      color: ChatColors.wall,
      padding: EdgeInsets.fromLTRB(8, 6, 8, 8 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    child: r == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                            child: Stack(
                              children: [
                                _Quote(m: r, mine: false),
                                Positioned(
                                  right: 0,
                                  top: 0,
                                  child: IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Cancel reply',
                                    onPressed: onCancelReply,
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const SizedBox(width: 14),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('chat-input'),
                          controller: controller,
                          focusNode: focus,
                          enabled: enabled,
                          minLines: 1,
                          maxLines: 6,
                          textCapitalization: TextCapitalization.sentences,
                          keyboardType: TextInputType.multiline,
                          onChanged: (_) => onTyping(),
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 16),
                          decoration: const InputDecoration(
                            hintText: 'Message',
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Send a photo',
                        onPressed: enabled ? onAttach : null,
                        icon: const Icon(Icons.photo_camera_outlined, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Pressable(
            onTap: hasText && enabled ? onSend : onAttach,
            semanticLabel: hasText ? 'Send' : 'Send a photo',
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: AppColors.greenGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: AppColors.forest.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3)),
                ],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  hasText ? Icons.send_rounded : Icons.add_a_photo_outlined,
                  key: ValueKey(hasText),
                  color: AppColors.ivory,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachChoice extends StatelessWidget {
  const _AttachChoice({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(height: 8),
            Text(label, style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
      );
}

/// See the photo before sending; add a caption.
class _PhotoPreview extends StatefulWidget {
  const _PhotoPreview({required this.file, required this.initial, required this.to});
  final XFile file;
  final String initial;
  final String to;

  @override
  State<_PhotoPreview> createState() => _PhotoPreviewState();
}

class _PhotoPreviewState extends State<_PhotoPreview> {
  late final _caption = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Send to ${widget.to}', style: const TextStyle(color: Colors.white, fontSize: 17)),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              child: Center(child: Image.file(File(widget.file.path))),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _caption,
                      autofocus: false,
                      style: const TextStyle(color: Colors.white),
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Add a caption…',
                        hintStyle: const TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.white12,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton(
                    heroTag: null,
                    onPressed: () => Navigator.pop(context, _caption.text),
                    backgroundColor: AppColors.forest,
                    foregroundColor: AppColors.ivory,
                    child: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
