import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/monogram_avatar.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/resident_avatar.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';

void _toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

// -------------------------------------------------------------- Check in

/// Check a visitor in. Pass [resident] to skip the resident picker.
Future<void> showCheckInSheet(BuildContext context, {Resident? resident}) =>
    showAppSheet<void>(
      context,
      title: 'Check in a visitor',
      subtitle: resident == null
          ? 'Who are they visiting?'
          : 'Visiting ${resident.displayName}',
      builder: (_) => _CheckInFlow(initial: resident),
    );

class _CheckInFlow extends StatefulWidget {
  const _CheckInFlow({this.initial});

  final Resident? initial;

  @override
  State<_CheckInFlow> createState() => _CheckInFlowState();
}

class _CheckInFlowState extends State<_CheckInFlow> {
  late String? _residentId = widget.initial?.id;
  String _query = '';
  ApprovedVisitor? _visitor;
  bool _someoneElse = false;
  final _name = TextEditingController();
  final _relation = TextEditingController();
  final _notes = TextEditingController();
  VisitPurpose _purpose = VisitPurpose.family;
  bool _idSeen = false;

  /// Visiting hours at Gandhibhavan: 10:00 AM – 5:30 PM.
  static bool _withinHours(DateTime t) {
    final m = t.hour * 60 + t.minute;
    return m >= 10 * 60 && m <= 17 * 60 + 30;
  }

