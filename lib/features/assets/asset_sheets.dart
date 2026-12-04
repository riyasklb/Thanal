import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/toast.dart';
import '../../core/widgets/when_picker.dart';
import '../../data/assets/asset.dart';
import '../../data/rooms/room.dart';
import '../../state/app_scope.dart';
import 'asset_parts.dart';

num? _money(String s) {
  final t = s.replaceAll(RegExp(r'[^0-9.]'), '');
  return t.isEmpty ? null : num.tryParse(t);
}

final _moneyInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];

// ------------------------------------------------------------ Report

/// Anyone: "the fan is making a noise". Picks the thing first when
/// [asset] is null.
Future<void> showReportProblem(BuildContext context, {Asset? asset}) async {
  var a = asset;
  a ??= await _chooseAsset(context);
  if (a == null || !context.mounted) return;
  final chosen = a;
  await showAppSheet<void>(
    context,
    title: 'Report a problem',
    subtitle: [chosen.name, if (chosen.where.isNotEmpty) chosen.where].join(' · '),
    builder: (s) => _ReportForm(asset: chosen),
  );
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.asset});

  final Asset asset;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _problem = TextEditingController();
  var _urgency = IssueUrgency.normal;
  XFile? _photo;

  static const _quick = [
    'Not working',
    'Making a noise',
    'Leaking',
    'Broken',
    'Loose / wobbly',
    'Needs cleaning',
    'Smells of burning',
  ];

  @override
  void dispose() {
    _problem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final open = widget.asset.openIssues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (open.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warningSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Already reported: “${open.first.problem}”'
                    '${open.length > 1 ? ' and ${open.length - 1} more' : ''}. '
                    'Report again only if it is something else.',
                    style: text.bodySmall?.copyWith(color: AppColors.charcoal),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in _quick)
              ActionChip(
                label: Text(q),
                onPressed: () {
                  final t = _problem.text.trim();
                  _problem.text = t.isEmpty ? q : '$t. $q';
                  _problem.selection = TextSelection.collapsed(offset: _problem.text.length);
                  setState(() {});
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'What’s wrong?',
          required: true,
          controller: _problem,
          maxLines: 3,
          hint: 'Tap a phrase above, or write it in your own words',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        const FieldLabel('How soon does it need fixing?'),
        const SizedBox(height: 8),
        SegmentedButton<IssueUrgency>(
          segments: [
            for (final u in IssueUrgency.values)
              ButtonSegment(
                value: u,
                label: Text(u.label),
                icon: Icon(switch (u) {
                  IssueUrgency.low => Icons.schedule_rounded,
                  IssueUrgency.normal => Icons.build_outlined,
                  IssueUrgency.urgent => Icons.priority_high_rounded,
                }),
              ),
          ],
          selected: {_urgency},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _urgency = s.first),
        ),
        if (_urgency == IssueUrgency.urgent) ...[
          const SizedBox(height: 8),
          Text('Admins and managers get a notification straight away.',
              style: text.bodySmall?.copyWith(color: AppColors.attention, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            final f = await pickAssetPhoto(context,
                canRemove: _photo != null, onRemove: () => setState(() => _photo = null));
            if (f != null && mounted) setState(() => _photo = f);
          },
          icon: Icon(_photo == null ? Icons.add_a_photo_outlined : Icons.check_circle_rounded,
              color: _photo == null ? null : AppColors.success),
          label: Text(_photo == null ? 'Add a photo (helps the repair person)' : 'Photo added — change'),
          style: OutlinedButton.styleFrom(
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        const SizedBox(height: 20),
        AsyncButton(
          label: 'Send report',
          icon: Icons.send_rounded,
          onPressed: _problem.text.trim().length < 2
              ? null
              : () async {
                  final store = AppScope.read(context).assets;
                  await store.report(widget.asset,
                      problem: _problem.text, urgency: _urgency, photo: _photo);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  showToast(
                      _urgency == IssueUrgency.urgent
                          ? 'Admins and managers have been told.'
                          : 'A manager will look at it. You’ll hear when it’s fixed.',
                      title: 'Problem reported');
                },
        ),
      ],
    );
  }
}

/// Search the house's things to report a problem with one.
Future<Asset?> _chooseAsset(BuildContext context) => showAppSheet<Asset>(
      context,
      title: 'What needs fixing?',
      subtitle: 'Find the thing — by name, room or tag',
      builder: (s) => const _AssetChooser(),
    );

class _AssetChooser extends StatefulWidget {
  const _AssetChooser();

  @override
  State<_AssetChooser> createState() => _AssetChooserState();
}

class _AssetChooserState extends State<_AssetChooser> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).assets;
    final list = [for (final a in store.active) if (a.matches(_q)) a];
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          autofocus: true,
          onChanged: (v) => setState(() => _q = v.trim()),
          decoration: InputDecoration(
            hintText: 'Fan, Room 12, GB-A-0012…',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              borderSide: const BorderSide(color: AppColors.hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              borderSide: const BorderSide(color: AppColors.hairline),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!store.loaded)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              store.active.isEmpty
                  ? 'Nothing has been added yet. Ask a manager to add it, or tell them in Chats.'
                  : 'Nothing matches “$_q”. Try the room name.',
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (c, i) => AssetRow(
                asset: list[i],
                onTap: () => Navigator.of(context).pop(list[i]),
              ),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ Work on a problem

/// Managers: who is fixing it, then fixed (with cost and a note) or can't.
Future<void> showIssueSheet(BuildContext context, Asset asset, AssetIssue issue) =>
    showAppSheet<void>(
      context,
      title: issue.isOpen ? 'Work on this problem' : 'Problem',
      subtitle: '${asset.name} · reported by ${issue.reportedName.isEmpty ? 'someone' : issue.reportedName}',
      builder: (s) => _IssueForm(asset: asset, issue: issue),
    );

class _IssueForm extends StatefulWidget {
  const _IssueForm({required this.asset, required this.issue});

  final Asset asset;
  final AssetIssue issue;

  @override
  State<_IssueForm> createState() => _IssueFormState();
}

class _IssueFormState extends State<_IssueForm> {
  late var _status = widget.issue.status == IssueStatus.open && widget.issue.assignedTo.isEmpty
      ? IssueStatus.inProgress
      : widget.issue.status;
  late var _urgency = widget.issue.urgency;
  late final _who = TextEditingController(text: widget.issue.assignedTo);
  late final _cost = TextEditingController(
      text: widget.issue.cost == null ? '' : widget.issue.cost!.round().toString());
  late final _note = TextEditingController(text: widget.issue.resolvedNote);

  @override
  void dispose() {
    _who.dispose();
    _cost.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final i = widget.issue;
    final done = _status == IssueStatus.fixed || _status == IssueStatus.cantFix;
    final vendor = widget.asset.vendor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IssueCard(issue: i),
        const SizedBox(height: 18),
        const FieldLabel('Where is it now?'),
        const SizedBox(height: 8),
        ChoiceWrap<IssueStatus>(
          options: [
            for (final s in IssueStatus.values) ChoiceOption(s, s.label, icon: s.icon),
          ],
          selected: {_status},
          onChanged: (s) => setState(() => _status = s.first),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Who is fixing it',
          controller: _who,
          hint: vendor.isNotEmpty ? vendor : 'Electrician, plumber, the shop…',
          textCapitalization: TextCapitalization.words,
        ),
        if (_who.text.isEmpty && vendor.isNotEmpty) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(Icons.storefront_outlined, size: 16),
              label: Text(vendor),
              onPressed: () => setState(() => _who.text = vendor),
            ),
          ),
        ],
        if (i.isOpen && !done) ...[
          const SizedBox(height: 16),
          const FieldLabel('How soon'),
          const SizedBox(height: 8),
          ChoiceWrap<IssueUrgency>(
            options: [for (final u in IssueUrgency.values) ChoiceOption(u, u.label)],
            selected: {_urgency},
            onChanged: (s) => setState(() => _urgency = s.first),
          ),
        ],
        if (done) ...[
          const SizedBox(height: 16),
          AppTextField(
            label: 'Cost (₹)',
            controller: _cost,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: _moneyInput,
            prefixIcon: Icons.currency_rupee_rounded,
            hint: '0 if it was free',
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: _status == IssueStatus.fixed ? 'What was done' : 'Why it can’t be fixed',
            controller: _note,
            maxLines: 2,
            hint: _status == IssueStatus.fixed ? 'Capacitor replaced' : 'Motor burnt — needs a new fan',
          ),
          if (_status == IssueStatus.fixed && i.reportedName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${i.reportedName.split(' ').first} will get a notification that it’s fixed.',
                style: text.bodySmall),
          ],
        ],
        const SizedBox(height: 20),
        AsyncButton(
          label: done ? 'Save' : 'Update',
          icon: done ? Icons.task_alt_rounded : Icons.check_rounded,
          onPressed: () async {
            final store = AppScope.read(context).assets;
            await store.updateIssue(widget.asset, i,
                status: _status,
                assignedTo: _who.text,
                cost: done ? _money(_cost.text) : i.cost,
                note: done ? _note.text : i.resolvedNote,
                urgency: _urgency);
            if (!context.mounted) return;
            Navigator.of(context).pop();
            if (_status == IssueStatus.cantFix && mounted) {
              showToast('Mark it “Not working” or disposed from its page if it’s gone for good.',
                  title: 'Closed', tone: ToastTone.info);
            } else {
              showToast(_status == IssueStatus.fixed ? '${widget.asset.name} is working again.' : 'Saved.',
                  title: _status == IssueStatus.fixed ? 'Fixed' : 'Updated');
            }
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Servicing

Future<void> showLogService(BuildContext context, Asset asset) => showAppSheet<void>(
      context,
      title: 'Log a service',
      subtitle: asset.serviceEveryMonths == null
          ? asset.name
          : '${asset.name} · every ${asset.serviceEveryMonths} months',
      builder: (s) => _ServiceForm(asset: asset),
    );

class _ServiceForm extends StatefulWidget {
  const _ServiceForm({required this.asset});

  final Asset asset;

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  var _day = DateTime.now();
  var _kind = ServiceKind.service;
  late final _by = TextEditingController(text: widget.asset.vendor);
  final _cost = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _by.dispose();
    _cost.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final every = widget.asset.serviceEveryMonths;
    final next = every == null
        ? null
        : DateTime(_day.year, _day.month + every, _day.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('What was done'),
        const SizedBox(height: 8),
        ChoiceWrap<ServiceKind>(
          options: [for (final k in ServiceKind.values) ChoiceOption(k, k.label, icon: k.icon)],
          selected: {_kind},
          onChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 16),
        const FieldLabel('When'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final now = DateTime.now();
            final d = await pickDate(context,
                initial: _day,
                first: DateTime(now.year - 5),
                last: now,
                title: 'When was it done?');
            if (d != null && mounted) setState(() => _day = d);
          },
          icon: const Icon(Icons.event_outlined),
          label: Text(dayLabel(_day)),
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Done by',
          controller: _by,
          hint: 'Service company or person',
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Cost (₹)',
          controller: _cost,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: _moneyInput,
          prefixIcon: Icons.currency_rupee_rounded,
          hint: '0 if under AMC / warranty',
        ),
        const SizedBox(height: 16),
        AppTextField(label: 'Note', controller: _note, maxLines: 2, hint: 'Filter changed, gas topped up'),
        if (next != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.event_repeat_rounded, size: 18, color: AppColors.info),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Next service will be due around ${dayLabel(next)}.',
                    style: text.bodySmall?.copyWith(color: AppColors.info, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        AsyncButton(
          label: 'Save',
          icon: Icons.check_rounded,
          onPressed: () async {
            await AppScope.read(context).assets.logService(widget.asset,
                doneOn: _day, kind: _kind, doneBy: _by.text, cost: _money(_cost.text), note: _note.text);
            if (!context.mounted) return;
            Navigator.of(context).pop();
            showToast('${_kind.label} on ${dayLabel(_day)} saved.', title: 'Logged');
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Move

Future<void> showMoveAsset(BuildContext context, Asset asset) => showAppSheet<void>(
      context,
      title: 'Move ${asset.name}',
      subtitle: asset.where.isEmpty ? 'Where is it now?' : 'Now in ${asset.where}',
      builder: (s) => _MoveForm(asset: asset),
    );

class _MoveForm extends StatefulWidget {
  const _MoveForm({required this.asset});

  final Asset asset;

  @override
  State<_MoveForm> createState() => _MoveFormState();
}

class _MoveFormState extends State<_MoveForm> {
  late String? _room = widget.asset.roomId;
  late final _place = TextEditingController(text: widget.asset.place);

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoomPicker(
          rooms: app.rooms.rooms,
          value: _room,
          onChanged: (v) => setState(() => _room = v),
        ),
        const SizedBox(height: 16),
        PlaceField(controller: _place, suggestions: app.assets.places),
        const SizedBox(height: 20),
        AsyncButton(
          label: 'Move here',
          icon: Icons.move_down_rounded,
          onPressed: _room == null && _place.text.trim().isEmpty
              ? null
              : () async {
                  await app.assets.move(widget.asset, roomId: _room, place: _place.text);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  showToast('${widget.asset.name} moved.', title: 'Moved');
                },
        ),
      ],
    );
  }
}

/// Room dropdown, grouped by block, with "Not in a room".
class RoomPicker extends StatelessWidget {
  const RoomPicker({super.key, required this.rooms, required this.value, required this.onChanged});

  final List<Room> rooms;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final sorted = [...rooms]..sort((a, b) => a.label.compareTo(b.label));
    final known = value == null || sorted.any((r) => r.id == value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Room'),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String?>(
          initialValue: known ? value : null,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surface,
            prefixIcon: const Icon(Icons.meeting_room_outlined, size: 20, color: AppColors.muted),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.hairline),
            ),
          ),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('Not in a room')),
            for (final r in sorted)
              DropdownMenuItem<String?>(value: r.id, child: Text(r.label, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// "Kitchen", "Main office"… with places used before as chips.
class PlaceField extends StatefulWidget {
  const PlaceField({super.key, required this.controller, required this.suggestions});

  final TextEditingController controller;
  final List<String> suggestions;

  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  static const _common = ['Main office', 'Kitchen', 'Dining hall', 'Store room', 'Reception', 'Prayer hall', 'Laundry', 'Terrace'];

  @override
  Widget build(BuildContext context) {
    final chips = {...widget.suggestions, ..._common}.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Place (or spot in the room)',
          controller: widget.controller,
          hint: 'Kitchen, near the window…',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in chips)
              ChoiceChip(
                label: Text(p),
                showCheckmark: false,
                selected: widget.controller.text.trim() == p,
                onSelected: (on) => setState(() => widget.controller.text = on ? p : ''),
              ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Condition

/// Mark not working / working again / disposed (with a reason).
Future<void> showConditionSheet(BuildContext context, Asset asset) => showAppSheet<void>(
      context,
      title: 'Condition',
      subtitle: asset.name,
      builder: (s) => _ConditionForm(asset: asset),
    );

class _ConditionForm extends StatefulWidget {
  const _ConditionForm({required this.asset});

  final Asset asset;

  @override
  State<_ConditionForm> createState() => _ConditionFormState();
}

class _ConditionFormState extends State<_ConditionForm> {
  late var _c = widget.asset.condition;
  late final _why = TextEditingController(text: widget.asset.disposedReason);

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in AssetCondition.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OptionCard(
              icon: c.icon,
              title: c.label,
              subtitle: switch (c) {
                AssetCondition.good => 'Working as it should',
                AssetCondition.needsAttention => 'Works, but something isn’t right',
                AssetCondition.broken => 'Can’t be used until it is repaired',
                AssetCondition.disposed => 'Sold, scrapped or given away — kept for the record',
              },
              tint: c.soft,
              accent: c.color,
              horizontal: true,
              selected: _c == c,
              onTap: () => setState(() => _c = c),
            ),
          ),
        if (_c == AssetCondition.disposed) ...[
          const SizedBox(height: 8),
          AppTextField(label: 'What happened to it', controller: _why, hint: 'Scrapped — beyond repair'),
          const SizedBox(height: 6),
          Text('It leaves the lists but stays in the records.', style: text.bodySmall),
        ],
        const SizedBox(height: 20),
        AsyncButton(
          label: 'Save',
          onPressed: _c == widget.asset.condition && _c != AssetCondition.disposed
              ? null
              : () async {
                  await AppScope.read(context).assets.setCondition(widget.asset, _c, reason: _why.text);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  showToast('${widget.asset.name}: ${_c.label.toLowerCase()}.', title: 'Updated');
                },
        ),
      ],
    );
  }
}
