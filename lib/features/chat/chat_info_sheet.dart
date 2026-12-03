import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/toast.dart';
import '../../data/chat/chat.dart';
import '../../state/app_scope.dart';
import '../staff/staff_parts.dart' show contactStaff;
import '../team/member_screen.dart';
import 'chat_parts.dart';
import 'conversation_screen.dart';
import 'new_chat_sheet.dart';

/// About a chat: the person (call, profile) or the group (members, add,
/// rename, leave) — and mute for either.
Future<void> showChatInfo(BuildContext context, ChatThread thread) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ivory,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl))),
      builder: (_) => _ChatInfo(threadId: thread.id),
    );

class _ChatInfo extends StatelessWidget {
  const _ChatInfo({required this.threadId});
  final String threadId;

  Future<void> _run(BuildContext context, Future<void> Function() f, [String? done]) async {
    try {
      await f();
      if (done != null) showToast(done);
    } catch (e) {
      showToast('$e', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final chat = app.chat;
    final t = chat.thread(threadId);
    if (t == null) return const SizedBox(height: 120);
    final member = t.isGroup ? null : app.team.byId(t.otherUser);
    final members = chat.membersOf(t.id);
    final ids = members.isNotEmpty ? [for (final m in members) m.userId] : t.members;
    final admins = {for (final m in members) if (m.isAdmin) m.userId};

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: t.isGroup ? 0.82 : 0.6,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(0, 12, 0, MediaQuery.paddingOf(context).bottom + 20),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.hairline, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 18),
          Center(child: ThreadAvatar(thread: t, size: 96)),
          const SizedBox(height: 12),
          Text(threadTitle(context, t), textAlign: TextAlign.center, style: AppTypography.serif(26)),
          const SizedBox(height: 4),
          Text(
            t.isGroup
                ? 'Group · ${ids.length} people'
                : [
                    if (member != null) member.role.label,
                    if (member?.job != null) member!.job!,
                    if (chat.online.contains(t.otherUser)) 'online now',
                  ].join(' · '),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 18),
          // Quick actions
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (member != null && member.phone.isNotEmpty)
                _Action(icon: Icons.call_rounded, label: 'Call', onTap: () => contactStaff(context, member.phone)),
              if (member != null)
                _Action(
                  icon: Icons.person_rounded,
                  label: 'Profile',
                  onTap: () {
                    Navigator.pop(context);
                    MemberScreen.open(context, member.userId);
                  },
                ),
              if (t.isGroup && t.isAdmin)
                _Action(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Add',
                  onTap: () async {
                    final add = await pickPeople(context, title: 'Add to ${t.title}', exclude: ids.toSet());
                    if (add != null && add.isNotEmpty && context.mounted) {
                      await _run(context, () => chat.addMembers(t.id, add), 'Added to the group');
                    }
                  },
                ),
              _Action(
                icon: t.muted ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                label: t.muted ? 'Unmute' : 'Mute',
                onTap: () => _run(context, () => chat.setMuted(t.id, !t.muted),
                    t.muted ? 'Notifications on for this chat' : 'Muted — no notifications from this chat'),
              ),
            ],
          ),
          if (t.isGroup) ...[
            const SizedBox(height: 18),
            if (t.isAdmin)
              ListTile(
                leading: const Icon(Icons.edit_outlined, color: AppColors.forest),
                title: const Text('Rename group'),
                onTap: () async {
                  final name = await _ask(context, t.title ?? '');
                  if (name != null && context.mounted) {
                    await _run(context, () => chat.rename(t.id, name), 'Group renamed');
                  }
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 10, AppSpacing.md, 4),
              child: Text('${ids.length} MEMBERS',
                  style: text.labelSmall?.copyWith(letterSpacing: 1.2, color: AppColors.muted, fontWeight: FontWeight.w700)),
            ),
            for (final id in ids)
              ListTile(
                leading: PersonAvatar(userId: id, size: 44),
                title: Text(id == chat.me ? 'You' : (app.team.who(id)?.fullName ?? chatName(context, id))),
                subtitle: Text(app.team.who(id)?.role.label ?? ''),
                trailing: admins.contains(id)
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.sage, borderRadius: BorderRadius.circular(8)),
                        child: Text('Admin', style: text.labelSmall?.copyWith(color: AppColors.forest, fontWeight: FontWeight.w700)),
                      )
                    : null,
                onTap: id == chat.me
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        try {
                          final th = await chat.openDirect(id);
                          nav.pop();
                          // Their one-to-one chat.
                          nav.push(MaterialPageRoute<void>(
                              builder: (_) => ConversationScreen(threadId: th)));
                        } catch (e) {
                          showToast('$e', tone: ToastTone.error);
                        }
                      },
              ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppColors.attention),
              title: const Text('Leave group', style: TextStyle(color: AppColors.attention)),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text('Leave “${t.title}”?'),
                    content: const Text('You won’t get its messages any more. Someone can add you back.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Stay')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.attention),
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Leave'),
                      ),
                    ],
                  ),
                );
                if (ok != true || !context.mounted) return;
                final nav = Navigator.of(context);
                await _run(context, () => chat.leave(t.id), 'You left the group');
                nav.pop();
                if (nav.canPop()) nav.pop();
              },
            ),
          ],
        ],
      ),
    );
  }

  static Future<String?> _ask(BuildContext context, String current) {
    final c = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Group name'),
        content: TextField(controller: c, autofocus: true, maxLength: 60, textCapitalization: TextCapitalization.sentences),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 84,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              children: [
                Icon(icon, color: AppColors.forest),
                const SizedBox(height: 6),
                Text(label, style: Theme.of(context).textTheme.labelMedium),
              ],
            ),
          ),
        ),
      );
}
