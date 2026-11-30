import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/toast.dart';
import '../../data/auth/app_role.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../../state/team_store.dart';
import 'team_parts.dart';

/// Ask a colleague — or anyone in a role — for something. Opens with
/// [to] / [toRole] / [kind] already chosen when called from their page.
Future<void> showSendRequestSheet(
  BuildContext context, {
  TeamMember? to,
  AppRole? toRole,
  RequestKind? kind,
}) =>
    showAppSheet<void>(
      context,
      title: 'Send a request',
      subtitle: 'They get a notification and can answer “I’m on it”.',
      builder: (_) => _SendRequestForm(to: to, toRole: toRole, kind: kind),
    );

class _SendRequestForm extends StatefulWidget {
  const _SendRequestForm({this.to, this.toRole, this.kind});
  final TeamMember? to;
  final AppRole? toRole;
  final RequestKind? kind;

  @override
  State<_SendRequestForm> createState() => _SendRequestFormState();
}

class _SendRequestFormState extends State<_SendRequestForm> {
  TeamMember? _to;
  AppRole? _toRole;
  RequestKind _kind = RequestKind.callMe;
  bool _urgent = false;
  final _message = TextEditingController();
  final _place = TextEditingController();

  @override
  void initState() {
    super.initState();
    _to = widget.to;
    _toRole = widget.to == null ? widget.toRole : null;
    _kind = widget.kind ?? RequestKind.callMe;
  }

  @override
  void dispose() {
    _message.dispose();
    _place.dispose();
    super.dispose();
  }

  String get _toLabel => _to != null
      ? _to!.name
      : _toRole != null
          ? TeamStore.groupName(_toRole!)
          : 'Choose who';

  String get _messageHint => switch (_kind) {
        RequestKind.callMe => 'e.g. About tomorrow’s hospital trip',
        RequestKind.comeHelp => 'e.g. Need two people to lift a resident',
        RequestKind.coverDuty => 'e.g. 2 PM to 4 PM, I have to go to the bank',
        RequestKind.checkResident => 'Who, and what to look for',
        RequestKind.other => 'What do you need?',
      };

  Future<void> _pickTo() async {
    final picked = await pickRecipient(context);
    if (picked == null) return;
    setState(() {
      _to = picked.$1;
      _toRole = picked.$2;
    });
  }

