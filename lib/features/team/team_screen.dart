import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pressable.dart';
import '../../data/auth/app_role.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../../state/team_store.dart';
import '../staff/staff_parts.dart' show RoleCountChip;
import '../staff/staff_screen.dart';
import 'member_screen.dart';
import 'request_sheets.dart';
import 'team_parts.dart';
import '../chat/chats_screen.dart';

/// Team — everyone who uses Thanal, their role and job, one tap to call
/// or WhatsApp them, and requests between colleagues ("please call me",
/// "need a hand", "cover my duty"…). A tab, or opened from the menu.
class TeamScreen extends StatefulWidget {
  const TeamScreen(
      {super.key, this.standalone = false, this.showRequests = false});

  final bool standalone;

  /// Open on the Requests side (a tapped notification, the Home bell).
  final bool showRequests;

  static Future<void> open(BuildContext context,
          {bool requests = false, bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory,
              body: TeamScreen(
                  standalone: !fromMenu, showRequests: requests))));

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  late bool _requests = widget.showRequests;
  String _query = '';
  AppRole? _role;
  String? _selected;
  bool _split = false;

  static const _roleOrder = [
    AppRole.superAdmin,
    AppRole.manager,
    AppRole.nurse,
    AppRole.frontOffice,
    AppRole.staff,
  ];

  void _openMember(String id) {
    if (_split) {
      setState(() => _selected = id);
    } else {
      MemberScreen.open(context, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = AppScope.of(context).team;
    final width = MediaQuery.sizeOf(context).width;
    _split = Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (!_split) return _listPane(context);

    if (_selected != null && team.byId(_selected) == null) _selected = null;
    if (_selected == null && team.loaded) {
      // Whoever the top open request is with, else the first colleague.
      final open = [
        ...team.waitingForMe.map((r) => r.fromUser),
        ...team.onMyList.map((r) => r.fromUser),
        ...team.sent.where((r) => r.isOpen).map((r) => r.toUser ?? r.takenBy),
      ].whereType<String>();
      _selected = open.isNotEmpty
          ? open.first
          : team.colleagues.isNotEmpty
              ? team.colleagues.first.userId
              : team.myId;
    }
    return SplitPane(
      list: _listPane(context),
      nested: true,
      detailKey: ValueKey(_selected ?? 'none'),
      detail: _selected == null
          ? const SplitPlaceholder(
              icon: Icons.groups_2_outlined,
              title: 'Your team',
              message:
                  'Choose someone on the left to see their role, call them or send a request.',
            )
          : MemberScreen(userId: _selected!),
    );
  }

  Widget _listPane(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final team = AppScope.of(context).team;
    final badge = team.badge;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: team.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 120),
          children: [
            // ------------------------------------------------------ Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                  widget.standalone ? AppSpacing.md : AppSpacing.gutter,
                  12,
                  AppSpacing.md,
                  0),
              child: Row(
                children: [
                  if (widget.standalone &&
                      (ModalRoute.of(context)?.canPop ?? false)) ...[
                    Pressable(
                      onTap: () => Navigator.of(context).maybePop(),
                      semanticLabel: 'Back',
                      child: Container(
                        width: AppSpacing.minTouch,
                        height: AppSpacing.minTouch,
                        decoration: const BoxDecoration(
                            color: AppColors.cream, shape: BoxShape.circle),
                        child: const Icon(Icons.arrow_back_ios_new_rounded,
                            size: 18, color: AppColors.charcoal),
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
                          child: Text('Team',
                              style: AppTypography.serif(30, height: 1.1)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                            team.loaded
                                ? '${team.members.length} ${team.members.length == 1 ? 'person uses' : 'people use'} Thanal'
                                    '${badge > 0 ? ' · $badge waiting for you' : ''}'
                                : team.error != null
                                    ? 'Couldn’t load the team'
                                    : 'Loading the team…',
                            style: text.bodySmall?.copyWith(fontSize: 13)),
                      ],
                    ),
                  ),
                  _ChatsButton(unread: AppScope.of(context).chat.unreadChats),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const ValueKey('team-new-request'),
                    onPressed: team.loaded
                        ? () => showSendRequestSheet(context)
                        : null,
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.forest,
                        minimumSize: const Size(0, AppSpacing.minTouch)),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Request'),
                  ),
                ],
              ),
            ),

            // ---------------------------------------------- People / Requests
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _Segments(
                requests: _requests,
                people: team.members.length,
                badge: badge,
                onChanged: (v) => setState(() => _requests = v),
              ),
            ),

            if (team.error != null && !team.loaded)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Couldn’t load the team',
                message: team.error!,
                actionLabel: 'Try again',
                onAction: team.load,
              )
            else if (!team.loaded)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.forest)),
              )
            else if (_requests)
              ..._requestList(context, team)
            else
              ..._peopleList(context, team),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- People

  List<Widget> _peopleList(BuildContext context, TeamStore team) {
    final text = Theme.of(context).textTheme;
    final found = team.search(_query, role: _role);
    final me = team.myId;
    final waitingFrom = <String, int>{};
    for (final r in team.waitingForMe) {
      waitingFrom[r.fromUser] = (waitingFrom[r.fromUser] ?? 0) + 1;
    }
    final roles = [
      for (final r in _roleOrder)
        if (team.countOf(r) > 0) r
    ];

    Widget tile(TeamMember m) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: MemberTile(
            member: m,
            isMe: m.userId == me,
            selected: _split && _selected == m.userId,
            waiting: waitingFrom[m.userId] ?? 0,
            onTap: () => _openMember(m.userId),
          ),
        );

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: AppTextField(
          label: 'Find someone',
          hint: 'Name, role, job or phone',
          prefixIcon: Icons.search_rounded,
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      if (roles.length > 1) ...[
        const SizedBox(height: 14),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              RoleCountChip(
                label: 'Everyone',
                count: team.members.length,
                selected: _role == null,
                onTap: () => setState(() => _role = null),
              ),
              for (final r in roles)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: RoleCountChip(
                    key: ValueKey('role-${r.key}'),
                    label: r.label,
                    count: team.countOf(r),
                    selected: _role == r,
                    onTap: () =>
                        setState(() => _role = _role == r ? null : r),
                  ),
                ),
            ],
          ),
        ),
      ],
      if (found.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: EmptyState(
            compact: true,
            icon: Icons.person_search_outlined,
            title: 'No one matches',
            message: 'Try a first name, a role like “nurse”, or a phone number.',
          ),
        )
      else
        for (final r in _roleOrder)
          if (found.any((m) => m.role == r)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Text(
                  '${TeamStore.sectionName(r).toUpperCase()} · ${found.where((m) => m.role == r).length}',
                  style: text.labelSmall),
            ),
            for (final m in found.where((m) => m.role == r)) tile(m),
          ],
      if (team.colleagues.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: _Note(
              icon: Icons.info_outline_rounded,
              text:
                  'Only you so far. When a manager gives someone a login, they show up here.'),
        ),

      // --------------------------------------------------- Staff list
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: _StaffListCard(),
      ),
    ];
  }

  // -------------------------------------------------------------- Requests

  List<Widget> _requestList(BuildContext context, TeamStore team) {
    final text = Theme.of(context).textTheme;
    final waiting = team.waitingForMe;
    final mine = team.onMyList;
    final sentOpen = [for (final r in team.sent) if (r.isOpen) r];
    final earlier = [
      for (final r in team.requests)
        if (!r.isOpen) r
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    Widget section(String title, List<TeamRequest> list, {String? hint}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text('${title.toUpperCase()} · ${list.length}',
                  style: text.labelSmall),
            ),
            if (hint != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(hint,
                    style: text.bodySmall?.copyWith(fontSize: 12.5)),
              ),
            for (final r in list)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: RequestCard(request: r, onOpenPerson: _openMember),
              ),
          ],
        );

    if (waiting.isEmpty &&
        mine.isEmpty &&
        sentOpen.isEmpty &&
        earlier.isEmpty) {
      return [
        EmptyState(
          icon: Icons.mark_chat_unread_outlined,
          title: 'No requests yet',
          message:
              'Need a colleague to call you, lend a hand or cover your duty? '
              'Send a request — they get a notification and can answer “I’m on it”.',
          actionLabel: 'Send a request',
          onAction: () => showSendRequestSheet(context),
        ),
      ];
    }

    return [
      if (waiting.isEmpty && mine.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: _Note(
              icon: Icons.check_circle_outline_rounded,
              text: 'Nothing waiting for you.'),
        ),
      if (waiting.isNotEmpty) section('Waiting for you', waiting),
      if (mine.isNotEmpty)
        section('You’re on it', mine,
            hint: 'Mark each one done when it’s sorted.'),
      if (sentOpen.isNotEmpty) section('Sent by you', sentOpen),
      if (earlier.isNotEmpty)
        section('Earlier · last 2 weeks', earlier.take(20).toList()),
    ];
  }
}

