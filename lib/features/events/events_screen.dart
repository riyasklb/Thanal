import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';
import '../../data/events/house_event.dart';
import '../../state/app_scope.dart';
import '../shared/by_line.dart' show WhoAvatar;
import '../shared/page_header.dart';
import 'event_calendar.dart';
import 'event_detail.dart';
import 'event_form.dart';
import 'event_parts.dart';

/// Events — what's coming up, what's been, and
/// each event's checklist. On a tablet the event opens beside the list.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key, this.initial});

  /// Open with this event selected (from Home).
  final String? initial;

  static Future<void> open(BuildContext context, {String? eventId}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory,
              body: EventsScreen(initial: eventId))));

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  bool _past = false;
  late String? _selected = widget.initial;
  bool _split = false;

  /// The month shown in the calendar.
  DateTime _month = DateTime.now();

  /// Calendar tap: open that day's event (the first, if there are more).
  void _openDay(DateTime day) {
    final list = AppScope.read(context).events.on(day);
    if (list.isEmpty) return;
    final e = list.first;
    setState(() => _past = e.isPast(DateTime.now()) || e.status == EventStatus.cancelled);
    _open(e.id);
  }

  void _open(String id) {
    if (_split) {
      setState(() => _selected = id);
    } else {
      EventDetail.open(context, id);
    }
  }

  Future<void> _plan({EventTemplate? template, DateTime? on, String? title}) async {
    final id = await openEventForm(context, template: template, on: on, title: title);
    if (id != null && mounted) {
      setState(() {
        _past = false;
        _selected = id;
      });
      if (!_split) EventDetail.open(context, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    _split = Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (!_split) return _list(context);

    final now = DateTime.now();
    final shown = _past ? app.events.past(now) : app.events.upcoming(now);
    if (_selected != null && app.events.byId(_selected) == null) _selected = null;
    _selected ??= shown.firstOrNull?.id;
    return SplitPane(
      nested: true,
      list: _list(context),
      detailKey: ValueKey(_selected ?? 'none'),
      detail: _selected == null
          ? const SplitPlaceholder(
              icon: Icons.celebration_outlined,
              title: 'Events',
              message:
                  'Plan celebrations, festivals, medical camps and visits. Each one gets a checklist the whole team can follow.',
            )
          : EventDetail(eventId: _selected!, inPanel: true),
    );
  }

  Widget _list(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final store = app.events;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final plan = canPlanEvents(context);
    final mine = store.myTasks(app.team.myId, now);

    // Everything on the calendar, by day.
    final rows = <(DateTime, Widget)>[];
    if (_past) {
      for (final e in store.past(now)) {
        rows.add((e.day, _EventRow(event: e, now: now, selected: _split && e.id == _selected, onTap: () => _open(e.id))));
      }
    } else {
      final events = store.upcoming(now);
      for (final e in events) {
        rows.add((e.day, _EventRow(event: e, now: now, selected: _split && e.id == _selected, onTap: () => _open(e.id))));
      }
    }

    // Calendar weeks run Monday to Sunday.
    final sunday = today.add(Duration(days: 7 - today.weekday));
    final nextSunday = sunday.add(const Duration(days: 7));
    String group(DateTime d) {
      final diff = d.difference(today).inDays;
      final sameMonth = d.year == now.year && d.month == now.month;
      if (!_past) {
        if (diff <= 0) return 'Today';
        if (diff == 1) return 'Tomorrow';
        if (!d.isAfter(sunday)) return 'This week';
        if (!d.isAfter(nextSunday)) return 'Next week';
        if (sameMonth) return 'Later in ${_monthName(d)}';
      } else {
        if (diff == 0) return 'Earlier today';
        if (diff == -1) return 'Yesterday';
        if (sameMonth) return 'Earlier this month';
      }
      return _monthName(d);
    }

    final grouped = <String, List<Widget>>{};
    for (final (d, w) in rows) {
      (grouped[group(d)] ??= []).add(w);
    }

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: store.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 40),
          children: [
            PageHeader(
              title: 'Events',
              subtitle: !store.loaded
                  ? (store.error != null ? 'Couldn’t load events' : 'Loading…')
                  : _subtitle(store.upcoming(now).length),
              trailing: plan
                  ? FilledButton.icon(
                      key: const ValueKey('plan-event'),
                      onPressed: () => _plan(),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.forest,
                        minimumSize: const Size(0, 46),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Plan'),
                    )
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 4, AppSpacing.gutter, 8),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Coming up'), icon: Icon(Icons.upcoming_outlined)),
                  ButtonSegment(value: true, label: Text('Past'), icon: Icon(Icons.history_rounded)),
                ],
                selected: {_past},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _past = s.first;
                  _selected = null;
                }),
              ),
            ),
            if (!_past && store.loaded)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 8, AppSpacing.gutter, 0),
                child: EventCalendar(
                  month: _month,
                  events: store.events,
                  selectedDay: _split ? store.byId(_selected)?.day : null,
                  onMonth: (m) => setState(() => _month = m),
                  onDay: _openDay,
                ),
              ),
            if (!_past && mine.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 8, AppSpacing.gutter, 0),
                child: _MyTasks(items: mine, onOpen: _open),
              ),
            if (store.loaded && rows.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 24, AppSpacing.gutter, 0),
                child: _Empty(past: _past, canPlan: plan, onPlan: (t) => _plan(template: t)),
              ),
            for (final g in grouped.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 22, AppSpacing.gutter, 10),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                          color: AppColors.gold, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(g.key.toUpperCase(), style: text.labelSmall),
                    const SizedBox(width: 8),
                    Expanded(child: Container(height: 1, color: AppColors.hairline)),
                    const SizedBox(width: 8),
                    Text('${g.value.length}', style: text.labelSmall),
                  ],
                ),
              ),
              for (final w in g.value)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: w,
                ),
            ],
          ],
        ),
      ),
    );
  }

  static String _subtitle(int n) => n == 0
      ? 'Nothing planned yet'
      : '$n coming up';

  static String _monthName(DateTime d) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return d.year == DateTime.now().year
        ? months[d.month - 1]
        : '${months[d.month - 1]} ${d.year}';
  }
}

