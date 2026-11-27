import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../residents/sheets/health_sheets.dart';
import '../residents/sheets/visitor_sheets.dart';

/// One AI alert: severity, what, why (expandable evidence) and the next
/// step. Shows the resident when used outside their profile.
class AlertCard extends StatefulWidget {
  const AlertCard({
    super.key,
    required this.alert,
    this.showResident = false,
    this.onOpenResident,
  });

  final AiAlert alert;
  final bool showResident;
  final VoidCallback? onOpenResident;

  @override
  State<AlertCard> createState() => _AlertCardState();
}

class _AlertCardState extends State<AlertCard> {
  bool _why = false;

  Future<void> _act(BuildContext context, Resident r) async {
    final store = AppScope.read(context).store;
    switch (widget.alert.kind) {
      case AlertKind.birthday:
        store.toggleCelebration(r.id);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Celebration planned for ${r.firstName} 🎉')));
      case AlertKind.noVisitors:
        await showCheckInSheet(context, resident: r);
      case AlertKind.allergyConflict:
        store.markReviewed(widget.alert.id);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Marked: dose held, doctor to be informed')));
      default:
        await showRecordVitalsSheet(context, r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = widget.alert;
    final s = a.severity;
    final store = AppScope.of(context).store;
    final r = store.byId(a.residentId);
    if (r == null) return const SizedBox.shrink();
    final actionLabel = a.kind == AlertKind.allergyConflict
        ? 'Hold dose'
        : a.kind.actionLabel;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border(left: BorderSide(color: s.color, width: 4)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x101E3D34), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showResident) ...[
            Pressable(
              onTap: widget.onOpenResident,
              semanticLabel: 'Open ${r.displayName}',
              child: Row(
                children: [
                  ResidentAvatar(resident: r, size: 30),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${r.displayName} · ${r.room}',
                        style: text.labelMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppColors.muted),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: s.background, shape: BoxShape.circle),
                child: Icon(a.kind.icon, size: 19, color: s.color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(a.title,
                              style: text.titleSmall?.copyWith(fontSize: 15)),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: s.background,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(s.label,
                              style: text.labelSmall?.copyWith(
                                  color: s.color,
                                  fontSize: 10,
                                  letterSpacing: 0.3)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(a.message,
                        style: text.bodySmall?.copyWith(
                            color: AppColors.charcoal, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            alignment: Alignment.topCenter,
            child: _why
                ? Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 10, left: 46),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final e in a.evidence)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 6, right: 6),
                                  child: CircleAvatar(
                                      radius: 2,
                                      backgroundColor: AppColors.goldDeep),
                                ),
                                Expanded(
                                    child: Text(e,
                                        style: text.bodySmall?.copyWith(
                                            color: AppColors.charcoal))),
                              ],
                            ),
                          ),
                        const SizedBox(height: 2),
                        Text('Generated from records — please verify.',
                            style: text.bodySmall?.copyWith(
                                fontSize: 11, fontStyle: FontStyle.italic)),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const SizedBox(width: 40),
              TextButton.icon(
                onPressed: () => setState(() => _why = !_why),
                icon: Icon(
                    _why
                        ? Icons.expand_less_rounded
                        : Icons.auto_awesome_outlined,
                    size: 16),
                label: Text(_why ? 'Hide' : 'Why?'),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.goldDeep,
                    textStyle: text.labelMedium),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  store.markReviewed(a.id);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                      content: Text('“${a.title}” marked reviewed'),
                      action: SnackBarAction(
                        label: 'Undo',
                        textColor: AppColors.gold,
                        onPressed: () => store.undoReviewed(a.id),
                      ),
                    ));
                },
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    textStyle: text.labelMedium),
                child: const Text('Reviewed'),
              ),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: () => _act(context, r),
                style: FilledButton.styleFrom(
                  backgroundColor: a.kind == AlertKind.allergyConflict
                      ? AppColors.attention
                      : AppColors.forest,
                  foregroundColor: AppColors.ivory,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  textStyle: text.labelMedium,
                ),
                child: Text(actionLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Compact AI-alerts summary banner (forest).
class AlertsBanner extends StatelessWidget {
  const AlertsBanner({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).store;
    final alerts = store.alerts;
    final urgent = alerts
        .where((a) =>
            a.severity == AlertSeverity.critical ||
            a.severity == AlertSeverity.high)
        .length;
    final soft = AppColors.ivory.withValues(alpha: 0.75);

    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel: '${alerts.length} AI alerts, $urgent urgent. Open',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: AppColors.greenGradient,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.ivory.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: store.analysing
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.gold),
                    )
                  : const Icon(Icons.auto_awesome_rounded,
                      color: AppColors.gold),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('AI alerts',
                      style: text.titleSmall?.copyWith(
                          color: AppColors.ivory, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    store.analysing
                        ? 'Analysing vitals, medicines and visits…'
                        : alerts.isEmpty
                            ? 'All checks look normal'
                            : '$urgent urgent · ${alerts.length - urgent} to review',
                    style: text.bodySmall?.copyWith(color: soft),
                  ),
                ],
              ),
            ),
            if (!store.analysing && urgent > 0)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.attention,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text('$urgent',
                    style: text.labelMedium?.copyWith(color: Colors.white)),
              ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: soft),
          ],
        ),
      ),
    );
  }
}
