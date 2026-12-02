import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/toast.dart';
import '../../data/events/house_event.dart';
import '../../state/app_scope.dart';
import '../shared/by_line.dart';
import '../team/member_screen.dart';
import 'event_form.dart';
import 'event_parts.dart';

/// One event: when and where, who's coming, and the "get ready" checklist
/// everyone can follow live.
class EventDetail extends StatelessWidget {
  const EventDetail({super.key, required this.eventId, this.inPanel = false});

  final String eventId;

  /// Shown beside the list on a tablet (no back button).
  final bool inPanel;

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory, body: EventDetail(eventId: id))));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final e = app.events.byId(eventId);
    if (e == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('This event was removed.'),
        ),
      );
    }
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final edit = canEditEvent(context, e);
    final cancelled = e.status == EventStatus.cancelled;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = !inPanel && (ModalRoute.of(context)?.canPop ?? false);
    final residents = app.auth.role.seesResidents
        ? app.store.items
            .where((r) =>
                !r.hasLeft &&
                (e.forCareTypes.isEmpty || e.forCareTypes.contains(r.careType)))
            .length
        : null;

    return Material(
      color: AppColors.ivory,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ---------------------------------------------------- Header
          SliverToBoxAdapter(
            child: SizedBox(
              height: 260 + (inPanel ? 0 : top),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColorFiltered(
                    colorFilter: ColorFilter.mode(
                        cancelled ? Colors.grey : Colors.transparent,
                        BlendMode.saturation),
                    child: NetImage(e.kind.image),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x66000000), Color(0x11000000), Color(0xDD0F2A22)],
                        stops: [0, 0.4, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 12,
                    top: (inPanel ? 0 : top) + 6,
                    child: Row(
                      children: [
                        if (canPop)
                          IconButton(
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                                color: Colors.white, size: 20),
                          ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Copy for WhatsApp',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: eventInvite(e)));
                            showToast('Paste it in a WhatsApp group or message.',
                                title: 'Invite copied');
                          },
                          style: IconButton.styleFrom(backgroundColor: Colors.white24),
                          icon: const Icon(Icons.ios_share_rounded, color: Colors.white),
                        ),
                        if (edit) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            key: const ValueKey('edit-event'),
                            tooltip: 'Change event',
                            onPressed: () => openEventForm(context, event: e),
                            style: IconButton.styleFrom(backgroundColor: Colors.white24),
                            icon: const Icon(Icons.edit_outlined, color: Colors.white),
                          ),
                          const SizedBox(width: 6),
                          _MoreMenu(event: e),
                        ],
                      ],
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        EventDateTile(date: e.startsAt, kind: e.kind, size: 66, faded: cancelled),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(spacing: 6, children: [
                                WhenPill(event: e, now: now),
                                _Chip(e.kind.label, e.kind.icon),
                              ]),
                              const SizedBox(height: 6),
                              Text(e.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.serif(26,
                                      color: Colors.white, height: 1.15).copyWith(
                                      decoration: cancelled ? TextDecoration.lineThrough : null,
                                      decorationColor: Colors.white70)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 48),
            sliver: SliverList.list(children: [
              if (cancelled || e.status == EventStatus.done)
                _StatusNote(event: e),
              // ------------------------------------------------ Facts
              _Box(children: [
                _Fact(Icons.schedule_rounded, eventDateLine(e)),
                if (e.place.isNotEmpty) _Fact(Icons.location_on_outlined, e.place),
                _Fact(Icons.groups_outlined,
                    '${e.forLabel}${residents == null ? '' : ' · about $residents residents'}'),
                if (e.guests.isNotEmpty || e.expectedGuests > 0)
                  _Fact(Icons.emoji_people_outlined, [
                    if (e.guests.isNotEmpty) e.guests,
                    if (e.expectedGuests > 0) '${e.expectedGuests} guests expected',
                  ].join(' · ')),
                if (e.sponsor.isNotEmpty)
                  _Fact(Icons.volunteer_activism_outlined, 'Sponsored by ${e.sponsor}'),
                if (e.inCharge != null) _InCharge(userId: e.inCharge!),
              ]),
              if (e.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Box(children: [
                  Row(children: [
                    const Icon(Icons.sticky_note_2_outlined, size: 18, color: AppColors.goldDeep),
                    const SizedBox(width: 8),
                    Text('Notes', style: text.labelLarge?.copyWith(color: AppColors.goldDeep)),
                  ]),
                  const SizedBox(height: 8),
                  Text(e.notes.trim(), style: text.bodyMedium?.copyWith(color: AppColors.charcoal, height: 1.5)),
                ]),
              ],
              const SizedBox(height: 22),
              // ------------------------------------------- Checklist
              Row(
                children: [
                  Expanded(child: Text('Get ready', style: AppTypography.serif(22))),
                  if (edit && !cancelled)
                    TextButton.icon(
                      key: const ValueKey('add-event-task'),
                      onPressed: () => _taskSheet(context, e),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (e.tasks.isEmpty)
                Text(
                    edit
                        ? 'Nothing on the checklist yet. Add what needs doing — cake, chairs, sound system — and give each to someone.'
                        : 'No checklist for this event.',
                    style: text.bodySmall?.copyWith(fontSize: 13))
              else ...[
                ReadinessBar(event: e),
                const SizedBox(height: 10),
                _Box(padding: EdgeInsets.zero, children: [
                  for (final (i, t) in e.tasks.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.hairline),
                    _TaskRow(event: e, task: t),
                  ],
                ]),
              ],
              const SizedBox(height: 22),
              ByLine(e.createdBy, verb: 'Planned by', at: e.createdAt),
              if (e.updatedBy != null) ...[
                const SizedBox(height: 4),
                ByLine(e.updatedBy, verb: 'Last changed by', at: e.updatedAt),
              ],
              if (!edit)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                      'Only the person in charge, whoever planned it, or a manager can change this event.',
                      style: text.bodySmall?.copyWith(fontSize: 12)),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Tasks

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.event, required this.task});
  final HouseEvent event;
  final EventTask task;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final t = task;
    final tick = canTickTask(context, event, t);
    final edit = canEditEvent(context, event);
    final who = app.team.who(t.assignee);
    final mine = app.team.isMe(t.assignee);

    return InkWell(
      onTap: tick ? () => _toggle(context) : null,
      onLongPress: edit ? () => _taskSheet(context, event, task: t) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        child: Row(
          children: [
            Checkbox(
              value: t.done,
              onChanged: tick ? (_) => _toggle(context) : null,
              activeColor: AppColors.success,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title,
                      style: text.bodyLarge?.copyWith(
                          color: t.done ? AppColors.textSecondary : AppColors.charcoal,
                          decoration: t.done ? TextDecoration.lineThrough : null,
                          decorationColor: AppColors.textSecondary)),
                  if (t.done)
                    ByLine(t.doneBy, verb: 'Done by', at: t.doneAt)
                  else if (who != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(children: [
                        WhoAvatar(who: who, size: 16),
                        const SizedBox(width: 5),
                        Text(mine ? 'Yours' : who.name,
                            style: text.bodySmall?.copyWith(
                                fontSize: 12,
                                fontWeight: mine ? FontWeight.w700 : null,
                                color: mine ? AppColors.goldDeep : AppColors.textSecondary)),
                      ]),
                    ),
                ],
              ),
            ),
            if (edit)
              IconButton(
                tooltip: who == null ? 'Give to someone' : 'Change',
                onPressed: () => _taskSheet(context, event, task: t),
                icon: Icon(
                    who == null ? Icons.person_add_alt_outlined : Icons.more_horiz_rounded,
                    color: AppColors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(BuildContext context) async {
    final app = AppScope.read(context);
    HapticFeedback.selectionClick();
    try {
      await app.events.setDone(task, !task.done, me: app.team.myId);
    } catch (e) {
      showToast('$e', title: 'Couldn’t tick that off', tone: ToastTone.error);
    }
  }
}

/// Add a checklist item, or change / give / remove one.
Future<void> _taskSheet(BuildContext context, HouseEvent e, {EventTask? task}) =>
    showAppSheet<void>(
      context,
      title: task == null ? 'Add to the checklist' : 'Checklist item',
      builder: (_) => _TaskSheet(event: e, task: task),
    );

/// Owns its text box, so it lives exactly as long as the sheet — closing the
/// sheet no longer uses a text box that was already thrown away (that was
/// the error that showed up "sometimes").
class _TaskSheet extends StatefulWidget {
  const _TaskSheet({required this.event, this.task});
  final HouseEvent event;
  final EventTask? task;

  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  late final _title = TextEditingController(text: widget.task?.title ?? '');
  late String? _assignee = widget.task?.assignee;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = AppScope.read(context);
    final title = _title.text.trim();
    if (title.isEmpty) throw 'Write what needs doing.';
    final task = widget.task;
    final changedPerson = task?.assignee != _assignee;
    if (task == null) {
      await app.events.addTask(widget.event, title, assignee: _assignee);
    } else {
      await app.events.updateTask(task, title: title, assignee: _assignee);
    }
    if (!mounted) return;
    Navigator.pop(context);
    final who = app.team.who(_assignee);
    if (who != null && changedPerson && !app.team.isMe(who.userId)) {
      showToast('${who.name} will get a notification.',
          title: task == null ? 'Added to the checklist' : 'Saved');
    } else {
      showToast(task == null ? 'Added to the checklist' : 'Saved');
    }
  }

  Future<void> _remove() async {
    final app = AppScope.read(context);
    final task = widget.task!;
    Navigator.pop(context);
    try {
      await app.events.removeTask(task);
      showToast('“${task.title}” removed', tone: ToastTone.info);
    } catch (err) {
      showToast('$err', title: 'Couldn’t remove it', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final people =
        PersonPickList.sorted(app.team.people.values, app.team.isMe);
    final who = app.team.who(_assignee);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          autofocus: widget.task == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
              labelText: 'What needs doing', hintText: 'e.g. Order the cake'),
        ),
        const SizedBox(height: 18),
        Text('WHO WILL DO IT', style: text.labelSmall),
        const SizedBox(height: 8),
        PersonPickList(
          people: people,
          selected: _assignee,
          isMe: app.team.isMe,
          noneLabel: 'No one yet',
          onPick: (id) => setState(() => _assignee = id),
        ),
        if (who != null && !app.team.isMe(who.userId)) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.notifications_active_outlined,
                  size: 16, color: AppColors.goldDeep),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                    '${who.name} will get a notification on their phone or tablet.',
                    style: text.bodySmall),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        AsyncButton(
          label: widget.task == null ? 'Add' : 'Save',
          icon: Icons.check_rounded,
          onPressed: _save,
        ),
        if (widget.task != null) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _remove,
            style: TextButton.styleFrom(foregroundColor: AppColors.attention),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Remove from the checklist'),
          ),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------- Status

