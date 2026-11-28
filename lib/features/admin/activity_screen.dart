import 'package:flutter/material.dart';

import '../../core/layout/readable_width.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../data/auth/account.dart';
import '../../state/app_scope.dart';
import '../shared/page_header.dart';

/// Who did what, newest first. Super Admin only — it can't be edited.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ReadableWidth(child: ActivityScreen())));

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final Future<List<ActivityEntry>> _load =
      AppScope.read(context).auth.activity();
  String _query = '';

  static IconData _icon(String action) {
    final a = action.toLowerCase();
    if (a.contains('pin')) return Icons.password_rounded;
    if (a.contains('login') || a.contains('role')) return Icons.key_rounded;
    if (a.contains('donation') || a.contains('gift')) {
      return Icons.volunteer_activism_outlined;
    }
    if (a.contains('admit')) return Icons.person_add_alt_outlined;
    if (a.contains('staff')) return Icons.badge_outlined;
    if (a.contains('visit') || a.contains('check')) return Icons.how_to_reg_outlined;
    if (a.contains('vital') || a.contains('condition') || a.contains('note')) {
      return Icons.monitor_heart_outlined;
    }
    return Icons.history_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<ActivityEntry>>(
          future: _load,
          builder: (context, snap) {
            final q = _query.toLowerCase();
            final list = (snap.data ?? const <ActivityEntry>[])
                .where((e) =>
                    q.isEmpty ||
                    e.actorName.toLowerCase().contains(q) ||
                    e.action.toLowerCase().contains(q) ||
                    e.detail.toLowerCase().contains(q))
                .toList();
            final byDay = <String, List<ActivityEntry>>{};
            for (final e in list) {
              byDay.putIfAbsent(Formatters.relativeDay(e.at), () => []).add(e);
            }
            return ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(
                  bottom: MediaQuery.paddingOf(context).bottom + 32),
              children: [
                const PageHeader(
                  title: 'Activity log',
                  subtitle: 'Who did what · can’t be edited',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search a name or action',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: const BorderSide(color: AppColors.hairline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: const BorderSide(color: AppColors.hairline),
                      ),
                    ),
                  ),
                ),
                if (snap.connectionState != ConnectionState.done)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                        child: CircularProgressIndicator(
                            color: AppColors.forest)),
                  )
                else if (snap.hasError)
                  EmptyState(
                      icon: Icons.lock_outline_rounded,
                      title: 'Not available',
                      message: '${snap.error}')
                else if (list.isEmpty)
                  const EmptyState(
                      icon: Icons.history_rounded,
                      title: 'Nothing yet',
                      message: 'Actions people take will show up here.')
                else
                  for (final MapEntry(key: day, value: items)
                      in byDay.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                      child: Text(day.toUpperCase(), style: text.labelSmall),
                    ),
                    Padding(
                      padding: AppSpacing.pagePadding,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                        ),
                        child: Column(
                          children: [
                            for (final (i, e) in items.indexed) ...[
                              if (i > 0) const Divider(indent: 62, height: 1),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 12, 14, 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: e.actorRole?.tint ??
                                            AppColors.cream,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(_icon(e.action),
                                          size: 17,
                                          color: e.actorRole?.accent ??
                                              AppColors.charcoal),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(e.action,
                                              style: text.titleSmall),
                                          if (e.detail.isNotEmpty)
                                            Text(e.detail,
                                                style: text.bodySmall),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${e.actorName}'
                                            '${e.actorRole == null ? '' : ' · ${e.actorRole!.label}'}',
                                            style: text.bodySmall?.copyWith(
                                                color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(Formatters.time(e.at),
                                        style: text.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}
