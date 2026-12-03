import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/pressable.dart';
import '../../data/chat/chat.dart';
import '../../state/app_scope.dart';
import 'chat_parts.dart';
import 'conversation_screen.dart';
import 'new_chat_sheet.dart';

enum _Filter { all, unread, groups }

/// Chats — every conversation, newest first, with unread counts, who is
/// typing and who is online. On a tablet the open chat sits on the right.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key, this.standalone = true, this.openThread});

  final bool standalone;

  /// Open this chat straight away (a notification, "Message" on a profile).
  final String? openThread;

  static Future<void> open(BuildContext context, {String? thread, bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ChatsScreen(standalone: !fromMenu, openThread: thread)));

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  String _query = '';
  _Filter _filter = _Filter.all;
  String? _selected;
  bool _split = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.openThread;
    final t = widget.openThread;
    if (t != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_split) ConversationScreen.open(context, t);
      });
    }
  }

  void _open(String id) {
    if (_split) {
      setState(() => _selected = id);
    } else {
      ConversationScreen.open(context, id);
    }
  }

  Future<void> _newChat() async {
    final id = await showNewChatSheet(context);
    if (id != null && mounted) _open(id);
  }

  @override
  Widget build(BuildContext context) {
    final chat = AppScope.of(context).chat;
    final width = MediaQuery.sizeOf(context).width;
    _split = Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);

    final list = _list(context);
    final Widget body;
    if (!_split) {
      body = list;
    } else {
      if (_selected != null && chat.loaded && chat.thread(_selected!) == null) _selected = null;
      body = SplitPane(
        list: list,
        detailKey: ValueKey(_selected ?? 'none'),
        detail: _selected == null
            ? const SplitPlaceholder(
                icon: Icons.forum_outlined,
                title: 'Thanal chat',
                message: 'Choose a chat on the left, or start a new one with a colleague or a group.',
              )
            : ConversationView(threadId: _selected!, embedded: true),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: body,
      floatingActionButton: _split
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('chat-new'),
              onPressed: _newChat,
              backgroundColor: AppColors.forest,
              foregroundColor: AppColors.ivory,
              icon: const Icon(Icons.add_comment_rounded),
              label: const Text('New chat'),
            ),
    );
  }

  Widget _list(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final chat = app.chat;
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final t in chat.threads)
        if ((_filter != _Filter.unread || t.unread > 0) &&
            (_filter != _Filter.groups || t.isGroup) &&
            (q.isEmpty ||
                threadTitle(context, t).toLowerCase().contains(q) ||
                (t.lastPreview ?? '').toLowerCase().contains(q)))
          t
    ];
    final unread = chat.unreadChats;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: chat.loadInbox,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 12, AppSpacing.md, 0),
                child: Row(
                  children: [
                    if (widget.standalone && (ModalRoute.of(context)?.canPop ?? false)) ...[
                      Pressable(
                        onTap: () => Navigator.of(context).maybePop(),
                        semanticLabel: 'Back',
                        child: Container(
                          width: AppSpacing.minTouch,
                          height: AppSpacing.minTouch,
                          decoration: const BoxDecoration(color: AppColors.cream, shape: BoxShape.circle),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.charcoal),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text('Chats', style: AppTypography.serif(30, height: 1.1)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            !chat.loaded
                                ? (chat.error != null ? 'Couldn’t load your chats' : 'Loading…')
                                : unread > 0
                                    ? '$unread unread ${unread == 1 ? 'chat' : 'chats'}'
                                    : '${chat.online.where((u) => u != chat.me).length} colleagues online',
                            style: text.bodySmall?.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    if (_split)
                      FilledButton.icon(
                        key: const ValueKey('chat-new'),
                        onPressed: _newChat,
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.forest,
                            minimumSize: const Size(0, AppSpacing.minTouch)),
                        icon: const Icon(Icons.add_comment_rounded, size: 18),
                        label: const Text('New chat'),
                      ),
                  ],
                ),
              ),
            ),
            // Search
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 14, AppSpacing.md, 0),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search chats',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppColors.cream,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            // Online now
            SliverToBoxAdapter(child: _OnlineStrip(onOpen: (id) async {
              final t = await AppScope.read(context).chat.openDirect(id);
              if (mounted) _open(t);
            })),
            // Filters
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 10, AppSpacing.md, 6),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final f in _Filter.values)
                      ChoiceChip(
                        label: Text(switch (f) {
                          _Filter.all => 'All',
                          _Filter.unread => unread > 0 ? 'Unread · $unread' : 'Unread',
                          _Filter.groups => 'Groups',
                        }),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                        showCheckmark: false,
                        selectedColor: AppColors.sage,
                        backgroundColor: AppColors.cream,
                        side: BorderSide.none,
                        labelStyle: text.labelLarge?.copyWith(
                            color: _filter == f ? AppColors.forest : AppColors.textSecondary,
                            fontWeight: FontWeight.w600),
                        shape: const StadiumBorder(),
                      ),
                  ],
                ),
              ),
            ),
            if (!chat.loaded && chat.error == null)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(color: AppColors.forest)),
              )
            else if (!chat.loaded)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Couldn’t load your chats',
                  message: chat.error!,
                  actionLabel: 'Try again',
                  onAction: chat.loadInbox,
                ),
              )
            else if (shown.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.forum_outlined,
                  title: chat.threads.isEmpty ? 'No chats yet' : 'Nothing here',
                  message: chat.threads.isEmpty
                      ? 'Message a colleague or start a group for your shift or department.'
                      : 'No chats match. Try another search or filter.',
                  actionLabel: chat.threads.isEmpty ? 'Start a chat' : null,
                  onAction: chat.threads.isEmpty ? _newChat : null,
                ),
              )
            else
              SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (context, i) => ChatRow(
                  thread: shown[i],
                  selected: _split && _selected == shown[i].id,
                  onTap: () => _open(shown[i].id),
                ),
              ),
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 110)),
          ],
        ),
      ),
    );
  }
}