enum _Act { done, cancel, restore, remove }

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.event});
  final HouseEvent event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final now = DateTime.now();
    final started = !e.startsAt.isAfter(now);
    return PopupMenuButton<_Act>(
      tooltip: 'More',
      style: IconButton.styleFrom(backgroundColor: Colors.white24),
      icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
      itemBuilder: (_) => [
        if (e.status == EventStatus.planned && started)
          const PopupMenuItem(
              value: _Act.done,
              child: ListTile(
                  leading: Icon(Icons.task_alt_rounded),
                  title: Text('Mark as held'),
                  contentPadding: EdgeInsets.zero)),
        if (e.status == EventStatus.planned)
          const PopupMenuItem(
              value: _Act.cancel,
              child: ListTile(
                  leading: Icon(Icons.event_busy_outlined),
                  title: Text('Cancel the event'),
                  contentPadding: EdgeInsets.zero)),
        if (e.status != EventStatus.planned)
          const PopupMenuItem(
              value: _Act.restore,
              child: ListTile(
                  leading: Icon(Icons.undo_rounded),
                  title: Text('Put it back on'),
                  contentPadding: EdgeInsets.zero)),
        if (canRemoveEvent(context, e))
          const PopupMenuItem(
              value: _Act.remove,
              child: ListTile(
                  leading: Icon(Icons.delete_outline_rounded, color: AppColors.attention),
                  title: Text('Remove', style: TextStyle(color: AppColors.attention)),
                  contentPadding: EdgeInsets.zero)),
      ],
      onSelected: (a) => _act(context, a),
    );
  }

  Future<void> _act(BuildContext context, _Act a) async {
    final store = AppScope.read(context).events;
    final e = event;
    try {
      switch (a) {
        case _Act.done:
          final note = await _ask(context, 'How did it go?',
              'A line for the record — who came, what worked.', 'e.g. 120 residents, school choir sang');
          if (note == null) return;
          await store.setStatus(e, EventStatus.done, note);
          showToast(e.title, title: 'Marked as held');
        case _Act.cancel:
          final note = await _ask(context, 'Cancel “${e.title}”?',
              'Everyone will see it as cancelled, with your reason.', 'e.g. Heavy rain — moved to next week');
          if (note == null) return;
          await store.setStatus(e, EventStatus.cancelled, note);
          showToast(e.title, title: 'Event cancelled', tone: ToastTone.info);
        case _Act.restore:
          await store.setStatus(e, EventStatus.planned, '');
          showToast(e.title, title: 'Back on the calendar');
        case _Act.remove:
          if (!context.mounted) return;
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text('Remove “${e.title}”?'),
              content: const Text(
                  'It and its checklist are deleted for everyone. To keep a record, cancel it instead.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
                TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    style: TextButton.styleFrom(foregroundColor: AppColors.attention),
                    child: const Text('Remove')),
              ],
            ),
          );
          if (ok != true) return;
          await store.remove(e);
          if (context.mounted && (ModalRoute.of(context)?.canPop ?? false)) {
            Navigator.of(context).maybePop();
          }
          showToast(e.title, title: 'Event removed');
      }
    } catch (err) {
      showToast('$err', title: 'Couldn’t update the event', tone: ToastTone.error);
    }
  }

  static Future<String?> _ask(
      BuildContext context, String title, String subtitle, String hint) async {
    final c = TextEditingController();
    final r = await showAppSheet<String>(
      context,
      title: title,
      subtitle: subtitle,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: c,
            autofocus: true,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: hint),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(sheet, c.text),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: AppColors.forest,
              shape: const StadiumBorder(),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    c.dispose();
    return r;
  }
}

