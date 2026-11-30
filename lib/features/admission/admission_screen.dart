import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/layout/keyboard.dart';

import '../../core/widgets/toast.dart';

import '../../core/layout/readable_width.dart';
import 'package:flutter/services.dart';

import '../../core/media/attachments.dart';
import '../../data/api/residents_api.dart' show PartialSave;
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/admission_draft.dart';
import '../../data/api/seed.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../rooms/room_chooser.dart';
import 'admission_success_screen.dart';
import 'admission_widgets.dart';

/// New admission — five short steps that follow how people actually arrive
/// at Gandhibhavan: brought by police with no name, a child produced by the
/// CWC, a patient referred by hospital, an elder brought by family.
///
/// Only a few things are required; everything else can be filled later.
/// Papers are photographed instead of typed.
class AdmissionScreen extends StatefulWidget {
  const AdmissionScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(
          fullscreenDialog: true, builder: (_) => const ReadableWidth(child: AdmissionScreen())));

  @override
  State<AdmissionScreen> createState() => _AdmissionScreenState();
}

class _AdmissionScreenState extends State<AdmissionScreen> {
  late final AppState _app = AppScope.read(context);
  late final AdmissionDraft d = _app.admissionDraft ?? AdmissionDraft();
  late final PageController _pages = PageController(initialPage: d.step);
  final _controllers = <String, TextEditingController>{};
  final _belongingCtl = TextEditingController();
  bool _showErrors = false;
  bool _submitting = false;