// ----------------------------------------------------------------- Rows

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.now,
    required this.selected,
    required this.onTap,
  });

  final HouseEvent event;
  final DateTime now;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = event;
    final team = AppScope.of(context).team;
    final who = team.who(e.inCharge);
    final cancelled = e.status == EventStatus.cancelled;
    final past = e.isPast(now);

    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel: '${e.title}, ${eventDateLine(e)}, ${eventWhen(e, now)}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.sand.withValues(alpha: 0.75) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: selected ? AppColors.gold : AppColors.hairline,
              width: selected ? 1.5 : 1),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EventDateTile(date: e.startsAt, kind: e.kind, faded: cancelled || past),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(e.kind.icon, size: 15, color: e.kind.accent),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(e.kind.label,
                            style: text.labelSmall?.copyWith(
                                letterSpacing: 0.4, color: e.kind.accent)),
                      ),
                      WhenPill(event: e, now: now),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(e.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                          fontSize: 16,
                          decoration: cancelled ? TextDecoration.lineThrough : null)),
                  const SizedBox(height: 3),
                  Text(
                      [e.timeLabel, if (e.place.isNotEmpty) e.place].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 13)),
                  if (!past && !cancelled && e.tasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ReadinessBar(event: e, compact: true),
                  ],
                  if (who != null) ...[
                    const SizedBox(height: 7),
                    Row(children: [
                      WhoAvatar(who: who, size: 18),
                      const SizedBox(width: 6),
                      Text(team.isMe(who.userId) ? 'You’re in charge' : '${who.name} in charge',
                          style: text.bodySmall?.copyWith(fontSize: 12)),
                    ]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Your checklist": tasks given to the signed-in person.
class _MyTasks extends StatelessWidget {
  const _MyTasks({required this.items, required this.onOpen});
  final List<(HouseEvent, EventTask)> items;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: AppColors.sand,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.assignment_ind_outlined, size: 18, color: AppColors.goldDeep),
            const SizedBox(width: 8),
            Text('${items.length} ${items.length == 1 ? 'thing' : 'things'} for you to do',
                style: text.titleSmall?.copyWith(color: AppColors.goldDeep)),
          ]),
          const SizedBox(height: 4),
          for (final (e, t) in items.take(4))
            InkWell(
              onTap: () => onOpen(e.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  const Icon(Icons.radio_button_unchecked_rounded, size: 16, color: AppColors.goldDeep),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: t.title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.charcoal)),
                        TextSpan(text: ' · ${e.title}, ${eventWhen(e, DateTime.now()).toLowerCase()}'),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 13),
                    ),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.past, required this.canPlan, required this.onPlan});
  final bool past;
  final bool canPlan;
  final ValueChanged<EventTemplate> onPlan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: [
          const Icon(Icons.celebration_outlined, size: 40, color: AppColors.gold),
          const SizedBox(height: 10),
          Text(past ? 'No past events yet' : 'Nothing planned yet',
              style: text.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(
              past
                  ? 'Events that have happened show here, with how they went.'
                  : 'Put the next celebration, medical camp or visit on the calendar — everyone will see it on Home.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(fontSize: 13)),
          if (!past && canPlan) ...[
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in eventTemplates.take(5))
                  ActionChip(
                    avatar: Icon(t.icon, size: 18, color: t.kind.accent),
                    label: Text(t.name),
                    backgroundColor: AppColors.ivory,
                    side: const BorderSide(color: AppColors.hairline),
                    shape: const StadiumBorder(),
                    onPressed: () => onPlan(t),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
