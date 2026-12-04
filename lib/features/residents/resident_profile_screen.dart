import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import 'sheets/health_sheets.dart';
import 'sheets/visitor_sheets.dart';
import '../shared/by_line.dart';
import 'tabs/health_tab.dart';
import 'tabs/overview_tab.dart';
import 'tabs/journey_tab.dart';
import '../care/care_sheets.dart';
import 'tabs/timeline_tab.dart';
import 'tabs/visitors_tab.dart';
import 'widgets/profile_parts.dart';
import 'widgets/resident_photo_viewer.dart';
import 'edit_resident_screen.dart';
import 'export/resident_export_sheet.dart';

/// Resident profile — live from the store, so every change made in a sheet
/// (vitals, visits, conditions, notes) appears instantly.
class ResidentProfileScreen extends StatefulWidget {
  const ResidentProfileScreen({
    super.key,
    required this.residentId,
    this.initialTab = 0,
    this.embedded = false,
  });

  final String residentId;
  final int initialTab;

  /// Shown inside the tablet Residents panel: no back button, no hero.
  final bool embedded;

  static Future<void> open(BuildContext context, String id, {int tab = 0}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ResidentProfileScreen(residentId: id, initialTab: tab),
      ));

  @override
  State<ResidentProfileScreen> createState() => _ResidentProfileScreenState();
}

class _ResidentProfileScreenState extends State<ResidentProfileScreen> {
  late String _tab = _full[widget.initialTab];
  bool _revealName = false;

  static const _full = ['Overview', 'Health', 'Visitors', 'Journey'];

  /// Front office sees who the resident is and their visitors — no health.
  static const _basic = ['About', 'Visitors'];

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    final r = store.byId(widget.residentId);
    if (r == null) {
      return const Scaffold(
        backgroundColor: AppColors.ivory,
        body: Center(child: CircularProgressIndicator(color: AppColors.forest)),
      );
    }
    final alertCount = store.alertsFor(r.id).length;
    final health = AppScope.of(context).auth.role.seesHealth;
    final tabs = health ? _full : _basic;
    final tab = tabs.contains(_tab) ? _tab : tabs.first;