  static const _labels = ['Arrival', 'Person', 'Health', 'Documents', 'Confirm'];
  static const _titles = [
    'Who is arriving?',
    'About the person',
    'Health on arrival',
    'Documents & belongings',
    'Family, bed & confirm',
  ];
  static const _hints = [
    'Choose the care needed and who brought them.',
    'Only what you know now — everything can be updated later.',
    'A quick check so the right person sees them first.',
    'Photograph papers instead of typing. Add more any time later.',
    'Check the summary, pick a bed and get approval.',
  ];

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _belongingCtl.dispose();
    _pages.dispose();
    super.dispose();
  }

  /// Controllers keyed by field so values survive page rebuilds.
  TextEditingController _ctl(String key, String initial) =>
      _controllers.putIfAbsent(key, () => TextEditingController(text: initial));

  void _set(VoidCallback fn) => setState(fn);

  // ------------------------------------------------------------ Validation

  List<String> _errors(int step) {
    final e = <String>[];
    switch (step) {
      case 0:
        if (d.careType == null) e.add('care');
        if (d.source == null) e.add('source');
        if (d.careType == CareType.children && d.reference.trim().isEmpty) {
          e.add('reference');
        }
      case 1:
        if (!d.nameUnknown && d.fullName.trim().length < 2) e.add('name');
        if (d.gender == null) e.add('gender');
        final age = int.tryParse(d.age);
        if (age == null || age > 120) {
          e.add('age');
        } else if (d.careType == CareType.children && age >= 18) {
          e.add('childAge');
        } else if (d.careType != CareType.children &&
            d.careType != CareType.specialNeeds &&
            age < 18) {
          e.add('adultAge');
        }
      case 2:
        if (d.condition == null) e.add('condition');
        if (d.mobility == null) e.add('mobility');
      case 3:
        break; // Nothing blocks here — missing papers become tasks.
      case 4:
        if (d.hasFamily == null) e.add('family');
        if (d.hasFamily == true && d.contactName.trim().length < 2) {
          e.add('contact');
        }
        if (d.hasFamily == true &&
            d.contactPhone.isNotEmpty &&
            d.contactPhone.length != 10) {
          e.add('phone');
        }
        if (d.bed == null) e.add('bed');
        if (d.approvedBy == null) e.add('approved');
    }
    return e;
  }

  bool _has(String key) => _showErrors && _errors(d.step).contains(key);

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _showErrors = false;
      d.step = step;
    });
    _pages.animateToPage(step,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic);
  }

  void _next() {
    final errors = _errors(d.step);
    if (errors.isNotEmpty) {
      HapticFeedback.heavyImpact();
      setState(() => _showErrors = true);
      showToast(
          errors.length == 1
              ? 'It’s marked in red.'
              : 'They’re marked in red.',
          title: errors.length == 1
              ? 'One thing is missing'
              : '${errors.length} things are missing',
          tone: ToastTone.warning);
      return;
    }
    if (d.step == _titles.length - 1) {
      _submit();
    } else {
      _goTo(d.step + 1);
    }
  }

  void _back() {
    if (d.step > 0) _goTo(d.step - 1);
  }

  // ---------------------------------------------------------------- Submit

  List<String> _nextSteps() {
    final type = d.careType!;
    return [
      switch (d.condition) {
        ArrivalCondition.hospitalNow =>
          'Hospital transfer — inform the duty nurse and arrange the ambulance',
        ArrivalCondition.doctorToday => 'Doctor to see them today',
        _ => 'Doctor review on the next ward round',
      },
      for (final m in d.missingRequired) 'Collect ${m.category.toLowerCase()}',
      if (d.photoPath == null) 'Take an identification photo',
      if (type == CareType.children) 'Next CWC review in 14 days',
      if (d.nameUnknown) 'Share photo with police for identification',
      'Care plan draft within 7 days',
    ];
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final type = d.careType!;
    final now = DateTime.now();
    final age = int.tryParse(d.age) ?? 0;
    final src = d.source!;
    final by = d.broughtBy.trim();
    final hasContact = d.hasFamily == true && d.contactName.trim().isNotEmpty;
    final cash = int.tryParse(d.cash) ?? 0;
    final belongings = [
      ...d.belongings,
      if (cash > 0) 'Cash ${Formatters.inr(cash)}',
    ];

    final resident = Resident(
      id: 'NEW', // the database gives the register number
      fullName: d.displayName,
      // Usually only an age is known at the gate — store an estimated DOB.
      dateOfBirth: DateTime(now.year - age, now.month, now.day),
      dobApproximate: d.ageApproximate,
      gender: d.gender!,
      careType: type,
      room: d.roomId == null ? '' : d.bed!,
      roomId: d.roomId,
      bedNo: d.bedNo,
      // The papers this arrival needs stay on their checklist.
      papersNeeded: [
        for (final slot in d.docSlots)
          if (slot.category != 'Medical papers') slot.category
      ],
      admittedOn: d.arrivedAt,
      status: d.condition == ArrivalCondition.hospitalNow
          ? ResidentStatus.hospital
          : ResidentStatus.present,
      mobility: d.mobility!,
      bloodGroup: d.bloodGroup,
      diet: d.diet,
      caseWorker: 'To be assigned',
      photoUrl: d.photoPath ?? Seed.avatar(d.displayName, type),
      nativePlace: d.nativePlace.trim(),
      language: d.language,
      allergies: d.allergies.trim().isEmpty
          ? const []
          : d.allergies.split(',').map((a) => a.trim()).toList(),
      conditions: [
        for (final (i, c) in d.conditions.indexed)
          MedicalCondition(
            id: 'MC-NEW-$i',
            name: c,
            severity: ConditionSeverity.moderate,
            since: now,
            notes: 'Noted on admission — pending doctor review',
          ),
      ],
      approvedVisitors: hasContact
          ? [
              ApprovedVisitor(
                id: 'AV-NEW-0',
                name: d.contactName.trim(),
                relation: d.contactRelation.trim().isEmpty
                    ? 'Contact'
                    : d.contactRelation.trim(),
                phoneLast4: d.contactPhone.length >= 4
                    ? d.contactPhone.substring(d.contactPhone.length - 4)
                    : '----',
                idProof: IdProof.none,
                approvedOn: now,
                isGuardian: true,
              ),
            ]
          : const [],
      legal: type == CareType.children
          ? LegalInfo(
              authority: by.isEmpty ? 'Child Welfare Committee, Kollam' : by,
              caseNumber: d.reference.trim(),
              status: 'Admitted on CWC order',
              nextHearing: now.add(const Duration(days: 14)),
            )
          : null,
      attachments: List.of(d.attachments),
      belongings: belongings,
      timeline: [
        if (d.attachments.isNotEmpty)
          ActivityItem(
            kind: ActivityKind.note,
            title: '${d.attachments.length} file${d.attachments.length == 1 ? '' : 's'} added',
            detail: d.attachments.map((a) => a.category).toSet().join(', '),
            at: now,
          ),
        if (d.medicines.trim().isNotEmpty)
          ActivityItem(
            kind: ActivityKind.medication,
            title: 'Medicines on arrival',
            detail: d.medicines.trim(),
            at: now,
          ),
        ActivityItem(
          kind: ActivityKind.admission,
          title: 'Admitted · ${d.condition!.label}',
          detail: [
            'Brought by ${src.label}${by.isEmpty ? '' : ' · $by'}',
            if (d.reference.trim().isNotEmpty) 'Ref ${d.reference.trim()}',
            if (d.reasons.isNotEmpty) d.reasons.join(', '),
            'Approved by ${d.approvedBy}',
          ].join(' · '),
          at: d.arrivedAt,
        ),
      ],
    );
    final steps = _nextSteps();
    Resident saved;
    String? warning;
    try {
      saved = await _app.admit(resident);
    } on PartialSave catch (e) {
      saved = e.resident;
      warning = e.message;
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showToast('$e', title: 'Couldn’t admit', tone: ToastTone.error);
      return;
    }
    if (!mounted) return;
    _app.saveDraft(null);
    HapticFeedback.mediumImpact();
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) =>
          AdmissionSuccessScreen(resident: saved, nextSteps: steps),
    ));
    if (warning != null) {
      showToast(warning, title: 'Admitted — one thing to redo',
          tone: ToastTone.warning);
    }
  }

  Future<void> _close() async {
    if (d.isEmpty) {
      _app.saveDraft(null);
      Navigator.of(context).pop();
      return;
    }
    final choice = await showLeaveSheet(context);
    if (!mounted || choice == null || choice == LeaveChoice.stay) return;
    _app.saveDraft(choice == LeaveChoice.save ? d : null);
    Navigator.of(context).pop();
    if (choice == LeaveChoice.save) {
      showToast('Continue any time from New admission.',
          title: 'Draft saved', tone: ToastTone.info);
    }
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final last = d.step == _titles.length - 1;
    final typing = context.keyboardOpen;
    final steps = [
      _stepArrival,
      _stepPerson,
      _stepHealth,
      _stepDocuments,
      _stepConfirm,
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        d.step > 0 ? _back() : _close();
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Close',
                      onPressed: _close,
                      icon: const Icon(Icons.close_rounded),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                        child: Text(
                            typing
                                ? 'New admission · ${_labels[d.step]}'
                                : 'New admission',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium)),
                    Text('${d.step + 1} of ${_titles.length}',
                        style: text.bodySmall),
                    // While typing the bottom bar is folded away; Done
                    // closes the keyboard and brings it back.
                    if (typing) ...[
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        key: const ValueKey('admission-done-typing'),
                        onPressed: () => closeKeyboard(context),
                        child: const Text('Done'),
                      ),
                    ],
                  ],
                ),
              ),
              HideWhileTyping(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter, 8, AppSpacing.gutter, 10),
                  child: StepBar(step: d.step, labels: _labels),
                ),
              ),
              const Divider(height: 1, color: AppColors.hairline),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _titles.length,
                  itemBuilder: (context, i) => ListView(
                    padding: EdgeInsets.fromLTRB(AppSpacing.gutter,
                        typing ? AppSpacing.sm : AppSpacing.lg,
                        AppSpacing.gutter, AppSpacing.xxl),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(_titles[i], style: text.headlineSmall),
                      ),
                      const SizedBox(height: 4),
                      Text(_hints[i], style: text.bodyMedium),
                      const SizedBox(height: AppSpacing.xs),
                      ...steps[i](context),
                    ],
                  ),
                ),
              ),
              HideWhileTyping(
                child: FlowBottomBar(
                showBack: d.step > 0,
                primaryLabel: _submitting
                    ? 'Admitting…'
                    : last
                        ? 'Admit resident'
                        : 'Continue to ${_labels[d.step + 1].toLowerCase()}',
                onBack: _back,
                onPrimary: _submitting ? () {} : _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------- Step 1 Arrival

  List<Widget> _stepArrival(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const subtitles = {
      CareType.elders: 'Senior citizen',
      CareType.palliative: 'Bedridden or end-of-life',
      CareType.children: 'Under 18 · via CWC',
      CareType.specialNeeds: 'Differently abled',
      CareType.women: 'Woman in need',
      CareType.recovery: 'Alcohol or drug recovery',
    };
    final src = d.source;
    final child = d.careType == CareType.children;
    return [
      const StepSection('Care needed'),
      if (_has('care')) const ErrorNote('Choose the type of care.'),
      LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - AppSpacing.sm) / 2;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final t in subtitles.keys)
              SizedBox(
                width: w,
                child: _CareTile(
                  type: t,
                  subtitle: subtitles[t]!,
                  selected: d.careType == t,
                  onTap: () => _set(() {
                    d.careType = t;
                    d.clearBed();
                    // Children always come through the CWC.
                    if (t == CareType.children) d.source = ArrivalSource.cwc;
                    if (t == CareType.recovery) d.reasons.add('Addiction');
                  }),
                ),
              ),
          ],
        );
      }),
      const StepSection('Brought by'),
      ChoiceWrap<ArrivalSource>(
        options: [
          for (final s in ArrivalSource.values)
            ChoiceOption(s, s.label, icon: s.icon),
        ],
        selected: {?src},
        onChanged: (s) => _set(() => d.source = s.first),
      ),
      if (_has('source')) const ErrorNote('Choose who brought them.'),
      if (src?.personLabel != null) ...[
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: src!.personLabel!,
          hint: src.personHint,
          controller: _ctl('by', d.broughtBy),
          textCapitalization: TextCapitalization.words,
          onChanged: (v) => d.broughtBy = v,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Their phone',
                hint: 'Optional',
                controller: _ctl('byPhone', d.broughtByPhone),
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (v) => d.broughtByPhone = v,
              ),
            ),
            if (src.referenceLabel != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  label: src.referenceLabel!,
                  required: child,
                  hint: child ? 'CWC/KLM/2026/…' : 'Optional',
                  controller: _ctl('ref', d.reference),
                  textCapitalization: TextCapitalization.characters,
                  error: _has('reference') ? 'Needed for a child' : null,
                  onChanged: (v) => d.reference = v,
                ),
              ),
            ],
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      _ArrivedAtRow(
        at: d.arrivedAt,
        onChanged: (v) => _set(() => d.arrivedAt = v),
      ),
      const StepSection('Why are they coming?', hint: 'Choose all that apply'),
      ChoiceWrap<String>(
        multi: true,
        options: const [
          ChoiceOption('Found on the street', 'Found on the street'),
          ChoiceOption('Abandoned', 'Abandoned'),
          ChoiceOption('No one to care', 'No one to care'),
          ChoiceOption('Bedridden / ill', 'Bedridden / ill'),
          ChoiceOption('Mental illness', 'Mental illness'),
          ChoiceOption('Disability', 'Disability'),
          ChoiceOption('Addiction', 'Addiction'),
          ChoiceOption('Violence at home', 'Violence at home'),
          ChoiceOption('Orphaned', 'Orphaned'),
        ],
        selected: d.reasons,
        onChanged: (s) => _set(() => d.reasons = s),
      ),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        label: 'What happened?',
        hint: 'Where and how they were found, what they said…',
        controller: _ctl('notes', d.notes),
        maxLines: 3,
        onChanged: (v) => d.notes = v,
      ),
      if (child) ...[
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 16, color: AppColors.goldDeep),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  'A child’s identity is protected — only first name and initial are shown in the app.',
                  style: text.bodySmall),
            ),
          ],
        ),
      ],
    ];
  }

  // ------------------------------------------------------- Step 2 Person

  Future<void> _pickPhoto() async {
    final files = await pickAttachments(
      context,
      category: 'Identification photo',
      title: 'Identification photo',
      sources: const {AttachSource.camera, AttachSource.gallery},
    );
    if (files.isEmpty) return;
    _set(() => d.photoPath = files.first.path);
  }

  List<Widget> _stepPerson(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return [
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          Semantics(
            button: true,
            label: d.photoPath == null
                ? 'Add identification photo'
                : 'Change identification photo',
            child: GestureDetector(
              onTap: _pickPhoto,
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.gold, width: 2),
                  image: d.photoPath == null
                      ? null
                      : DecorationImage(
                          image: ResizeImage(FileImage(File(d.photoPath!)),
                              width: 300),
                          fit: BoxFit.cover),
                ),
                child: d.photoPath == null
                    ? const Icon(Icons.add_a_photo_outlined,
                        size: 30, color: AppColors.forest)
                    : null,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.photoPath == null ? 'Add a photo' : 'Photo added',
                    style: text.titleSmall),
                const SizedBox(height: 2),
                Text(
                    'Helps staff and police identify them. Kept private to Gandhibhavan.',
                    style: text.bodySmall?.copyWith(fontSize: 12.5)),
                if (d.photoPath != null)
                  TextButton(
                    onPressed: () => _set(() => d.photoPath = null),
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        foregroundColor: AppColors.attention),
                    child: const Text('Remove photo'),
                  ),
              ],
            ),
          ),
        ],
      ),
      const StepSection('Name'),
      SwitchRow(
        title: 'Name not known',
        subtitle: 'Registered as unidentified — update when known.',
        value: d.nameUnknown,
        onChanged: (v) => _set(() => d.nameUnknown = v),
      ),
      if (!d.nameUnknown) ...[
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Full name',
          required: true,
          hint: 'As they or the referrer say it',
          controller: _ctl('name', d.fullName),
          textCapitalization: TextCapitalization.words,
          error: _has('name') ? 'Enter the name, or switch on “Name not known”' : null,
          onChanged: (v) => d.fullName = v,
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      const FieldLabel('Gender', required: true),
      const SizedBox(height: AppSpacing.xs),
      ChoiceWrap<String>(
        options: const [
          ChoiceOption('Female', 'Female'),
          ChoiceOption('Male', 'Male'),
          ChoiceOption('Other', 'Other'),
        ],
        selected: {?d.gender},
        onChanged: (s) => _set(() {
          d.gender = s.first;
          d.clearBed(); // beds differ by gender
        }),
      ),
      if (_has('gender')) const ErrorNote('Choose a gender.'),
      const SizedBox(height: AppSpacing.md),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: AppTextField(
              label: 'Age',
              required: true,
              hint: 'Years',
              controller: _ctl('age', d.age),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              onChanged: (v) => _set(() => d.age = v),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 30),
              child: _CheckRow(
                label: 'This is a guess',
                value: d.ageApproximate,
                onChanged: (v) => _set(() => d.ageApproximate = v),
              ),
            ),
          ),
        ],
      ),
      if (_has('age')) const ErrorNote('Enter the age — a guess is fine.'),
      if (_has('childAge'))
        const ErrorNote('Children’s care is for under 18. Check the age or care type.'),
      if (_has('adultAge'))
        const ErrorNote('Under 18 must be admitted as a child, through the CWC.'),
      const StepSection('Where they are from'),
      const FieldLabel('Language they speak'),
      const SizedBox(height: AppSpacing.xs),
      ChoiceWrap<String>(
        options: const [
          ChoiceOption('Malayalam', 'Malayalam'),
          ChoiceOption('Tamil', 'Tamil'),
          ChoiceOption('Hindi', 'Hindi'),
          ChoiceOption('Bengali', 'Bengali'),
          ChoiceOption('English', 'English'),
          ChoiceOption('Can’t speak', 'Can’t speak'),
          ChoiceOption('Other', 'Other'),
        ],
        selected: {d.language},
        onChanged: (s) => _set(() => d.language = s.first),
      ),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        label: 'Native place',
        hint: 'Village, district or state — if known',
        controller: _ctl('native', d.nativePlace),
        textCapitalization: TextCapitalization.words,
        onChanged: (v) => d.nativePlace = v,
      ),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        label: 'Identification marks',
        hint: 'e.g. mole on right cheek, scar on left hand',
        controller: _ctl('marks', d.marks),
        onChanged: (v) => d.marks = v,
      ),
    ];
  }

  // ------------------------------------------------------- Step 3 Health

  List<Widget> _stepHealth(BuildContext context) => [
        const StepSection('How are they right now?'),
        for (final c in ArrivalCondition.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _ConditionOption(
              condition: c,
              selected: d.condition == c,
              onTap: () => _set(() => d.condition = c),
            ),
          ),
        if (_has('condition')) const ErrorNote('Choose how they are now.'),
        if (d.condition == ArrivalCondition.hospitalNow)
          const _Callout(
            icon: Icons.emergency_outlined,
            color: AppColors.attention,
            background: AppColors.attentionSoft,
            text:
                'Call the duty nurse and arrange the ambulance first. You can finish this admission afterwards — they will be marked “In hospital”.',
          ),
        const StepSection('Mobility'),
        ChoiceWrap<Mobility>(
          options: [
            for (final m in Mobility.values)
              ChoiceOption(m, m.label, icon: m.icon),
          ],
          selected: {?d.mobility},
          onChanged: (s) => _set(() => d.mobility = s.first),
        ),
        if (_has('mobility')) const ErrorNote('Choose mobility.'),
        const StepSection('Known conditions', hint: 'Only what you know or see'),
        ChoiceWrap<String>(
          multi: true,
          options: const [
            ChoiceOption('Diabetes', 'Diabetes'),
            ChoiceOption('Hypertension', 'High BP'),
            ChoiceOption('Dementia', 'Dementia'),
            ChoiceOption('Mental illness', 'Mental illness'),
            ChoiceOption('Epilepsy', 'Epilepsy'),
            ChoiceOption('Wounds / bedsores', 'Wounds / bedsores'),
            ChoiceOption('TB', 'TB'),
            ChoiceOption('Hearing / vision loss', 'Hearing / vision loss'),
          ],
          selected: d.conditions,
          onChanged: (s) => _set(() => d.conditions = s),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Allergies',
          hint: 'Leave empty if none known',
          helper: 'Medicines or foods that cause a reaction, separated by commas. Shown in red wherever medicines are given.',
          controller: _ctl('allergy', d.allergies),
          onChanged: (v) => d.allergies = v,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Medicines they are taking',
          hint: 'Name and dose, if known',
          helper: 'A quick note for now. After admission, add each one with its times on the Health tab so it shows in the rounds. Photograph the prescription in the next step.',
          controller: _ctl('meds', d.medicines),
          maxLines: 2,
          onChanged: (v) => d.medicines = v,
        ),
        const StepSection('Food'),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('Regular', 'Regular'),
            ChoiceOption('Soft', 'Soft'),
            ChoiceOption('Liquid', 'Liquid'),
            ChoiceOption('Diabetic', 'Diabetic'),
            ChoiceOption('Vegetarian', 'Vegetarian'),
          ],
          selected: {d.diet},
          onChanged: (s) => _set(() => d.diet = s.first),
        ),
        const StepSection('Blood group'),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final g in const ['Unknown', 'A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(g),
                    selected: d.bloodGroup == g,
                    showCheckmark: false,
                    onSelected: (_) => _set(() => d.bloodGroup = g),
                    selectedColor: AppColors.forest,
                    labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: d.bloodGroup == g
                            ? AppColors.ivory
                            : AppColors.charcoal),
                    backgroundColor: AppColors.surface,
                    side: BorderSide(
                        color: d.bloodGroup == g
                            ? AppColors.forest
                            : AppColors.hairline),
                    shape: const StadiumBorder(),
                  ),
                ),
            ],
          ),
        ),
      ];

  // ---------------------------------------------- Step 4 Documents & items

  Future<void> _addTo(String category,
      {Set<AttachSource> sources = const {
        AttachSource.camera,
        AttachSource.gallery,
        AttachSource.file,
      }}) async {
    final files =
        await pickAttachments(context, category: category, sources: sources);
    if (files.isEmpty) return;
    _set(() => d.attachments.addAll(files));
  }

  void _remove(Attachment a) => _set(() => d.attachments.remove(a));

  void _addBelonging() {
    final v = _belongingCtl.text.trim();
    if (v.isEmpty) return;
    _set(() {
      d.belongings.add(v);
      _belongingCtl.clear();
    });
  }

  List<Widget> _stepDocuments(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final slots = d.docSlots;
    final media = d.filesFor(AdmissionDraft.mediaCategory);
    final done = slots.where((s) => d.filesFor(s.category).isNotEmpty).length;
    return [
      StepSection('Papers',
          hint: '$done of ${slots.length} added · tap a row to add'),
      for (final s in slots)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: _DocSlotCard(
            slot: s,
            files: d.filesFor(s.category),
            onAdd: () => _addTo(s.category),
            onOpen: (a) => openAttachment(context, a),
            onRemove: _remove,
            footer: s.category == 'ID proof' &&
                    d.filesFor('ID proof').isNotEmpty
                ? _idProofFields()
                : null,
          ),
        ),
      const StepSection('Photos & videos',
          hint: 'Condition on arrival, injuries, belongings'),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final a in media)
            AttachmentThumb(
              attachment: a,
              size: 84,
              onTap: () => openAttachment(context, a),
              onRemove: () => _remove(a),
            ),
          _AddTile(
            onTap: () => _addTo(AdmissionDraft.mediaCategory, sources: const {
              AttachSource.camera,
              AttachSource.video,
              AttachSource.gallery,
            }),
          ),
        ],
      ),
      const StepSection('Belongings',
          hint: 'Count with a witness. Kept in the property register.'),
      SwitchRow(
        title: 'No belongings',
        value: d.noBelongings,
        onChanged: (v) => _set(() => d.noBelongings = v),
      ),
      if (!d.noBelongings) ...[
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _belongingCtl,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _addBelonging(),
                decoration: InputDecoration(
                  hintText: 'Add an item — e.g. 1 bag, mobile phone',
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 15),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: const BorderSide(color: AppColors.hairline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filled(
              tooltip: 'Add item',
              onPressed: _addBelonging,
              style: IconButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.ivory,
                  minimumSize: const Size(52, 52)),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        if (d.belongings.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in d.belongings)
                InputChip(
                  label: Text(b),
                  onDeleted: () => _set(() => d.belongings.remove(b)),
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.hairline),
                  shape: const StadiumBorder(),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: 180,
          child: AppTextField(
            label: 'Cash handed over',
            hint: '0',
            prefixIcon: Icons.currency_rupee_rounded,
            controller: _ctl('cash', d.cash),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(7),
            ],
            onChanged: (v) => d.cash = v,
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                'Missing papers won’t stop the admission — they become follow-up tasks.',
                style: text.bodySmall),
          ),
        ],
      ),
    ];
  }

  Widget _idProofFields() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChoiceWrap<String>(
              options: const [
                ChoiceOption('Aadhaar', 'Aadhaar'),
                ChoiceOption('Voter ID', 'Voter ID'),
                ChoiceOption('Ration card', 'Ration card'),
                ChoiceOption('Other', 'Other'),
              ],
              selected: {d.idType},
              onChanged: (s) => _set(() => d.idType = s.first),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: 200,
              child: AppTextField(
                label: 'Last 4 digits',
                helper: 'Only the last 4 are stored.',
                prefixIcon: Icons.lock_outline_rounded,
                controller: _ctl('id4', d.idLast4),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                onChanged: (v) => d.idLast4 = v,
              ),
            ),
          ],
        ),
      );

  // ------------------------------------------------------ Step 5 Confirm

  List<Widget> _stepConfirm(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final missing = d.missingRequired;
    final age = d.age.isEmpty ? '—' : '${d.ageApproximate ? '~' : ''}${d.age} yrs';
    final cash = int.tryParse(d.cash) ?? 0;
    final itemCount = d.belongings.length + (cash > 0 ? 1 : 0);
    return [
      const StepSection('Family or contact'),
      ChoiceWrap<bool>(
        options: const [
          ChoiceOption(true, 'Has family / contact',
              icon: Icons.family_restroom_outlined),
          ChoiceOption(false, 'No known family',
              icon: Icons.person_off_outlined),
        ],
        selected: {?d.hasFamily},
        onChanged: (s) => _set(() {
          d.hasFamily = s.first;
          // If family brought them, start from what we already know.
          if (s.first &&
              d.source == ArrivalSource.family &&
              d.contactName.isEmpty) {
            d.contactName = d.broughtBy;
            d.contactPhone = d.broughtByPhone;
            _ctl('cname', '').text = d.contactName;
            _ctl('cphone', '').text = d.contactPhone;
          }
        }),
      ),
      if (_has('family')) const ErrorNote('Choose one.'),
      if (d.hasFamily == true) ...[
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Name',
          required: true,
          controller: _ctl('cname', d.contactName),
          textCapitalization: TextCapitalization.words,
          error: _has('contact') ? 'Enter the contact’s name' : null,
          onChanged: (v) => d.contactName = v,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Relation',
                hint: 'Son, niece…',
                controller: _ctl('crel', d.contactRelation),
                textCapitalization: TextCapitalization.words,
                onChanged: (v) => d.contactRelation = v,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppTextField(
                label: 'Phone',
                controller: _ctl('cphone', d.contactPhone),
                keyboardType: TextInputType.phone,
                error: _has('phone') ? '10 digits' : null,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (v) => d.contactPhone = v,
              ),
            ),
          ],
        ),
        if (d.careType == CareType.children) ...[
          const SizedBox(height: AppSpacing.xs),
          Text('They become the child’s first approved visitor.',
              style: text.bodySmall),
        ],
      ],
      StepSection('Bed',
          hint: d.gender == null ? null : 'Free beds, best match first'),
      if (d.careType == null || d.gender == null)
        const SoftNote('Choose care type and gender first.')
      else ...[
        RoomChooser(
          board: AppScope.of(context).beds,
          gender: d.gender,
          careType: d.careType,
          roomId: d.roomId,
          bed: d.bedNo,
          onPick: (u, b) => _set(() {
            d.roomId = u.room.id;
            d.bedNo = b;
            d.bed = u.room.bedLabel(b);
            d.bedLater = false;
          }),
        ),
        const SizedBox(height: AppSpacing.xs),
        _BedCard(
          key: const ValueKey('bed-later'),
          bed: const BedOption('Decide the bed later',
              'They’ll wait under “No bed yet” in Rooms & beds'),
          selected: d.bedLater,
          icon: Icons.schedule_rounded,
          onTap: () => _set(() {
            d.roomId = null;
            d.bedNo = null;
            d.bedLater = true;
            d.bed = 'No bed yet';
          }),
        ),
      ],
      if (_has('bed'))
        const ErrorNote('Choose a bed, or “Decide the bed later”.'),
      const StepSection('Summary', hint: 'Tap a row to change it'),
      Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          children: [
            InkWell(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
              onTap: () => _goTo(1),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.cream,
                      backgroundImage: d.photoPath == null
                          ? null
                          : ResizeImage(FileImage(File(d.photoPath!)),
                              width: 200),
                      child: d.photoPath == null
                          ? const Icon(Icons.person_outline_rounded,
                              color: AppColors.muted)
                          : null,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.displayName,
                              style: text.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                              '$age · ${d.gender ?? '—'} · ${d.careType?.singular ?? '—'}',
                              style: text.bodySmall),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_outlined,
                        size: 16, color: AppColors.muted),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.hairline),
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: 4),
              child: Column(
                children: [
                  ReviewRow(
                    'Arrival',
                    [
                      d.source?.label ?? '—',
                      if (d.broughtBy.trim().isNotEmpty) d.broughtBy.trim(),
                      if (d.reference.trim().isNotEmpty) d.reference.trim(),
                      Formatters.relativeDay(d.arrivedAt),
                    ].join(' · '),
                    onTap: () => _goTo(0),
                  ),
                  ReviewRow(
                    'Health',
                    [
                      d.condition?.label ?? '—',
                      d.mobility?.label ?? '—',
                      if (d.allergies.trim().isNotEmpty)
                        'Allergy: ${d.allergies.trim()}',
                    ].join(' · '),
                    onTap: () => _goTo(2),
                  ),
                  ReviewRow(
                    'Files',
                    d.attachments.isEmpty
                        ? 'None yet'
                        : '${d.attachments.length} added',
                    onTap: () => _goTo(3),
                  ),
                  ReviewRow(
                    'Belongings',
                    d.noBelongings
                        ? 'None'
                        : itemCount == 0
                            ? 'Not recorded'
                            : '$itemCount item${itemCount == 1 ? '' : 's'}${cash > 0 ? ' incl. ${Formatters.inr(cash)}' : ''}',
                    onTap: () => _goTo(3),
                    last: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (missing.isNotEmpty || d.photoPath == null) ...[
        const SizedBox(height: AppSpacing.sm),
        _Callout(
          icon: Icons.assignment_late_outlined,
          color: AppColors.warning,
          background: AppColors.warningSoft,
          text: 'To collect later: ${[
            for (final m in missing) m.category,
            if (d.photoPath == null) 'photo',
          ].join(', ')}. These will be added as follow-up tasks.',
        ),
      ],
      const StepSection('Approved by', hint: 'Who allowed this admission?'),
      ChoiceWrap<String>(
        options: const [
          ChoiceOption('Superintendent', 'Superintendent'),
          ChoiceOption('Medical officer', 'Medical officer'),
          ChoiceOption('Duty in-charge', 'Duty in-charge'),
        ],
        selected: {?d.approvedBy},
        onChanged: (s) => _set(() => d.approvedBy = s.first),
      ),
      if (_has('approved'))
        const ErrorNote('Choose who approved this admission.'),
    ];
  }
}