  Future<void> _send() async {
    if (_to == null && _toRole == null) throw 'Choose who the request is for.';
    final team = AppScope.read(context).team;
    await team.send(
      toUser: _to?.userId,
      toRole: _toRole,
      kind: _kind,
      message: _message.text,
      place: _place.text,
      urgent: _urgent,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    showToast(
        _to != null
            ? '${_to!.callName} will get a notification.'
            : 'Everyone in ${TeamStore.groupName(_toRole!).toLowerCase()} will get a notification. The first to answer takes it.',
        title: 'Request sent');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // --------------------------------------------------------- To
        const FieldLabel('To', required: true),
        const SizedBox(height: 8),
        Material(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: InkWell(
            key: const ValueKey('request-to'),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: _pickTo,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  if (_to != null)
                    MemberAvatar(member: _to!, size: 38)
                  else
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                          color: _toRole?.tint ?? AppColors.sand,
                          shape: BoxShape.circle),
                      child: Icon(
                          _toRole?.icon ?? Icons.person_search_outlined,
                          size: 20,
                          color: _toRole?.accent ?? AppColors.goldDeep),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_toLabel,
                            style: text.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        Text(
                            _to != null
                                ? _to!.jobLine
                                : _toRole != null
                                    ? 'Everyone with this role — the first to answer takes it'
                                    : 'A person, or anyone in a role',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  Text('Change',
                      style: text.labelLarge
                          ?.copyWith(color: AppColors.forest)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // ------------------------------------------------------- What
        const FieldLabel('What do you need?', required: true),
        const SizedBox(height: 8),
        ChoiceWrap<RequestKind>(
          options: [
            for (final k in RequestKind.values)
              ChoiceOption(k, k.label, icon: k.icon),
          ],
          selected: {_kind},
          onChanged: (s) {
            if (s.isNotEmpty) setState(() => _kind = s.first);
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: _kind == RequestKind.other ? 'Your request' : 'Details',
          controller: _message,
          hint: _messageHint,
          maxLines: 3,
          required: _kind == RequestKind.other,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Where',
          controller: _place,
          hint: 'e.g. Ward B, Main gate, Office',
          prefixIcon: Icons.place_outlined,
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchRow(
          title: 'Urgent',
          subtitle: 'Shown in red, at the top of their list',
          value: _urgent,
          onChanged: (v) => setState(() => _urgent = v),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
            'The lock-screen notification only says what kind of request it is — never your details.',
            style: text.bodySmall?.copyWith(fontSize: 12)),
        const SizedBox(height: AppSpacing.lg),
        AsyncButton(
          key: const ValueKey('request-send'),
          label: 'Send request',
          icon: Icons.send_rounded,
          onPressed: _send,
        ),
      ],
    );
  }
}

/// Choose a person, or a whole role ("any nurse"). Returns (person, role)
/// with exactly one set.
Future<(TeamMember?, AppRole?)?> pickRecipient(BuildContext context) =>
    showAppSheet<(TeamMember?, AppRole?)>(
      context,
      title: 'Who is it for?',
      builder: (_) => const _RecipientPicker(),
    );

class _RecipientPicker extends StatefulWidget {
  const _RecipientPicker();

  @override
  State<_RecipientPicker> createState() => _RecipientPickerState();
}

class _RecipientPickerState extends State<_RecipientPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final team = AppScope.of(context).team;
    final people = [
      for (final m in team.search(_q))
        if (m.userId != team.myId) m
    ];
    final roles = [
      for (final r in const [AppRole.nurse, AppRole.manager, AppRole.frontOffice, AppRole.staff])
        if (team.members.any((m) => m.role == r && m.userId != team.myId)) r
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (roles.isNotEmpty && _q.isEmpty) ...[
          Text('ANYONE IN A ROLE', style: text.labelSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in roles)
                ActionChip(
                  key: ValueKey('to-role-${r.key}'),
                  avatar: Icon(r.icon, size: 18, color: r.accent),
                  label: Text(TeamStore.groupName(r)),
                  backgroundColor: r.tint,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => Navigator.of(context).pop((null, r)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppTextField(
          label: 'A person',
          hint: 'Search by name or job',
          prefixIcon: Icons.search_rounded,
          onChanged: (v) => setState(() => _q = v),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (people.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('No one matches.', style: text.bodyMedium),
          ),
        for (final m in people)
          ListTile(
            key: ValueKey('to-${m.userId}'),
            contentPadding: EdgeInsets.zero,
            leading: MemberAvatar(member: m, size: 40),
            title: Text(m.name,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text(m.hasJob ? '${m.role.label} · ${m.jobLine}' : m.role.label,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => Navigator.of(context).pop((m, null)),
          ),
      ],
    );
  }
}

/// "Can't now" — an optional short reason. Null when they back out.
Future<String?> askDeclineReason(BuildContext context) =>
    showAppSheet<String>(
      context,
      title: 'Can’t do it now?',
      subtitle: 'Let them know why, so they can ask someone else.',
      builder: (_) => const _DeclineForm(),
    );

class _DeclineForm extends StatefulWidget {
  const _DeclineForm();

  @override
  State<_DeclineForm> createState() => _DeclineFormState();
}

class _DeclineFormState extends State<_DeclineForm> {
  final _reply = TextEditingController();

  static const _quick = [
    'Busy with a resident',
    'Not on duty now',
    'In a meeting',
    'Out of the house',
  ];

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in _quick)
                ActionChip(
                  label: Text(q),
                  backgroundColor: AppColors.cream,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => Navigator.of(context).pop(q),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'Or write a reply',
            controller: _reply,
            hint: 'Optional',
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('decline-send'),
              onPressed: () => Navigator.of(context).pop(_reply.text.trim()),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  minimumSize: const Size.fromHeight(52)),
              child: const Text('Send answer'),
            ),
          ),
        ],
      );
}