    final body = switch (tab) {
      'Overview' => overviewTab(context, r),
      'About' => overviewTab(context, r, basic: true),
      'Health' => healthTab(context, r),
      'Visitors' => visitorsTab(context, r),
      _ => [...journeyTab(context, r), ...timelineTab(context, r)],
    };

    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: Column(
        children: [
          // Status-bar strip in the resident's tint; content scrolls below.
          if (!widget.embedded)
            Container(
                height: top, color: r.careType.tint.withValues(alpha: 0.9)),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _header(context, r)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _TabsDelegate(
              tabs: tabs,
              index: tabs.indexOf(tab),
              badges: {
                if (health) 0: alertCount,
                tabs.indexOf('Visitors'): r.activeVisit == null ? 0 : -1,
              },
              topInset: 0,
              onTap: (i) {
                HapticFeedback.selectionClick();
                setState(() => _tab = tabs[i]);
              },
            ),
          ),
          SliverList.list(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Column(
                  key: ValueKey(tab),
                  children: body,
                ),
              ),
              SizedBox(height: MediaQuery.paddingOf(context).bottom + 40),
            ],
          ),
        ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, Resident r) {
    final health = AppScope.of(context).auth.role.seesHealth;
    final text = Theme.of(context).textTheme;
    final c = r.careType;
    final name = r.isMinor && !_revealName ? r.displayName : r.fullName;
    final bday = r.daysToBirthday(DateTime.now());

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 4, AppSpacing.md, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.tint.withValues(alpha: 0.9), AppColors.ivory],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (widget.embedded)
                const SizedBox(width: 44, height: 44)
              else
                _CircleIcon(
                  icon: Icons.arrow_back_ios_new_rounded,
                  label: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              const Spacer(),
              if (health) ...[
                _CircleIcon(
                  key: const ValueKey('edit-resident'),
                  icon: Icons.edit_outlined,
                  label: 'Edit details',
                  onTap: () => openEditResident(context, r),
                ),
                const SizedBox(width: 8),
              ],
              if (health && !r.hasLeft) ...[
                _CircleIcon(
                  icon: Icons.edit_note_rounded,
                  label: 'Add care note',
                  onTap: () => showAddNoteSheet(context, r),
                ),
                const SizedBox(width: 8),
              ],
              if (health) ...[
                _CircleIcon(
                  key: const ValueKey('export-record'),
                  icon: Icons.picture_as_pdf_outlined,
                  label: 'Full record (PDF)',
                  onTap: () => showResidentExportSheet(context, r),
                ),
                const SizedBox(width: 8),
              ],
              if (health)
                _CircleIcon(
                  key: const ValueKey('care-actions'),
                  icon: Icons.more_horiz_rounded,
                  label: 'Care actions',
                  onTap: () => showResidentCareActions(context, r),
                ),
            ],
          ),
          // Tap the photo to see it full screen, like WhatsApp.
          Builder(
            builder: (avatar) => Semantics(
              button: true,
              label: 'View ${r.hasPhoto ? 'photo' : 'picture'} of $name',
              child: GestureDetector(
                key: const ValueKey('resident-photo'),
                onTap: () => openResidentPhoto(avatar, r, title: name),
                child: ResidentAvatar(
                    resident: r,
                    size: 96,
                    ring: true,
                    heroTag: widget.embedded ? null : 'avatar-${r.id}'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(name,
              textAlign: TextAlign.center,
              style: AppTypography.serif(26, height: 1.15)),
          if (r.isMinor)
            TextButton.icon(
              onPressed: () => setState(() => _revealName = !_revealName),
              icon: Icon(
                  _revealName ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                  size: 14),
              label: Text(_revealName ? 'Hide full name' : 'Identity protected'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.goldDeep,
                textStyle: text.labelMedium,
                visualDensity: VisualDensity.compact,
              ),
            )
          else
            const SizedBox(height: 4),
          Text(
            '${r.dobApproximate ? '~' : ''}${r.age} yrs · ${r.gender} · ${r.room}',
            style: text.bodyMedium?.copyWith(color: AppColors.charcoal),
          ),
          ByLine(r.admittedBy,
              verb: 'Admitted ${r.admittedOn.year == DateTime.now().year ? Formatters.shortDate(r.admittedOn) : Formatters.fullDate(r.admittedOn)} by',
              center: true),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag(
                  label: r.status.label,
                  color: r.status.color,
                  background: r.status.background),
              Tag(label: c.singular, icon: c.icon, color: c.accent, background: AppColors.surface),
              if (bday <= 7)
                Tag(
                  label: bday == 0 ? 'Birthday today' : 'Birthday in $bday d',
                  icon: Icons.cake_outlined,
                  color: AppColors.goldDeep,
                  background: AppColors.sand,
                ),
              if (r.activeVisit != null)
                Tag(
                  label: 'With ${r.activeVisit!.visitorName}',
                  icon: Icons.people_alt_outlined,
                  color: AppColors.forest,
                  background: AppColors.sage,
                ),
            ],
          ),
          if (r.hasLeft) ...[
            const SizedBox(height: 14),
            _LeftBanner(resident: r),
          ],
          const SizedBox(height: 16),
          if (!r.hasLeft)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _QuickAction(
                icon: r.activeVisit == null
                    ? Icons.login_rounded
                    : Icons.logout_rounded,
                label: r.activeVisit == null ? 'Visitor in' : 'Visitor out',
                onTap: r.activeVisit == null
                    ? () => showCheckInSheet(context, resident: r)
                    : () => showCheckOutSheet(context, r, r.activeVisit!),
              ),
              if (c.tracksVitals && health)
                _QuickAction(
                  icon: Icons.monitor_heart_outlined,
                  label: 'Vitals',
                  onTap: () => showRecordVitalsSheet(context, r),
                ),
              if (health)
              _QuickAction(
                icon: Icons.health_and_safety_outlined,
                label: 'Condition',
                onTap: () => showConditionSheet(context, r),
              ),
              _QuickAction(
                icon: Icons.call_outlined,
                label: 'Call family',
                onTap: () {
                  final v = r.approvedVisitors.isEmpty
                      ? null
                      : r.approvedVisitors.first;
                  showToast(
                      v == null
                          ? 'Add an approved visitor with a phone number first.'
                          : 'Calling ${v.name} (••••${v.phoneLast4})… (demo)',
                      title: v == null ? 'No family contact on file' : null,
                      tone: v == null ? ToastTone.warning : ToastTone.info);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: Color(0x141E3D34),
                      blurRadius: 10,
                      offset: Offset(0, 3)),
                ],
              ),
              child: Icon(icon, color: AppColors.forest, size: 22),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon(
      {super.key, required this.icon, required this.label, required this.onTap});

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
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.8),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 19, color: AppColors.charcoal),
      ),
    );
  }
}

