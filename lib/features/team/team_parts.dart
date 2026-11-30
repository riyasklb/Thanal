import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../core/widgets/toast.dart';
import '../../data/auth/app_role.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../../state/team_store.dart';
import '../staff/staff_parts.dart' show contactStaff;
import 'request_sheets.dart';

/// Their photo, or initials on their role's colour.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar(
      {super.key, required this.member, this.size = 44, this.ring = false});
  final TeamMember member;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) => MonogramAvatar(
        name: member.name,
        size: size,
        ring: ring,
        background: member.role.tint,
        foreground: member.role.accent,
        image: member.photoUrl == null
            ? null
            : ThrottledNetworkImage(member.photoUrl!),
      );
}

/// "Nurse" with the role's icon and colours.
class RolePill extends StatelessWidget {
  const RolePill(this.role, {super.key, this.onDark = false});
  final AppRole role;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: onDark ? AppColors.ivory.withValues(alpha: 0.16) : role.tint,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(role.icon,
                size: 13, color: onDark ? AppColors.sun : role.accent),
            const SizedBox(width: 4),
            Text(role.label,
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: onDark ? AppColors.ivory : role.accent)),
          ],
        ),
      );
}

/// One colleague in the list: tap opens them, the phone button calls.
class MemberTile extends StatelessWidget {
  const MemberTile({
    super.key,
    required this.member,
    required this.onTap,
    this.isMe = false,
    this.selected = false,
    this.waiting = 0,
  });

  final TeamMember member;
  final VoidCallback onTap;
  final bool isMe;
  final bool selected;

  /// Their requests waiting for my answer.
  final int waiting;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final m = member;
    final sub = [
      if (m.preferredName != null && m.preferredName != m.firstName)
        'Goes by “${m.preferredName}”',
      if (m.hasJob) m.jobLine,
    ].join(' · ');
    return Material(
      color: selected ? AppColors.sand : AppColors.card,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        key: ValueKey('member-${m.userId}'),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
                color: selected
                    ? AppColors.gold.withValues(alpha: 0.55)
                    : AppColors.hairline),
          ),
          child: Row(
            children: [
              MemberAvatar(member: m, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 6),
                          const _SmallTag('YOU'),
                        ],
                      ],
                    ),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(fontSize: 12.5)),
                    ],
                    const SizedBox(height: 5),
                    RolePill(m.role),
                  ],
                ),
              ),
              if (waiting > 0)
                Container(
                  margin: const EdgeInsets.only(right: 2),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: AppColors.attention,
                      borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text('$waiting',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ),
              if (!isMe)
                IconButton(
                  tooltip: 'Call ${m.callName}',
                  onPressed: () => contactStaff(context, m.phone),
                  icon: const Icon(Icons.call_outlined,
                      color: AppColors.forest),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
            color: AppColors.forest, borderRadius: BorderRadius.circular(6)),
        child: Text(label,
            style: const TextStyle(
                fontSize: 9.5,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w800,
                color: AppColors.sun)),
      );
}

/// Kind icon on its tint.
class KindIcon extends StatelessWidget {
  const KindIcon(this.kind, {super.key, this.size = 42});
  final RequestKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: kind.tint,
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(kind.icon, size: size * 0.5, color: kind.accent),
      );
}

/// One request with the buttons that fit who I am to it.
class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.request, this.onOpenPerson});

  final TeamRequest request;

  /// Opens the other person (tablet: in the panel).
  final void Function(String userId)? onOpenPerson;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final team = AppScope.of(context).team;
    final r = request;
    final me = team.myId;
    final mine = r.fromUser == me;
    final other = mine ? r.toUser ?? r.takenBy : r.fromUser;
    final otherMember = team.byId(other);

    final who = mine
        ? 'To ${r.toGroup ? TeamStore.groupName(r.toRole!).toLowerCase() : team.byId(r.toUser)?.name ?? 'a colleague'}'
        : 'From ${r.fromName}${r.toGroup ? ' · to ${TeamStore.groupName(r.toRole!).toLowerCase()}' : ''}';

    final String? progress = switch (r.status) {
      RequestStatus.open when mine && r.toGroup => 'No one has taken it yet',
      RequestStatus.open when mine => 'Not answered yet',
      RequestStatus.accepted =>
        r.takenBy == me ? 'You said you’re on it' : '${r.takenName ?? 'Someone'} is on it',
      RequestStatus.declined =>
        r.takenBy == me ? 'You couldn’t do it' : '${r.takenName ?? 'They'} couldn’t do it',
      RequestStatus.done => r.takenBy == null || r.closedBy == r.fromUser
          ? 'Closed by ${mine ? 'you' : r.fromName}${r.takenName != null && r.takenBy != me ? ' · ${r.takenName} was on it' : ''}'
          : 'Done by ${r.takenBy == me ? 'you' : r.takenName ?? 'them'}',
      RequestStatus.cancelled => 'Cancelled by ${mine ? 'you' : r.fromName}',
      _ => null,
    };

    final highlight = r.isOpen && r.urgent;
    return Container(
      key: ValueKey('request-${r.id}'),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
            color: highlight
                ? AppColors.attention.withValues(alpha: 0.55)
                : AppColors.hairline,
            width: highlight ? 1.4 : 1),
      ),
      child: Opacity(
        opacity: r.isOpen ? 1 : 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KindIcon(r.kind),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(r.kind.label,
                                  style: text.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700)),
                            ),
                            if (r.urgent) ...[
                              const SizedBox(width: 6),
                              const _UrgentTag(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        InkWell(
                          onTap: other == null || onOpenPerson == null
                              ? null
                              : () => onOpenPerson!(other),
                          child: Text(
                              '$who · ${Formatters.ago(r.createdAt)}',
                              style:
                                  text.bodySmall?.copyWith(fontSize: 12.5)),
                        ),
                      ],
                    ),
                  ),
                  _StatusDot(r.status),
                ],
              ),
              if (r.message.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(r.message,
                    style: text.bodyMedium?.copyWith(
                        color: AppColors.charcoal, height: 1.35)),
              ],
              if (r.place.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.place_outlined,
                        size: 15, color: AppColors.goldDeep),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(r.place,
                          style: text.labelMedium
                              ?.copyWith(color: AppColors.charcoal)),
                    ),
                  ],
                ),
              ],
              if (progress != null || r.reply.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                      [
                        ?progress,
                        if (r.reply.isNotEmpty) '“${r.reply}”',
                      ].join(' — '),
                      style: text.bodySmall?.copyWith(
                          color: AppColors.charcoal, fontSize: 12.5)),
                ),
              ],
              _Actions(request: r, otherMember: otherMember),
            ],
          ),
        ),
      ),
    );
  }
}

