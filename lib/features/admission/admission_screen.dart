import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/admission_draft.dart';
import '../../data/care_repository.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import 'admission_success_screen.dart';
import 'admission_widgets.dart';

/// New admission — five short, forgiving steps.
///
/// Designed for real intake at Gandhibhavan: people often arrive without
/// a known name, date of birth or ID, referred by police or the panchayat.
class AdmissionScreen extends StatefulWidget {
  const AdmissionScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(
          fullscreenDialog: true, builder: (_) => const AdmissionScreen()));

  @override
  State<AdmissionScreen> createState() => _AdmissionScreenState();
}

class _AdmissionScreenState extends State<AdmissionScreen> {
  late final AppState _app = AppScope.read(context);
  late final AdmissionDraft d = _app.admissionDraft ?? AdmissionDraft();
  late final PageController _pages = PageController(initialPage: d.step);
  final _controllers = <String, TextEditingController>{};
  bool _showErrors = false;

  static const _titles = [
    'Who are we welcoming?',
    'About the person',
    'How did they come to us?',
    'Health on arrival',
    'Family, bed & review',
  ];

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _pages.dispose();
    super.dispose();
  }

  /// Controllers keyed by field so values survive page rebuilds.
  TextEditingController _ctl(String key, String initial) =>
      _controllers.putIfAbsent(key, () => TextEditingController(text: initial));

  // ------------------------------------------------------------ Validation

  List<String> _errors(int step) {
    final e = <String>[];
    switch (step) {
      case 0:
        if (d.careType == null) e.add('care');
        if (d.homeId == null) e.add('home');
      case 1:
        if (!d.nameUnknown && d.fullName.trim().length < 2) e.add('name');
        if (d.gender == null) e.add('gender');
        final age = int.tryParse(d.age);
        if (age == null || age > 120) e.add('age');
      case 2:
        if (d.source == null) e.add('source');
        if (d.careType == CareType.children && d.reference.trim().isEmpty) {
          e.add('reference');
        }
        if (d.reasons.isEmpty) e.add('reasons');
      case 3:
        if (d.mobility == null) e.add('mobility');
      case 4:
        if (d.bed == null) e.add('bed');
        if (!d.approved) e.add('approved');
    }
    return e;
  }

  bool _has(String key) => _showErrors && _errors(d.step).contains(key);

  void _animateTo(int step) => _pages.animateToPage(step,
      duration: const Duration(milliseconds: 360), curve: Curves.easeOutCubic);

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _showErrors = false;
      d.step = step;
    });
    _animateTo(step);
  }

  void _next() {
    if (_errors(d.step).isNotEmpty) {
      HapticFeedback.heavyImpact();
      setState(() => _showErrors = true);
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

  void _submit() {
    final type = d.careType!;
    final resident = Resident(
      id: _app.nextResidentId(type),
      fullName: d.displayName,
      age: int.parse(d.age),
      gender: d.gender!,
      careType: type,
      homeId: d.homeId!,
      room: d.bed!,
      admittedOn: DateTime.now(),
      status: ResidentStatus.present,
      mobility: d.mobility!,
      bloodGroup: d.bloodGroup,
      diet: d.diet,
      caseWorker: 'To be assigned',
      allergies: d.allergies.trim().isEmpty
          ? const []
          : d.allergies.split(',').map((a) => a.trim()).toList(),
      conditions: d.conditions.toList(),
      contacts: d.noFamily || d.contactName.trim().isEmpty
          ? const []
          : [
              Contact(
                name: d.contactName.trim(),
                relation: d.contactRelation.trim().isEmpty
                    ? 'Contact'
                    : d.contactRelation.trim(),
                phoneLast4: d.contactPhone.length >= 4
                    ? d.contactPhone.substring(d.contactPhone.length - 4)
                    : '----',
              ),
            ],
      legal: type == CareType.children
          ? LegalInfo(
              authority: d.referredBy.trim().isEmpty
                  ? 'Child Welfare Committee, Kollam'
                  : d.referredBy.trim(),
              caseNumber: d.reference.trim(),
              status: 'Admitted on CWC order',
              nextHearing: DateTime.now().add(const Duration(days: 14)),
            )
          : null,
      timeline: [
        ActivityItem(
          kind: ActivityKind.admission,
          title: 'Admitted',
          detail: 'Referred by ${d.source}'
              '${d.referredBy.trim().isEmpty ? '' : ' · ${d.referredBy.trim()}'}',
          at: DateTime.now(),
        ),
      ],
    );
    final doctorReview = d.doctorReview;
    _app.admit(resident);
    HapticFeedback.mediumImpact();
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => AdmissionSuccessScreen(
        resident: resident,
        doctorReview: doctorReview,
      ),
    ));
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
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    if (choice == LeaveChoice.save) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Draft saved. Continue any time from New Admission.'),
      ));
    }
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final last = d.step == _titles.length - 1;
    final steps = [_stepWho, _stepPerson, _stepReferral, _stepHealth, _stepReview];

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
                        child: Text('New admission', style: text.titleMedium)),
                    Text('Step ${d.step + 1} of ${_titles.length}',
                        style: text.bodySmall),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, 8, AppSpacing.gutter, 0),
                child: StepBar(step: d.step, count: _titles.length),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _titles.length,
                  itemBuilder: (context, i) => ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                        AppSpacing.xl, AppSpacing.gutter, AppSpacing.xxl),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(_titles[i], style: text.headlineSmall),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ...steps[i](context),
                    ],
                  ),
                ),
              ),
              FlowBottomBar(
                showBack: d.step > 0,
                primaryLabel: last ? 'Admit resident' : 'Continue',
                onBack: _back,
                onPrimary: _next,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- Step 1

  List<Widget> _stepWho(BuildContext context) {
    final homes = d.careType == null
        ? <CareHome>[]
        : CareRepository.homes.where((h) => h.careType == d.careType).toList();
    const subtitles = {
      CareType.children: 'Below 18, via CWC',
      CareType.elders: 'Senior citizens',
      CareType.palliative: 'Bedridden, end-of-life',
      CareType.specialNeeds: 'Differently abled',
      CareType.recovery: 'De-addiction',
      CareType.women: 'Women in need',
    };
    return [
      if (_has('care')) const ErrorNote('Choose who is being admitted.'),
      LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - AppSpacing.sm) / 2;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final t in CareType.values)
              SizedBox(
                width: w,
                child: OptionCard(
                  title: t.singular,
                  subtitle: subtitles[t]!,
                  icon: t.icon,
                  tint: t.tint,
                  accent: t.accent,
                  selected: d.careType == t,
                  onTap: () => setState(() {
                    d.careType = t;
                    final matches = CareRepository.homes
                        .where((h) => h.careType == t)
                        .toList();
                    d.homeId = matches.length == 1 ? matches.first.id : null;
                    d.bed = null;
                    d.doctorReview = t != CareType.children &&
                        t != CareType.recovery;
                  }),
                ),
              ),
          ],
        );
      }),
      if (homes.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xl),
        const FieldLabel('Care home', required: true),
        const SizedBox(height: AppSpacing.xs),
        if (_has('home')) const ErrorNote('Choose a home.'),
        for (final h in homes) ...[
          HomeOption(
            home: h,
            selected: d.homeId == h.id,
            onTap: () => setState(() {
              d.homeId = h.id;
              d.bed = null;
            }),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    ];
  }

  // -------------------------------------------------------------- Step 2

  List<Widget> _stepPerson(BuildContext context) => [
        SwitchRow(
          title: 'Name not known',
          subtitle: 'Register as unidentified and update later.',
          value: d.nameUnknown,
          onChanged: (v) => setState(() => d.nameUnknown = v),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!d.nameUnknown) ...[
          AppTextField(
            label: 'Full name',
            required: true,
            controller: _ctl('name', d.fullName),
            textCapitalization: TextCapitalization.words,
            error: _has('name') ? 'Enter the person’s name' : null,
            onChanged: (v) => d.fullName = v,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Preferred name',
            hint: 'What they like to be called',
            controller: _ctl('pref', d.preferredName),
            textCapitalization: TextCapitalization.words,
            onChanged: (v) => d.preferredName = v,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const FieldLabel('Gender', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('Female', 'Female'),
            ChoiceOption('Male', 'Male'),
            ChoiceOption('Other', 'Other'),
          ],
          selected: {?d.gender},
          onChanged: (s) => setState(() => d.gender = s.first),
        ),
        if (_has('gender')) const ErrorNote('Choose a gender.'),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 116,
              child: AppTextField(
                label: 'Age',
                required: true,
                controller: _ctl('age', d.age),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                error: _has('age') ? 'Enter age' : null,
                onChanged: (v) => d.age = v,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Age is'),
                  const SizedBox(height: AppSpacing.xs),
                  ChoiceWrap<bool>(
                    options: const [
                      ChoiceOption(true, 'Approximate'),
                      ChoiceOption(false, 'Exact'),
                    ],
                    selected: {d.ageApproximate},
                    onChanged: (s) =>
                        setState(() => d.ageApproximate = s.first),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Native place',
          hint: 'Village, district or state',
          controller: _ctl('native', d.nativePlace),
          textCapitalization: TextCapitalization.words,
          onChanged: (v) => d.nativePlace = v,
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Language'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('Malayalam', 'Malayalam'),
            ChoiceOption('Tamil', 'Tamil'),
            ChoiceOption('Hindi', 'Hindi'),
            ChoiceOption('English', 'English'),
            ChoiceOption('Other', 'Other'),
          ],
          selected: {d.motherTongue},
          onChanged: (s) => setState(() => d.motherTongue = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('ID document'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('None', 'None'),
            ChoiceOption('Aadhaar', 'Aadhaar'),
            ChoiceOption('Voter ID', 'Voter ID'),
            ChoiceOption('Ration card', 'Ration card'),
          ],
          selected: {d.idDocument},
          onChanged: (s) => setState(() => d.idDocument = s.first),
        ),
        if (d.idDocument != 'None') ...[
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Last 4 digits',
            helper: 'Only the last 4 digits are stored, to protect privacy.',
            controller: _ctl('id4', d.idLast4),
            keyboardType: TextInputType.number,
            prefixIcon: Icons.lock_outline_rounded,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            onChanged: (v) => d.idLast4 = v,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Identification marks',
          hint: 'e.g. scar on left hand',
          controller: _ctl('marks', d.marks),
          onChanged: (v) => d.marks = v,
        ),
      ];

  // -------------------------------------------------------------- Step 3

  List<Widget> _stepReferral(BuildContext context) {
    final child = d.careType == CareType.children;
    return [
      const FieldLabel('Referred by', required: true),
      const SizedBox(height: AppSpacing.xs),
      ChoiceWrap<String>(
        options: const [
          ChoiceOption('Police', 'Police', icon: Icons.local_police_outlined),
          ChoiceOption('CWC', 'CWC', icon: Icons.gavel_rounded),
          ChoiceOption('Hospital', 'Hospital',
              icon: Icons.local_hospital_outlined),
          ChoiceOption('Panchayat', 'Panchayat',
              icon: Icons.account_balance_outlined),
          ChoiceOption('Family', 'Family', icon: Icons.family_restroom_outlined),
          ChoiceOption('Walk-in', 'Walk-in',
              icon: Icons.directions_walk_rounded),
          ChoiceOption('Another NGO', 'Another NGO',
              icon: Icons.handshake_outlined),
        ],
        selected: {?d.source},
        onChanged: (s) => setState(() => d.source = s.first),
      ),
      if (_has('source')) const ErrorNote('Choose who referred them.'),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        label: child ? 'Committee / officer' : 'Officer or organisation',
        hint: child
            ? 'Child Welfare Committee, Kollam'
            : 'e.g. SI, Pathanapuram Police Station',
        controller: _ctl('by', d.referredBy),
        textCapitalization: TextCapitalization.words,
        onChanged: (v) => d.referredBy = v,
      ),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        label: child ? 'CWC order number' : 'Reference / GD entry no.',
        required: child,
        hint: child ? 'CWC/KLM/2026/…' : 'Optional',
        controller: _ctl('ref', d.reference),
        textCapitalization: TextCapitalization.characters,
        error: _has('reference')
            ? 'A CWC order is required to admit a child'
            : null,
        onChanged: (v) => d.reference = v,
      ),
      const SizedBox(height: AppSpacing.md),
      const FieldLabel('Reason for admission', required: true),
      const SizedBox(height: AppSpacing.xs),
      ChoiceWrap<String>(
        multi: true,
        options: const [
          ChoiceOption('Destitute', 'Destitute'),
          ChoiceOption('Abandoned', 'Abandoned'),
          ChoiceOption('No caregiver', 'No caregiver'),
          ChoiceOption('Bedridden / ill', 'Bedridden / ill'),
          ChoiceOption('Disability', 'Disability'),
          ChoiceOption('Addiction', 'Addiction'),
          ChoiceOption('Domestic violence', 'Domestic violence'),
          ChoiceOption('Orphaned', 'Orphaned'),
        ],
        selected: d.reasons,
        onChanged: (s) => setState(() => d.reasons = s),
      ),
      if (_has('reasons')) const ErrorNote('Choose at least one reason.'),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        label: 'Circumstances',
        hint: 'Where and how they were found, who brought them…',
        controller: _ctl('notes', d.notes),
        maxLines: 4,
        onChanged: (v) => d.notes = v,
      ),
    ];
  }

  // -------------------------------------------------------------- Step 4

  List<Widget> _stepHealth(BuildContext context) => [
        const FieldLabel('Mobility', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<Mobility>(
          options: [
            for (final m in Mobility.values)
              ChoiceOption(m, m.label, icon: m.icon),
          ],
          selected: {?d.mobility},
          onChanged: (s) => setState(() => d.mobility = s.first),
        ),
        if (_has('mobility')) const ErrorNote('Choose mobility.'),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Known conditions'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          multi: true,
          options: const [
            ChoiceOption('Diabetes', 'Diabetes'),
            ChoiceOption('Hypertension', 'Hypertension'),
            ChoiceOption('Dementia', 'Dementia'),
            ChoiceOption('Mental illness', 'Mental illness'),
            ChoiceOption('Epilepsy', 'Epilepsy'),
            ChoiceOption('Wounds / bedsores', 'Wounds / bedsores'),
            ChoiceOption('Hearing / vision loss', 'Hearing / vision loss'),
          ],
          selected: d.conditions,
          onChanged: (s) => setState(() => d.conditions = s),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Allergies',
          hint: 'None known',
          helper: 'Separate with commas. Shown in red on their profile.',
          controller: _ctl('allergy', d.allergies),
          onChanged: (v) => d.allergies = v,
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Blood group'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('Unknown', 'Unknown'),
            ChoiceOption('A+', 'A+'),
            ChoiceOption('A−', 'A−'),
            ChoiceOption('B+', 'B+'),
            ChoiceOption('B−', 'B−'),
            ChoiceOption('O+', 'O+'),
            ChoiceOption('O−', 'O−'),
            ChoiceOption('AB+', 'AB+'),
            ChoiceOption('AB−', 'AB−'),
          ],
          selected: {d.bloodGroup},
          onChanged: (s) => setState(() => d.bloodGroup = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Diet'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('Regular', 'Regular'),
            ChoiceOption('Soft', 'Soft'),
            ChoiceOption('Liquid', 'Liquid'),
            ChoiceOption('Diabetic', 'Diabetic'),
            ChoiceOption('Vegetarian', 'Vegetarian'),
          ],
          selected: {d.diet},
          onChanged: (s) => setState(() => d.diet = s.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        SwitchRow(
          title: 'Doctor review within 24 hours',
          subtitle: 'Adds a task to the doctor’s next ward round.',
          value: d.doctorReview,
          onChanged: (v) => setState(() => d.doctorReview = v),
        ),
        const SizedBox(height: AppSpacing.xs),
        SwitchRow(
          title: 'Needs hospital referral',
          subtitle: 'Flags the duty nurse immediately.',
          value: d.hospitalReferral,
          onChanged: (v) => setState(() => d.hospitalReferral = v),
        ),
      ];

  // -------------------------------------------------------------- Step 5

  List<Widget> _stepReview(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final home = d.homeId == null ? null : CareRepository.homeById(d.homeId!);
    return [
      SwitchRow(
        title: 'No known family',
        value: d.noFamily,
        onChanged: (v) => setState(() => d.noFamily = v),
      ),
      if (!d.noFamily) ...[
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Contact name',
          controller: _ctl('cname', d.contactName),
          textCapitalization: TextCapitalization.words,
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
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (v) => d.contactPhone = v,
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.xl),
      const FieldLabel('Assign a bed', required: true),
      const SizedBox(height: AppSpacing.xs),
      ChoiceWrap<String>(
        options: [for (final b in bedsFor(home)) ChoiceOption(b, b)],
        selected: {?d.bed},
        onChanged: (s) => setState(() => d.bed = s.first),
      ),
      if (_has('bed')) const ErrorNote('Choose a bed.'),
      const SizedBox(height: AppSpacing.xl),
      Text('Review', style: text.titleLarge),
      const SizedBox(height: AppSpacing.sm),
      Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Column(
          children: [
            ReviewRow('Name', d.displayName.isEmpty ? '—' : d.displayName,
                onTap: () => _goTo(1)),
            ReviewRow(
                'Age · gender',
                '${d.age.isEmpty ? '—' : d.age}${d.ageApproximate ? ' (approx.)' : ''} · ${d.gender ?? '—'}',
                onTap: () => _goTo(1)),
            ReviewRow('Care',
                '${d.careType?.singular ?? '—'} · ${home?.shortName ?? '—'}',
                onTap: () => _goTo(0)),
            ReviewRow(
                'Referred by',
                '${d.source ?? '—'}${d.reasons.isEmpty ? '' : ' · ${d.reasons.join(', ')}'}',
                onTap: () => _goTo(2)),
            ReviewRow('Mobility · diet',
                '${d.mobility?.label ?? '—'} · ${d.diet}',
                onTap: () => _goTo(3), last: true),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      SwitchRow(
        title: 'Approved by the person in charge',
        subtitle: 'Required before admitting.',
        value: d.approved,
        onChanged: (v) => setState(() => d.approved = v),
      ),
      if (_has('approved'))
        const ErrorNote('Admission needs approval from the person in charge.'),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          const Icon(Icons.photo_camera_outlined,
              size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Photos can be added after admission, with consent.',
                style: text.bodySmall),
          ),
        ],
      ),
    ];
  }
}
