import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:flutter/services.dart';

import '../../core/media/attachments.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/staff/staff.dart';
import '../../state/app_scope.dart';
import 'staff_parts.dart';
import 'staff_profile_screen.dart';
import '../../core/widgets/when_picker.dart';

/// Add a person to the staff, or edit their details.
Future<void> showStaffForm(BuildContext context,
        {Staff? existing, Department? department}) =>
    showAppSheet<void>(
      context,
      title: existing == null ? 'Add staff' : 'Edit ${existing.firstName}',
      subtitle: existing == null
          ? 'Name, department, job and phone — the rest is optional'
          : '${existing.role} · ${existing.department.short}',
      builder: (_) => _StaffForm(existing: existing, department: department),
    );

class _StaffForm extends StatefulWidget {
  const _StaffForm({this.existing, this.department});
  final Staff? existing;
  final Department? department;

  @override
  State<_StaffForm> createState() => _StaffFormState();
}

class _StaffFormState extends State<_StaffForm> {
  late final Staff? e = widget.existing;
  late final _name = TextEditingController(text: e?.name);
  late final _role = TextEditingController(text: e?.role);
  late final _phone = TextEditingController(text: e?.phone);
  late final _place = TextEditingController(text: e?.workPlace);
  late final _qualification = TextEditingController(text: e?.qualification);
  late final _emName = TextEditingController(text: e?.emergencyName);
  late final _emPhone = TextEditingController(text: e?.emergencyPhone);
  late final _notes = TextEditingController(text: e?.notes);
  final _duty = TextEditingController();

  late Department? _dept = e?.department ?? widget.department;
  late final List<String> _duties = [...?e?.responsibilities];
  late bool _dutiesEdited = e != null;
  late bool _head = e?.isHead ?? false;
  late DateTime? _joined = e?.joined ?? (e == null ? DateTime.now() : null);
  late String? _photo = e?.photoUrl;

