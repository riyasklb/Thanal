import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/status_pill.dart';
import '../../data/care_repository.dart';
import '../../data/models.dart';
import '../home/presentation/widgets/recent_activity.dart';

/// One scrolling page per resident (instead of 11 desktop tabs).
/// Sections appear only when relevant to the resident's care type.
class ResidentProfileScreen extends StatefulWidget {
  const ResidentProfileScreen({super.key, required this.resident});

  final Resident resident;

  @override
  State<ResidentProfileScreen> createState() => _ResidentProfileScreenState();
}

class _ResidentProfileScreenState extends State<ResidentProfileScreen> {
  late final List<bool> _given =
      widget.resident.medications.map((m) => m.given).toList();
  bool _revealName = false;

  Resident get r => widget.resident;

  void _toggleDose(int i) {
    HapticFeedback.mediumImpact();
    setState(() => _given[i] = !_given[i]);
    final m = r.medications[i];
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(_given[i]
            ? '${m.name} ${m.dose} marked as given'
            : '${m.name} marked as not given'),
        duration: const Duration(seconds: 2),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final home = CareRepository.homeById(r.homeId);
    final sections = <Widget>[
      _Section(title: 'Care snapshot', child: _Snapshot(resident: r)),
      if (r.medications.isNotEmpty)
        _Section(
          title: 'Today’s medicines',
          trailing:
              '${_given.where((g) => g).length} of ${_given.length} given',
          child: _Medicines(
            meds: r.medications,
            given: _given,
            onToggle: _toggleDose,
          ),
        ),
      if (r.vitals != null && r.careType.tracksVitals)
        _Section(
          title: 'Latest vitals',
          trailing: 'Recorded ${Formatters.time(r.vitals!.takenAt)}',
          child: _VitalsPanel(vitals: r.vitals!),
        ),
      if (r.goals.isNotEmpty)
        _Section(
          title: r.careType.isMinor ? 'Individual care plan' : 'Care plan',
          trailing: 'Review due in 12 days',
          child: _CarePlan(goals: r.goals),
        ),
      if (r.legal != null)
        _Section(title: 'Legal & custody', child: _Legal(legal: r.legal!)),
      _Section(
          title: 'Family & contacts', child: _Contacts(contacts: r.contacts)),
      if (r.timeline.isNotEmpty)
        _Section(
          title: 'Timeline',
          padded: false,
          child: RecentActivity(items: r.timeline),
        ),
    ];

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.ivory,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            leading: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _CircleButton(
                icon: Icons.arrow_back_ios_new_rounded,
                label: 'Back',
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
            actions: [
              _CircleButton(
                icon: Icons.more_horiz_rounded,
                label: 'More options',
                onTap: () => showSoon(context, 'Edit profile'),
              ),
              const SizedBox(width: 12),
            ],
          ),
          SliverToBoxAdapter(child: _header(context, home)),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            sliver: SliverList.list(
              children: [
                for (var i = 0; i < sections.length; i++)
                  FadeSlideIn(
                    delay: Duration(milliseconds: 80 + 50 * i),
                    child: sections[i],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, CareHome home) {
    final text = Theme.of(context).textTheme;
    final c = r.careType;
    final name = c.isMinor && !_revealName ? r.displayName : r.fullName;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xs),
      child: Column(
        children: [
          Hero(
            tag: 'avatar-${r.id}',
            child: MonogramAvatar(
              name: r.fullName,
              size: 88,
              ring: true,
              background: c.tint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(name,
              style: text.headlineSmall?.copyWith(fontSize: 26),
              textAlign: TextAlign.center),
          if (c.isMinor) ...[
            const SizedBox(height: 6),
            Pressable(
              onTap: () => setState(() => _revealName = !_revealName),
              semanticLabel: _revealName
                  ? 'Hide full name'
                  : 'Identity protected. Show full name',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                        _revealName
                            ? Icons.lock_open_rounded
                            : Icons.lock_outline_rounded,
                        size: 14,
                        color: AppColors.goldDeep),
                    const SizedBox(width: 4),
                    Text(
                      _revealName ? 'Hide full name' : 'Identity protected',
                      style: text.labelMedium
                          ?.copyWith(color: AppColors.goldDeep),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              StatusPill(
                label: r.status.label,
                color: r.status.color,
                background: r.status.background,
              ),
              _Tag(icon: c.icon, label: c.singular, color: c.accent, tint: c.tint),
              _Tag(icon: Icons.tag_rounded, label: r.id),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '${r.age} yrs · ${r.gender} · ${r.room}',
            style: text.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            '${home.name} · with us ${Formatters.since(r.admittedOn)}',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Action(
                  icon: Icons.edit_note_rounded,
                  label: 'Note',
                  onTap: () => showSoon(context, 'Care note')),
              if (c.tracksVitals)
                _Action(
                    icon: Icons.monitor_heart_outlined,
                    label: 'Vitals',
                    onTap: () => showSoon(context, 'Record vitals'))
              else
                _Action(
                    icon: Icons.school_outlined,
                    label: 'Education',
                    onTap: () => showSoon(context, 'Education')),
              _Action(
                  icon: Icons.report_gmailerrorred_rounded,
                  label: 'Incident',
                  onTap: () => showSoon(context, 'Incident report')),
              _Action(
                  icon: Icons.folder_copy_outlined,
                  label: 'Documents',
                  onTap: () => showSoon(context, 'Documents')),
            ],
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Pieces

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.trailing,
    this.padded = true,
  });

  final String title;
  final String? trailing;
  final Widget child;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: AppSpacing.pagePadding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: text.titleLarge),
                  ),
                ),
                if (trailing != null) Text(trailing!, style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (padded)
            Padding(padding: AppSpacing.pagePadding, child: child)
          else
            child,
        ],
      ),
    );
  }
}