class _StatusNote extends StatelessWidget {
  const _StatusNote({required this.event});
  final HouseEvent event;

  @override
  Widget build(BuildContext context) {
    final cancelled = event.status == EventStatus.cancelled;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cancelled ? AppColors.attentionSoft : AppColors.successSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(cancelled ? Icons.event_busy_outlined : Icons.task_alt_rounded,
              color: cancelled ? AppColors.attention : AppColors.success),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cancelled ? 'Cancelled' : 'Held',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: cancelled ? AppColors.attention : AppColors.success)),
                if (event.statusNote.isNotEmpty)
                  Text(event.statusNote,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.charcoal)),
                ByLine(event.updatedBy, verb: cancelled ? 'Cancelled by' : 'Recorded by', at: event.updatedAt),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Parts

class _InCharge extends StatelessWidget {
  const _InCharge({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context) {
    final team = AppScope.of(context).team;
    final who = team.who(userId);
    if (who == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: team.isMe(userId) ? null : () => MemberScreen.open(context, userId),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            WhoAvatar(who: who, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(TextSpan(children: [
                const TextSpan(text: 'In charge: '),
                TextSpan(
                    text: team.isMe(userId) ? 'you' : who.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.charcoal)),
                TextSpan(text: ' · ${who.role.label}'),
              ]), style: text.bodyMedium),
            ),
            if (!team.isMe(userId))
              const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.children, this.padding = const EdgeInsets.all(14)});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.forest),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(color: AppColors.charcoal)),
            ),
          ],
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.icon);
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
        decoration: BoxDecoration(
            color: Colors.white24, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
        ]),
      );
}