// ------------------------------------------------------------ Small parts

class _ArrivedAtRow extends StatelessWidget {
  const _ArrivedAtRow({required this.at, required this.onChanged});

  final DateTime at;
  final ValueChanged<DateTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: at,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now(),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(at));
    if (time == null) return;
    onChanged(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => _pick(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            children: [
              const Icon(Icons.schedule_rounded,
                  size: 20, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Arrived', style: text.bodySmall),
                    Text(
                        '${Formatters.relativeDay(at)}, ${Formatters.time(at)}',
                        style: text.titleSmall),
                  ],
                ),
              ),
              Text('Change',
                  style: text.labelLarge?.copyWith(color: AppColors.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact care-type choice — two per row, icon + two lines.
class _CareTile extends StatelessWidget {
  const _CareTile({
    required this.type,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final CareType type;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      label: '${type.singular}, $subtitle',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.forest : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                  color: selected ? AppColors.forest : AppColors.hairline),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.ivory.withValues(alpha: 0.14)
                        : type.tint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(type.icon,
                      size: 19, color: selected ? AppColors.sun : type.accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(type.singular,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: selected
                                  ? AppColors.ivory
                                  : AppColors.charcoal)),
                      const SizedBox(height: 1),
                      Text(subtitle,
                          maxLines: 2,
                          style: text.bodySmall?.copyWith(
                              fontSize: 11.5,
                              height: 1.25,
                              color: selected
                                  ? AppColors.ivory.withValues(alpha: 0.8)
                                  : AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow(
      {required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              activeColor: AppColors.forest,
            ),
            Flexible(
                child: Text(label,
                    style: Theme.of(context).textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}

class _ConditionOption extends StatelessWidget {
  const _ConditionOption(
      {required this.condition, required this.selected, required this.onTap});

  final ArrivalCondition condition;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = condition;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.background : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                  color: selected ? c.color : AppColors.hairline,
                  width: selected ? 1.6 : 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: selected ? AppColors.surface : c.background,
                      shape: BoxShape.circle),
                  child: Icon(c.icon, size: 21, color: c.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.label,
                          style: text.titleSmall?.copyWith(
                              color: selected ? c.color : AppColors.charcoal,
                              fontWeight: FontWeight.w700)),
                      Text(c.hint,
                          style: text.bodySmall?.copyWith(fontSize: 12.5)),
                    ],
                  ),
                ),
                Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: selected ? c.color : AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({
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
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.charcoal, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class SoftNote extends StatelessWidget {
  const SoftNote(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Text(message,
      style: Theme.of(context).textTheme.bodySmall);
}

/// One requested document: status, files already added and an add button.
class _DocSlotCard extends StatelessWidget {
  const _DocSlotCard({
    required this.slot,
    required this.files,
    required this.onAdd,
    required this.onOpen,
    required this.onRemove,
    this.footer,
  });

  final DocSlot slot;
  final List<Attachment> files;
  final VoidCallback onAdd;
  final ValueChanged<Attachment> onOpen;
  final ValueChanged<Attachment> onRemove;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final done = files.isNotEmpty;
    // Only papers we still need get the strong button.
    final strong = slot.mandatory && !done;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
            color: done ? AppColors.success.withValues(alpha: 0.5) : AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              onTap: onAdd,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: done ? AppColors.successSoft : AppColors.cream,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                          done
                              ? Icons.check_rounded
                              : Icons.description_outlined,
                          size: 19,
                          color: done ? AppColors.success : AppColors.textSecondary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(slot.category,
                                    style: text.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700)),
                              ),
                              if (slot.mandatory && !done) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningSoft,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text('Needed',
                                      style: text.labelSmall?.copyWith(
                                          color: AppColors.warning,
                                          fontSize: 10.5,
                                          letterSpacing: 0.2)),
                                ),
                              ],
                            ],
                          ),
                          Text(
                              done
                                  ? '${files.length} file${files.length == 1 ? '' : 's'} · tap to add more'
                                  : slot.hint,
                              style: text.bodySmall?.copyWith(fontSize: 12.5)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: strong ? AppColors.forest : AppColors.cream,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded,
                              size: 16,
                              color: strong ? AppColors.ivory : AppColors.forest),
                          const SizedBox(width: 2),
                          Text('Add',
                              style: text.labelMedium?.copyWith(
                                  color: strong
                                      ? AppColors.ivory
                                      : AppColors.forest)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (done)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final a in files)
                    AttachmentThumb(
                      attachment: a,
                      size: 64,
                      onTap: () => onOpen(a),
                      onRemove: () => onRemove(a),
                    ),
                ],
              ),
            ),
          ?footer,
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add photo or video',
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.goldLight, width: 1.4),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_a_photo_outlined,
                    color: AppColors.goldDeep, size: 24),
                SizedBox(height: 4),
                Text('Add',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDeep)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BedCard extends StatelessWidget {
  const _BedCard(
      {super.key,
      required this.bed,
      required this.selected,
      required this.onTap,
      this.icon = Icons.bed_outlined});

  final BedOption bed;
  final bool selected;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.forest : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                  color: selected ? AppColors.forest : AppColors.hairline),
            ),
            child: Row(
              children: [
                Icon(icon,
                    color: selected ? AppColors.sun : AppColors.forest),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bed.label,
                          style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? AppColors.ivory
                                  : AppColors.charcoal)),
                      Text(bed.note,
                          style: text.bodySmall?.copyWith(
                              fontSize: 12.5,
                              color: selected
                                  ? AppColors.ivory.withValues(alpha: 0.8)
                                  : null)),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle_rounded, color: AppColors.sun),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