  @override
  void dispose() {
    _name.dispose();
    _relation.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    final r = _residentId == null ? null : store.byId(_residentId!);
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      alignment: Alignment.topCenter,
      child: r == null ? _pickResident(store.items) : _details(r),
    );
  }

  Widget _pickResident(List<Resident> all) {
    final q = _query.toLowerCase();
    final list = all
        .where((r) =>
            r.status == ResidentStatus.present &&
            (q.isEmpty ||
                r.fullName.toLowerCase().contains(q) ||
                r.room.toLowerCase().contains(q)))
        .take(8)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Resident',
          hint: 'Search name or room',
          prefixIcon: Icons.search_rounded,
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final r in list)
          _Row(
            leading: ResidentAvatar(resident: r, size: 40),
            title: r.displayName,
            subtitle: r.activeVisit != null
                ? 'With ${r.activeVisit!.visitorName} now'
                : '${r.age} yrs · ${r.room}',
            trailing: const Icon(Icons.chevron_right_rounded,
                color: AppColors.muted),
            onTap: () => setState(() => _residentId = r.id),
          ),
      ],
    );
  }

  Widget _details(Resident r) {
    final text = Theme.of(context).textTheme;
    final blocked = r.isMinor && _someoneElse && _purpose != VisitPurpose.official;
    final name = _someoneElse ? _name.text.trim() : _visitor?.name ?? '';
    final relation =
        _someoneElse ? _relation.text.trim() : _visitor?.relation ?? '';
    final ready = name.isNotEmpty &&
        relation.isNotEmpty &&
        !blocked &&
        (!_someoneElse || _idSeen);

    if (r.activeVisit != null) {
      return _Notice(
        icon: Icons.info_outline_rounded,
        color: AppColors.info,
        background: AppColors.infoSoft,
        text:
            '${r.firstName} is with ${r.activeVisit!.visitorName} right now. Check them out before starting a new visit.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.initial == null)
          _Row(
            leading: ResidentAvatar(resident: r, size: 40),
            title: r.displayName,
            subtitle: r.room,
            trailing: TextButton(
              onPressed: () => setState(() {
                _residentId = null;
                _visitor = null;
              }),
              child: const Text('Change'),
            ),
          ),
        if (!_withinHours(DateTime.now()))
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.sm),
            child: _Notice(
              icon: Icons.schedule_rounded,
              color: AppColors.warning,
              background: AppColors.warningSoft,
              text:
                  'Outside visiting hours (10 AM – 5:30 PM). Allow only with the duty in-charge’s permission.',
            ),
          ),
        if (r.careType == CareType.palliative)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.sm),
            child: _Notice(
              icon: Icons.bed_outlined,
              color: AppColors.info,
              background: AppColors.infoSoft,
              text:
                  'Bedside visit — two people at a time, quiet voices, wash hands before going in.',
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        const FieldLabel('Visitor'),
        const SizedBox(height: AppSpacing.xs),
        if (r.approvedVisitors.isEmpty && !_someoneElse)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text('No approved visitors on file yet.',
                style: text.bodySmall),
          ),
        for (final v in r.approvedVisitors)
          _Row(
            selected: !_someoneElse && _visitor?.id == v.id,
            leading: MonogramAvatar(
                name: v.name, size: 40, background: AppColors.cream),
            title: v.name,
            subtitle:
                '${v.relation}${v.isGuardian ? ' · Guardian' : ''} · ${v.idProof.label}${v.idLast4.isEmpty ? '' : ' ••${v.idLast4}'}',
            trailing: Icon(
              !_someoneElse && _visitor?.id == v.id
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: AppColors.primary,
            ),
            onTap: () => setState(() {
              _visitor = v;
              _someoneElse = false;
            }),
          ),
        _Row(
          selected: _someoneElse,
          leading: const CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.cream,
            child: Icon(Icons.person_add_alt_outlined,
                size: 20, color: AppColors.primary),
          ),
          title: 'Someone else',
          subtitle: 'Not on the approved list',
          trailing: Icon(
            _someoneElse
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: AppColors.primary,
          ),
          onTap: () => setState(() {
            _someoneElse = true;
            _visitor = null;
          }),
        ),
        if (_someoneElse) ...[
          const SizedBox(height: AppSpacing.xs),
          CheckboxListTile(
            value: _idSeen,
            onChanged: (v) => setState(() => _idSeen = v ?? false),
            activeColor: AppColors.forest,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('ID proof seen',
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text('Aadhaar, voter ID or driving licence — required for anyone not on the approved list.',
                style: text.bodySmall),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Name',
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  label: 'Relation / role',
                  controller: _relation,
                  hint: 'Cousin, doctor…',
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Purpose'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<VisitPurpose>(
          options: [
            for (final p in VisitPurpose.values)
              ChoiceOption(p, p.label, icon: p.icon),
          ],
          selected: {_purpose},
          onChanged: (s) => setState(() => _purpose = s.first),
        ),
        if (blocked) ...[
          const SizedBox(height: AppSpacing.md),
          const _Notice(
            icon: Icons.shield_outlined,
            color: AppColors.attention,
            background: AppColors.attentionSoft,
            text:
                'Children can only meet approved visitors. Add this person to the approved list first, or choose “Official” for a CWC / police visit.',
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Notes (optional)',
          controller: _notes,
          hint: 'Items brought, anything to watch for…',
          maxLines: 2,
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: 'Check in',
          icon: Icons.login_rounded,
          onPressed: !ready
              ? null
              : () async {
                  await AppScope.read(context).store.checkIn(
                        r.id,
                        visitorName: name,
                        relation: relation,
                        purpose: _purpose,
                        notes: [
                          if (_someoneElse) 'ID proof seen',
                          _notes.text.trim(),
                        ].where((n) => n.isNotEmpty).join(' · '),
                      );
                  if (mounted) {
                    Navigator.pop(context);
                    _toast(context, '$name checked in to see ${r.firstName}');
                  }
                },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- Check out

Future<void> showCheckOutSheet(BuildContext context, Resident r, Visit v) =>
    showAppSheet<void>(
      context,
      title: 'Check out ${v.visitorName}',
      subtitle:
          'Visiting ${r.displayName} since ${Formatters.time(v.checkIn)} · ${Formatters.duration(v.duration)}',
      builder: (_) => _CheckOutForm(resident: r, visit: v),
    );

class _CheckOutForm extends StatefulWidget {
  const _CheckOutForm({required this.resident, required this.visit});

  final Resident resident;
  final Visit visit;

  @override
  State<_CheckOutForm> createState() => _CheckOutFormState();
}

class _CheckOutFormState extends State<_CheckOutForm> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'How did the visit go? (optional)',
          controller: _notes,
          hint: 'Mood, anything brought or promised…',
          maxLines: 3,
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: 'Check out',
          icon: Icons.logout_rounded,
          onPressed: () async {
            await AppScope.read(context).store.checkOut(
                widget.resident.id, widget.visit.id,
                notes: _notes.text.trim());
            if (context.mounted) {
              Navigator.pop(context);
              _toast(context, '${widget.visit.visitorName} checked out');
            }
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------- Add approved visitor

Future<void> showAddApprovedVisitorSheet(BuildContext context, Resident r) =>
    showAppSheet<void>(
      context,
      title: 'Approve a visitor',
      subtitle: 'For ${r.displayName}',
      builder: (_) => _ApproveForm(resident: r),
    );

class _ApproveForm extends StatefulWidget {
  const _ApproveForm({required this.resident});

  final Resident resident;

  @override
  State<_ApproveForm> createState() => _ApproveFormState();
}

class _ApproveFormState extends State<_ApproveForm> {
  final _name = TextEditingController();
  final _relation = TextEditingController();
  final _phone = TextEditingController();
  final _idNo = TextEditingController();
  IdProof _proof = IdProof.aadhaar;
  bool _guardian = false;

  @override
  void dispose() {
    for (final c in [_name, _relation, _phone, _idNo]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _name.text.trim().length > 1 &&
        _relation.text.trim().isNotEmpty &&
        _phone.text.length == 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Full name',
          required: true,
          controller: _name,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Relation',
                required: true,
                controller: _relation,
                hint: 'Son, niece…',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppTextField(
                label: 'Phone',
                required: true,
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('ID checked'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<IdProof>(
          options: [
            for (final p in IdProof.values) ChoiceOption(p, p.label),
          ],
          selected: {_proof},
          onChanged: (s) => setState(() => _proof = s.first),
        ),
        if (_proof != IdProof.none) ...[
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'ID number',
            controller: _idNo,
            helper: 'Only the last 4 digits are saved.',
            prefixIcon: Icons.lock_outline_rounded,
            textCapitalization: TextCapitalization.characters,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        SwitchRow(
          title: 'Legal guardian',
          subtitle: 'Can make decisions and take the resident out.',
          value: _guardian,
          onChanged: (v) => setState(() => _guardian = v),
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: 'Approve visitor',
          icon: Icons.verified_user_outlined,
          onPressed: !ready
              ? null
              : () async {
                  await AppScope.read(context).store.addApprovedVisitor(
                        widget.resident.id,
                        name: _name.text,
                        relation: _relation.text,
                        phone: _phone.text,
                        idProof: _proof,
                        idNumber: _idNo.text,
                        isGuardian: _guardian,
                      );
                  if (context.mounted) {
                    Navigator.pop(context);
                    _toast(context, '${_name.text.trim()} approved');
                  }
                },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Bits

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Pressable(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        haptic: false,
        pressedScale: 0.985,
        semanticLabel: '$title. $subtitle',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.hairline,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    Text(subtitle,
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: color, height: 1.4)),
          ),
        ],
      ),
    );
  }
}