class _UrgentTag extends StatelessWidget {
  const _UrgentTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
            color: AppColors.attention, borderRadius: BorderRadius.circular(6)),
        child: const Text('URGENT',
            style: TextStyle(
                fontSize: 9.5,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
      );
}

class _StatusDot extends StatelessWidget {
  const _StatusDot(this.status);
  final RequestStatus status;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: status.color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(status.label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: status.color)),
      );
}

/// The buttons under a request.
class _Actions extends StatefulWidget {
  const _Actions({required this.request, this.otherMember});
  final TeamRequest request;
  final TeamMember? otherMember;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  String? _busy;

  Future<void> _do(String action, {String reply = ''}) async {
    if (_busy != null) return;
    setState(() => _busy = action);
    final team = AppScope.read(context).team;
    try {
      await team.respond(widget.request, action, reply: reply);
      showToast(
          switch (action) {
            'accept' => '${widget.request.fromName} will see you’re on it.',
            'decline' => '${widget.request.fromName} will see you can’t right now.',
            'done' => 'Marked as done.',
            _ => 'Request cancelled.',
          },
          title: switch (action) {
            'accept' => 'On it',
            'decline' => 'Answer sent',
            'done' => 'Done',
            _ => 'Cancelled',
          },
          tone: action == 'cancel' ? ToastTone.info : ToastTone.success);
    } catch (e) {
      showToast('$e', title: 'Couldn’t save', tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _decline() async {
    final reply = await askDeclineReason(context);
    if (reply == null || !mounted) return;
    await _do('decline', reply: reply);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final me = AppScope.of(context).team.myId;
    final mine = r.fromUser == me;
    final other = widget.otherMember;

    final buttons = <Widget>[];
    if (r.isOpen) {
      if (mine) {
        buttons.add(_btn('cancel', 'Cancel', Icons.close_rounded,
            tonal: false, onTap: () => _do('cancel')));
        if (r.status == RequestStatus.accepted) {
          buttons.add(_btn('done', 'Sorted — close', Icons.check_rounded,
              onTap: () => _do('done')));
        }
      } else if (r.status == RequestStatus.open) {
        if (!r.toGroup) {
          buttons.add(_btn('decline', 'Can’t now', Icons.do_not_disturb_on_outlined,
              tonal: false, onTap: _decline));
        }
        buttons.add(_btn('accept', r.toGroup ? 'I’ll take it' : 'I’m on it',
            Icons.directions_run_rounded,
            filled: true, onTap: () => _do('accept')));
      } else if (r.takenBy == me) {
        buttons.add(_btn('done', 'Mark done', Icons.check_circle_outline_rounded,
            filled: true, onTap: () => _do('done')));
      }
    }
    final canCall = other != null && other.userId != me;
    if (buttons.isEmpty && !(canCall && r.isOpen)) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (canCall && r.isOpen)
            IconButton(
              tooltip: 'Call ${other.callName}',
              onPressed: () => contactStaff(context, other.phone),
              style: IconButton.styleFrom(backgroundColor: AppColors.cream),
              icon: const Icon(Icons.call_outlined, color: AppColors.forest),
            ),
          ...buttons,
        ],
      ),
    );
  }

  Widget _btn(String action, String label, IconData icon,
      {required VoidCallback onTap, bool filled = false, bool tonal = true}) {
    final key = ValueKey('req-$action-${widget.request.id}');
    final busy = _busy == action;
    final child = busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2))
        : Icon(icon, size: 18);
    final onPressed = _busy == null ? onTap : null;
    if (filled) {
      return FilledButton.icon(
          key: key,
          onPressed: onPressed,
          style: FilledButton.styleFrom(
              backgroundColor: AppColors.forest,
              minimumSize: const Size(0, AppSpacing.minTouch)),
          icon: child,
          label: Text(label));
    }
    if (tonal) {
      return FilledButton.tonalIcon(
          key: key,
          onPressed: onPressed,
          style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppSpacing.minTouch)),
          icon: child,
          label: Text(label));
    }
    return TextButton.icon(
        key: key,
        onPressed: onPressed,
        style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
            minimumSize: const Size(0, AppSpacing.minTouch)),
        icon: child,
        label: Text(label));
  }
}