/// Pinned segmented tabs; gains the status-bar inset when stuck to the top.
class _TabsDelegate extends SliverPersistentHeaderDelegate {
  _TabsDelegate({
    required this.tabs,
    required this.index,
    required this.badges,
    required this.topInset,
    required this.onTap,
  });

  final List<String> tabs;
  final int index;

  /// >0 shows a count; -1 shows a live dot.
  final Map<int, int> badges;
  final double topInset;
  final ValueChanged<int> onTap;

  static const _bar = 60.0;

  @override
  double get minExtent => _bar + topInset;
  @override
  double get maxExtent => _bar + topInset;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final text = Theme.of(context).textTheme;
    return Container(
      color: AppColors.ivory,
      padding: EdgeInsets.fromLTRB(AppSpacing.gutter, topInset + 8, AppSpacing.gutter, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  label: '${tabs[i]} tab',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == index ? AppColors.forest : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              tabs[i],
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: text.labelLarge?.copyWith(
                                fontSize: 13,
                                color: i == index
                                    ? AppColors.ivory
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if ((badges[i] ?? 0) != 0) ...[
                            const SizedBox(width: 4),
                            badges[i]! < 0
                                ? Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                        color: Color(0xFF3DBE6B),
                                        shape: BoxShape.circle),
                                  )
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: AppColors.attention,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text('${badges[i]}',
                                        style: text.labelSmall?.copyWith(
                                            color: Colors.white,
                                            fontSize: 10,
                                            letterSpacing: 0)),
                                  ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabsDelegate old) =>
      old.index != index ||
      old.topInset != topInset ||
      old.badges.toString() != badges.toString();
}


/// Shown on the profile of someone who has left the home.
class _LeftBanner extends StatelessWidget {
  const _LeftBanner({required this.resident});
  final Resident resident;

  static const _labels = {
    'family': 'Went home with family',
    'transferred': 'Moved to another home or hospital',
    'recovered': 'Discharged — living on their own',
    'passed': 'Passed away',
    'absconded': 'Left without telling us',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final passed = r.exitKind == 'passed';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: passed ? AppColors.charcoal : AppColors.neutralSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Icon(passed ? Icons.local_florist_outlined : Icons.logout_rounded,
              color: passed ? AppColors.sun : AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_labels[r.exitKind] ?? 'Left the home',
                    style: text.titleSmall?.copyWith(
                        color: passed ? AppColors.ivory : AppColors.charcoal)),
                Text(
                  [
                    if (r.leftOn != null) Formatters.fullDate(r.leftOn!),
                    if (r.exitNotes.isNotEmpty) r.exitNotes,
                  ].join(' · '),
                  style: text.bodySmall?.copyWith(
                      color: passed
                          ? AppColors.ivory.withValues(alpha: 0.8)
                          : AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