class _Snapshot extends StatelessWidget {
  const _Snapshot({required this.resident});

  final Resident resident;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (r.allergies.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.attentionSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 18, color: AppColors.attention),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Allergic to ${r.allergies.join(', ')}',
                      style: text.labelLarge
                          ?.copyWith(color: AppColors.attention),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Row(
            children: [
              Expanded(
                  child: _Fact(
                      icon: r.mobility.icon,
                      label: 'Mobility',
                      value: r.mobility.label)),
              Expanded(
                  child: _Fact(
                      icon: Icons.restaurant_outlined,
                      label: 'Diet',
                      value: r.diet)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                  child: _Fact(
                      icon: Icons.bloodtype_outlined,
                      label: 'Blood group',
                      value: r.bloodGroup)),
              Expanded(
                  child: _Fact(
                      icon: Icons.support_agent_outlined,
                      label: 'Case worker',
                      value: r.caseWorker)),
            ],
          ),
          if (r.conditions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final c in r.conditions)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(c, style: text.labelMedium),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.goldDeep),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.bodySmall),
              const SizedBox(height: 2),
              Text(value, style: text.labelLarge),
            ],
          ),
        ),
      ],
    );
  }
}

class _Medicines extends StatelessWidget {
  const _Medicines({
    required this.meds,
    required this.given,
    required this.onToggle,
  });

