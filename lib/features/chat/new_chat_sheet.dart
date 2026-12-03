import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/toast.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import 'chat_parts.dart';

/// "New chat": tap a colleague to message them, or make a group.
/// Returns the chat to open.
Future<String?> showNewChatSheet(BuildContext context) => _sheet<String>(
      context,
      (sheet) => const _NewChat(),
    );

/// Choose people (adding to a group). Returns their ids.
Future<List<String>?> pickPeople(BuildContext context,
        {required String title, Set<String> exclude = const {}}) =>
    _sheet<List<String>>(
      context,
      (sheet) => _PickMany(
        title: title,
        exclude: exclude,
        button: 'Add',
        onDone: (ids) => Navigator.pop(sheet, ids),
      ),
    );

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ivory,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl))),
      builder: (s) => FractionallySizedBox(heightFactor: 0.92, child: builder(s)),
    );

class _NewChat extends StatefulWidget {
  const _NewChat();

  @override
  State<_NewChat> createState() => _NewChatState();
}

class _NewChatState extends State<_NewChat> {
  /// 0 = choose a person · 1 = group members · 2 = group name
  int _step = 0;
  String _query = '';
  List<String> _members = const [];
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _direct(String userId) async {
    setState(() => _busy = true);
    try {
      final id = await AppScope.read(context).chat.openDirect(userId);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showToast('$e', tone: ToastTone.error);
      }
    }
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast('Give the group a name.', tone: ToastTone.error);
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await AppScope.read(context).chat.createGroup(name, _members);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showToast('$e', tone: ToastTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: switch (_step) {
        1 => _PickMany(
            key: const ValueKey('members'),
            title: 'New group',
            button: 'Next',
            initial: _members,
            onBack: () => setState(() => _step = 0),
            onDone: (ids) => setState(() {
              _members = ids;
              _step = 2;
            }),
          ),
        2 => _groupName(context),
        _ => _people(context),
      },
    );
  }

  Widget _people(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final people = _sorted(app, app.team.search(_query).where((m) => m.userId != app.team.myId).toList());
    return Column(
      key: const ValueKey('people'),
      children: [
        _SheetTitle(title: 'New chat', subtitle: '${people.length} colleagues'),
        _Search(onChanged: (v) => setState(() => _query = v)),
        if (_busy) const LinearProgressIndicator(color: AppColors.forest, minHeight: 2),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (_query.isEmpty)
                ListTile(
                  key: const ValueKey('chat-new-group'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                  leading: Container(
                    width: 50,
                    height: 50,
                    decoration: const BoxDecoration(gradient: AppColors.greenGradient, shape: BoxShape.circle),
                    child: const Icon(Icons.group_add_rounded, color: AppColors.sun),
                  ),
                  title: Text('New group', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  subtitle: const Text('A shift, a department, an event team…'),
                  onTap: () => setState(() => _step = 1),
                ),
              if (_query.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, 14, AppSpacing.md, 6),
                  child: Text('COLLEAGUES',
                      style: text.labelSmall?.copyWith(letterSpacing: 1.2, color: AppColors.muted, fontWeight: FontWeight.w700)),
                ),
              for (final m in people)
                _PersonTile(member: m, onTap: _busy ? null : () => _direct(m.userId)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _groupName(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    return Column(
      key: const ValueKey('name'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(
          title: 'Name the group',
          subtitle: '${_members.length + 1} people, with you',
          onBack: () => setState(() => _step = 1),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 8, AppSpacing.md, 0),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(gradient: AppColors.greenGradient, shape: BoxShape.circle),
                child: const Icon(Icons.groups_rounded, color: AppColors.sun, size: 32),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextField(
                  key: const ValueKey('chat-group-name'),
                  controller: _name,
                  autofocus: true,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _create(),
                  style: text.titleMedium,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Night shift nurses',
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 14, AppSpacing.md, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in const ['Morning shift', 'Night shift', 'Nurses', 'Kitchen', 'Office', 'Event team'])
                ActionChip(
                  label: Text(s),
                  onPressed: () => _name.text = s,
                  backgroundColor: AppColors.cream,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 18, AppSpacing.md, 6),
          child: Text('MEMBERS', style: text.labelSmall?.copyWith(letterSpacing: 1.2, color: AppColors.muted, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: GridView.extent(
            maxCrossAxisExtent: 90,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            childAspectRatio: 0.8,
            children: [
              for (final id in _members)
                Column(
                  children: [
                    PersonAvatar(userId: id, size: 52, showOnline: false),
                    const SizedBox(height: 4),
                    Text(app.team.who(id)?.name ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelSmall),
                  ],
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: FilledButton.icon(
              key: const ValueKey('chat-group-create'),
              onPressed: _busy ? null : _create,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.forest,
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              icon: _busy
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_rounded),
              label: const Text('Create group'),
            ),
          ),
        ),
      ],
    );
  }
}

/// Online first, then A–Z.
List<TeamMember> _sorted(AppState app, List<TeamMember> list) {
  final online = app.chat.online;
  return list
    ..sort((a, b) {
      final oa = online.contains(a.userId), ob = online.contains(b.userId);
      if (oa != ob) return oa ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
}

class _PickMany extends StatefulWidget {
  const _PickMany({
    super.key,
    required this.title,
    required this.button,
    required this.onDone,
    this.onBack,
    this.exclude = const {},
    this.initial = const [],
  });

  final String title;
  final String button;
  final ValueChanged<List<String>> onDone;
  final VoidCallback? onBack;
  final Set<String> exclude;
  final List<String> initial;

  @override
  State<_PickMany> createState() => _PickManyState();
}

class _PickManyState extends State<_PickMany> {
  late final _chosen = <String>[...widget.initial];
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final people = _sorted(app, [
      for (final m in app.team.search(_query))
        if (m.userId != app.team.myId && !widget.exclude.contains(m.userId)) m
    ]);
    return Column(
      children: [
        _SheetTitle(
          title: widget.title,
          subtitle: _chosen.isEmpty ? 'Choose people' : '${_chosen.length} chosen',
          onBack: widget.onBack,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _chosen.isEmpty
              ? const SizedBox(width: double.infinity)
              : SizedBox(
                  height: 86,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                    children: [
                      for (final id in _chosen)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: GestureDetector(
                            onTap: () => setState(() => _chosen.remove(id)),
                            child: Column(
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    PersonAvatar(userId: id, size: 50, showOnline: false),
                                    const Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: CircleAvatar(
                                        radius: 10,
                                        backgroundColor: AppColors.muted,
                                        child: Icon(Icons.close_rounded, size: 13, color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(app.team.who(id)?.name ?? '',
                                    style: Theme.of(context).textTheme.labelSmall),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        _Search(onChanged: (v) => setState(() => _query = v)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              for (final m in people)
                _PersonTile(
                  member: m,
                  checked: _chosen.contains(m.userId),
                  onTap: () => setState(() => _chosen.contains(m.userId)
                      ? _chosen.remove(m.userId)
                      : _chosen.add(m.userId)),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: FilledButton(
              key: const ValueKey('chat-pick-done'),
              onPressed: _chosen.isEmpty ? null : () => widget.onDone(List.of(_chosen)),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.forest,
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              child: Text(_chosen.isEmpty ? widget.button : '${widget.button} · ${_chosen.length}'),
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.member, required this.onTap, this.checked});
  final TeamMember member;
  final VoidCallback? onTap;
  final bool? checked;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final online = AppScope.of(context).chat.online.contains(member.userId);
    final c = checked;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2),
      leading: PersonAvatar(userId: member.userId, size: 48),
      title: Text(member.preferredName ?? member.name,
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [online ? 'online' : member.role.label, if (member.job != null) member.job!].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: text.bodySmall?.copyWith(color: online ? ChatColors.unread : AppColors.textSecondary),
      ),
      trailing: c == null
          ? null
          : AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c ? AppColors.forest : Colors.transparent,
                border: Border.all(color: c ? AppColors.forest : AppColors.muted, width: 2),
              ),
              child: c ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
            ),
      onTap: onTap,
    );
  }
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle({required this.title, required this.subtitle, this.onBack});
  final String title;
  final String subtitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, AppSpacing.md, 6),
        child: Row(
          children: [
            IconButton(
              tooltip: onBack == null ? 'Close' : 'Back',
              onPressed: onBack ?? () => Navigator.pop(context),
              icon: Icon(onBack == null ? Icons.close_rounded : Icons.arrow_back_rounded),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTypography.serif(24)),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Search extends StatelessWidget {
  const _Search({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 4, AppSpacing.md, 8),
        child: TextField(
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: 'Search name, role or job',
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
      );
}