  @override
  void dispose() {
    for (final c in [
      _name, _role, _phone, _place, _qualification, _emName, _emPhone,
      _notes, _duty
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _missing => [
        if (_name.text.trim().length < 3) 'full name',
        if (_dept == null) 'department',
        if (_role.text.trim().isEmpty) 'job',
        if (_phone.text.trim().length != 10) 'a 10-digit phone',
        if (_emPhone.text.isNotEmpty && _emPhone.text.length != 10)
          'a 10-digit emergency phone',
      ];

  /// Picking a job fills in its usual responsibilities, until the user
  /// edits the list themselves.
  void _setRole(String role) {
    _role.text = role;
    if (!_dutiesEdited) {
      _duties
        ..clear()
        ..addAll(defaultResponsibilities[role] ?? const []);
    }
  }

  void _addDuty() {
    final t = _duty.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _duties.add(t);
      _duty.clear();
      _dutiesEdited = true;
    });
  }

  Future<void> _pickPhoto() async {
    final picked = await pickAttachments(context,
        category: 'Staff photo',
        sources: const {AttachSource.camera, AttachSource.gallery},
        title: 'Staff photo');
    if (picked.isNotEmpty) setState(() => _photo = picked.first.path);
  }

  Staff _build() => Staff(
        id: e?.id ?? '',
        name: _name.text.trim(),
        role: _role.text.trim(),
        department: _dept!,
        phone: _phone.text.trim(),
        responsibilities: List.of(_duties),
        isHead: _head,
        workPlace: _place.text.trim(),
        qualification: _qualification.text.trim(),
        joined: _joined,
        emergencyName: _emName.text.trim(),
        emergencyPhone: _emPhone.text.trim(),
        photoUrl: _photo,
        notes: _notes.text.trim(),
      );

  Widget _gap([double h = AppSpacing.md]) => SizedBox(height: h);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final missing = _missing;
    final dept = _dept;
    final digits = [FilteringTextInputFormatter.digitsOnly];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------------- Photo
        Row(
          children: [
            StaffAvatar(
              size: 60,
              staff: Staff(
                id: '',
                name: _name.text.isEmpty ? '?' : _name.text,
                role: '',
                department: dept ?? Department.office,
                phone: '',
                photoUrl: _photo,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(_photo == null || _photo!.startsWith('http')
                    ? 'Add a photo'
                    : 'Change photo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.hairline),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
        _gap(),
        AppTextField(
          label: 'Full name',
          required: true,
          controller: _name,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),

        // ------------------------------------------- Department & job
        _gap(AppSpacing.lg),
        const FieldLabel('Department', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<Department>(
          options: [
            for (final d in Department.values)
              ChoiceOption(d, d.short, icon: d.icon),
          ],
          selected: {?dept},
          onChanged: (v) => setState(() => _dept = v.first),
        ),
        if (dept != null) ...[
          _gap(AppSpacing.lg),
          const FieldLabel('Job', required: true),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<String>(
            options: [for (final r in dept.roles) ChoiceOption(r, r)],
            selected: {if (dept.roles.contains(_role.text)) _role.text},
            onChanged: (v) => setState(() => _setRole(v.first)),
          ),
          _gap(AppSpacing.sm),
          AppTextField(
            label: 'Or type the job',
            hint: 'e.g. Music teacher, Gardener',
            controller: _role,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
          ),
        ],
        _gap(),
        SwitchRow(
          title: 'Head of this department',
          value: _head,
          onChanged: (v) => setState(() => _head = v),
        ),

        // ---------------------------------------------- Responsibilities
        _gap(AppSpacing.lg),
        const FieldLabel('Responsibilities'),
        const SizedBox(height: AppSpacing.xs),
        if (_duties.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('Choose a job to fill these in, or add your own.',
                style: text.bodySmall),
          ),
        for (final (i, d) in _duties.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded,
                      size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(d, style: text.bodyMedium)),
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: () => setState(() {
                      _duties.removeAt(i);
                      _dutiesEdited = true;
                    }),
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Add a responsibility',
                hint: 'e.g. Night medicine round',
                controller: _duty,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add',
              onPressed: _addDuty,
              style: IconButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  minimumSize: const Size(52, 52)),
              icon: const Icon(Icons.add_rounded, color: AppColors.ivory),
            ),
          ],
        ),

        // ------------------------------------------------------ Contact
        _gap(AppSpacing.lg),
        AppTextField(
          label: 'Phone',
          required: true,
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [...digits, LengthLimitingTextInputFormatter(10)],
          onChanged: (_) => setState(() {}),
        ),
        _gap(),
        AppTextField(
          label: 'Works at',
          hint: 'Optional — e.g. Ward B, Main gate, Ambulance',
          controller: _place,
          textCapitalization: TextCapitalization.sentences,
        ),
        _gap(),
        AppTextField(
          label: 'Qualification',
          hint: 'Optional — e.g. MBBS, GNM, Heavy licence',
          controller: _qualification,
        ),
        _gap(),
        const FieldLabel('Joined'),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () async {
              final d = await pickDate(context,
                  initial: _joined ?? DateTime.now(),
                  first: DateTime(1980),
                  last: DateTime.now(),
                  title: 'Joined on');
              if (d != null) setState(() => _joined = d);
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_outlined,
                      size: 20, color: AppColors.forest),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        _joined == null
                            ? 'Choose a date'
                            : Formatters.fullDate(_joined!),
                        style: text.bodyLarge),
                  ),
                  const Text('Change',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
        _gap(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Emergency contact',
                hint: 'Optional',
                controller: _emName,
                textCapitalization: TextCapitalization.words,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppTextField(
                label: 'Their phone',
                controller: _emPhone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  ...digits,
                  LengthLimitingTextInputFormatter(10)
                ],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        _gap(),
        AppTextField(
          label: 'Notes',
          hint: 'Optional',
          controller: _notes,
          maxLines: 2,
        ),

        const SizedBox(height: AppSpacing.lg),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: ${missing.join(', ')}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          label: e == null ? 'Add to staff' : 'Save changes',
          icon: Icons.check_rounded,
          onPressed: missing.isNotEmpty
              ? null
              : () async {
                  final store = AppScope.read(context).staff;
                  final saved = e == null
                      ? await store.add(_build())
                      : await store.update(_build());
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  showToast(
                      e == null
                          ? '${saved.firstName} is now in ${saved.department.short}.'
                          : '${saved.firstName}’s details are updated.',
                      title: e == null ? 'Added to the team' : 'Saved');
                  if (e == null) StaffProfileScreen.open(context, saved.id);
                },
        ),
      ],
    );
  }
}