  final List<Medication> meds;
  final List<bool> given;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        children: [
          for (var i = 0; i < meds.length; i++) ...[
            if (i > 0) const Divider(indent: 76),
            Pressable(
              onTap: () => onToggle(i),
              pressedScale: 0.985,
              semanticLabel:
                  '${meds[i].name} ${meds[i].dose} at ${Formatters.timeOfDay(meds[i].time.hour, meds[i].time.minute)}, ${given[i] ? 'given' : 'not given yet'}. Toggle',
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 60,
                      child: Text(
                        Formatters.timeOfDay(
                            meds[i].time.hour, meds[i].time.minute),
                        style: text.labelLarge?.copyWith(fontSize: 13),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(meds[i].name, style: text.titleSmall),
                          Text(meds[i].dose, style: text.bodySmall),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: given[i] ? AppColors.primary : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: given[i] ? AppColors.primary : AppColors.muted,
                          width: 1.5,
                        ),
                      ),
                      child: given[i]
                          ? const Icon(Icons.check_rounded,
                              size: 18, color: AppColors.ivory)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VitalsPanel extends StatelessWidget {
  const _VitalsPanel({required this.vitals});

  final Vitals vitals;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Blood pressure', vitals.bloodPressure, Icons.favorite_border_rounded),
      ('Blood sugar', vitals.sugar, Icons.water_drop_outlined),
      ('Pulse', '${vitals.pulse} bpm', Icons.monitor_heart_outlined),
      ('SpO₂', '${vitals.spo2}%', Icons.air_rounded),
    ];
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - AppSpacing.sm) / 2;
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final (label, value, icon) in items)
            Container(
              width: w,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: AppColors.goldDeep),
                  const SizedBox(height: AppSpacing.xs),
                  Text(value, style: Theme.of(context).textTheme.titleLarge),
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
        ],
      );
    });
  }
}

class _CarePlan extends StatelessWidget {
  const _CarePlan({required this.goals});

  final List<CareGoal> goals;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        children: [
          for (var i = 0; i < goals.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: Text(goals[i].title, style: text.labelLarge)),
                Text('${(goals[i].progress * 100).round()}%',
                    style: text.labelMedium?.copyWith(
                      color: goals[i].progress >= 1
                          ? AppColors.success
                          : AppColors.textSecondary,
                    )),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: goals[i].progress),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  backgroundColor: AppColors.cream,
                  color: goals[i].progress >= 1
                      ? AppColors.success
                      : AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Legal extends StatelessWidget {
  const _Legal({required this.legal});

  final LegalInfo legal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final days = legal.nextHearing.difference(DateTime.now()).inDays + 1;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.forest,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  children: [
                    Text('$days',
                        style: text.titleLarge?.copyWith(
                            color: AppColors.gold, height: 1)),
                    Text(days == 1 ? 'day' : 'days',
                        style: text.bodySmall
                            ?.copyWith(color: AppColors.ivory, fontSize: 11)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Next hearing', style: text.bodySmall),
                    Text(
                      '${Formatters.relativeDay(legal.nextHearing)} · ${Formatters.time(legal.nextHearing)}',
                      style: text.titleSmall,
                    ),
                    Text(legal.status,
                        style: text.bodySmall
                            ?.copyWith(color: AppColors.goldDeep)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          _Fact(
              icon: Icons.account_balance_outlined,
              label: 'Authority',
              value: legal.authority),
          const SizedBox(height: AppSpacing.sm),
          _Fact(
              icon: Icons.numbers_rounded,
              label: 'Case number',
              value: legal.caseNumber),
          const SizedBox(height: AppSpacing.sm),
          _Fact(
              icon: Icons.shield_outlined,
              label: 'Guardian',
              value: legal.guardian ?? 'None assigned'),
        ],
      ),
    );
  }
}

class _Contacts extends StatelessWidget {
  const _Contacts({required this.contacts});

  final List<Contact> contacts;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (contacts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Text(
          'No family contacts on file. Add one so staff can reach them quickly.',
          style: text.bodyMedium,
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        children: [
          for (final c in contacts)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 12, AppSpacing.xs, 12),
              child: Row(
                children: [
                  MonogramAvatar(
                      name: c.name, size: 40, background: AppColors.cream),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name, style: text.titleSmall),
                        Text('${c.relation} · •••• ${c.phoneLast4}',
                            style: text.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Call ${c.name}',
                    onPressed: () => showSoon(context, 'Calling'),
                    icon: const IconBadge(
                      icon: Icons.call_outlined,
                      size: 40,
                      iconSize: 18,
                      background: AppColors.sage,
                      foreground: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.icon,
    required this.label,
    this.color = AppColors.textSecondary,
    this.tint = AppColors.cream,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: AppSpacing.minTouch,
        height: AppSpacing.minTouch,
        decoration: const BoxDecoration(
          color: AppColors.cream,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: AppColors.charcoal),
      ),
    );
  }
}