/// People | Requests switch.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.requests,
    required this.people,
    required this.badge,
    required this.onChanged,
  });
  final bool requests;
  final int people;
  final int badge;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(bool value, String label, IconData icon, {int? count, int? alert}) {
      final on = requests == value;
      return Expanded(
        child: Material(
          color: on ? AppColors.forest : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: InkWell(
            key: ValueKey(value ? 'team-tab-requests' : 'team-tab-people'),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: () => onChanged(value),
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                      size: 18,
                      color: on ? AppColors.sun : AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Text(label,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: on ? AppColors.ivory : AppColors.charcoal)),
                  if (alert != null && alert > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(
                          color: AppColors.attention,
                          borderRadius:
                              BorderRadius.circular(AppRadius.pill)),
                      child: Text('$alert',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800)),
                    ),
                  ] else if (count != null) ...[
                    const SizedBox(width: 6),
                    Text('$count',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: on ? AppColors.sun : AppColors.goldDeep)),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          seg(false, 'People', Icons.groups_2_outlined, count: people),
          seg(true, 'Requests', Icons.mark_chat_unread_outlined,
              alert: badge),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.goldDeep),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.charcoal)),
            ),
          ],
        ),
      );
}

/// The whole house staff list (people without a login too), by
/// department.
class _StaffListCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final staff = AppScope.of(context).staff;
    return Material(
      color: AppColors.sand,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        key: const ValueKey('team-staff-list'),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () => StaffScreen.open(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.diversity_3_outlined,
                    color: AppColors.goldDeep),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Whole staff list',
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                        staff.loaded
                            ? '${staff.total} people in the house, by department — with or without the app'
                            : 'Everyone in the house, by department',
                        style: text.bodySmall?.copyWith(fontSize: 12.5)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens Chats; shows how many chats have new messages.
class _ChatsButton extends StatelessWidget {
  const _ChatsButton({required this.unread});
  final int unread;

  @override
  Widget build(BuildContext context) => Pressable(
        key: const ValueKey('team-chats'),
        onTap: () => ChatsScreen.open(context),
        semanticLabel: unread > 0 ? 'Chats, $unread with new messages' : 'Chats',
        child: Container(
          width: AppSpacing.minTouch,
          height: AppSpacing.minTouch,
          decoration: const BoxDecoration(color: AppColors.cream, shape: BoxShape.circle),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.forest, size: 22),
              if (unread > 0)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2F7A5B),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: AppColors.ivory, width: 1.5),
                    ),
                    child: Text('$unread',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
            ],
          ),
        ),
      );
}