/// Colleagues online right now — one tap to message them.
class _OnlineStrip extends StatelessWidget {
  const _OnlineStrip({required this.onOpen});
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ids = [
      for (final m in app.team.colleagues)
        if (app.chat.online.contains(m.userId)) m.userId
    ];
    if (ids.isEmpty) return const SizedBox(height: 4);
    final text = Theme.of(context).textTheme;
    return SizedBox(
      height: 100,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 14, AppSpacing.md, 0),
        itemCount: ids.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) => Pressable(
          onTap: () => onOpen(ids[i]),
          semanticLabel: 'Message ${chatName(context, ids[i])}, online',
          child: SizedBox(
            width: 60,
            child: Column(
              children: [
                PersonAvatar(userId: ids[i], size: 54),
                const SizedBox(height: 5),
                Text(chatName(context, ids[i]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One chat in the list.
class ChatRow extends StatelessWidget {
  const ChatRow({super.key, required this.thread, required this.onTap, this.selected = false});
  final ChatThread thread;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final chat = app.chat;
    final t = thread;
    final typing = chat.typingIn(t.id);
    final mineLast = t.lastSender != null && t.lastSender == chat.me && t.lastKind != 'system';
    final read = mineLast && t.othersReadAt != null && t.lastAt != null && !t.othersReadAt!.isBefore(t.lastAt!);
    final hasUnread = t.unread > 0;

    Widget preview;
    if (typing.isNotEmpty) {
      preview = Row(children: [
        Text(t.isGroup ? '${chatName(context, typing.first)} is typing' : 'typing',
            style: text.bodyMedium?.copyWith(color: ChatColors.unread, fontWeight: FontWeight.w600)),
        const SizedBox(width: 6),
        const TypingDots(size: 5),
      ]);
    } else {
      final who = t.isGroup && t.lastSender != null && t.lastKind != 'system' && !mineLast
          ? '${chatName(context, t.lastSender)}: '
          : '';
      preview = Row(
        children: [
          if (mineLast) ...[
            Ticks(state: SendState.sent, read: read, size: 17),
            const SizedBox(width: 3),
          ],
          Expanded(
            child: Text(
              '$who${t.lastPreview ?? (t.isGroup ? 'Group created' : 'Say hello 👋')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(
                color: hasUnread ? AppColors.charcoal : AppColors.textSecondary,
                fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400,
                fontStyle: t.lastPreview == 'This message was deleted' ? FontStyle.italic : null,
              ),
            ),
          ),
        ],
      );
    }

    return Material(
      color: selected ? AppColors.sage.withValues(alpha: 0.6) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 10, AppSpacing.md, 10),
          child: Row(
            children: [
              ThreadAvatar(thread: t, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(threadTitle(context, t),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        Text(chatListTime(t.sortAt),
                            style: text.bodySmall?.copyWith(
                                fontSize: 12,
                                color: hasUnread && !t.muted ? ChatColors.unread : AppColors.muted,
                                fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w400)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(child: preview),
                        if (t.muted)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.volume_off_rounded, size: 17, color: AppColors.muted),
                          ),
                        if (hasUnread) ...[
                          const SizedBox(width: 8),
                          CountBadge(t.unread, muted: t.muted),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
