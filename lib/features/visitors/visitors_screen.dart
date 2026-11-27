import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/sheets/visitor_sheets.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';

/// Gate / reception view: who is in the house now, and today's visits.
class VisitorsScreen extends StatefulWidget {
  const VisitorsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const VisitorsScreen()));

  @override
  State<VisitorsScreen> createState() => _VisitorsScreenState();
}

class _VisitorsScreenState extends State<VisitorsScreen> {
  late final Timer _tick =
      Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).store;
    final live = store.visitsInProgress;
    final now = DateTime.now();
    final today =
        store.visitsOn(now).where((e) => !e.$2.isActive).toList();
    final recent = [
      for (var d = 1; d <= 7; d++)
        ...store.visitsOn(now.subtract(Duration(days: d))),
    ];

    return Scaffold(
      backgroundColor: AppColors.ivory,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCheckInSheet(context),
        backgroundColor: AppColors.forest,
        foregroundColor: AppColors.ivory,
        icon: const Icon(Icons.login_rounded),
        label: const Text('Check in'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 96),
          children: [
            PageHeader(
              title: 'Visitors',
              subtitle: '${live.length} in the house now · ${today.length} earlier today',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Text('IN THE HOUSE NOW', style: text.labelSmall),
            ),
            if (live.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: SoftEmpty(
                    icon: Icons.door_front_door_outlined,
                    text: 'No visitors inside right now.'),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoCard(children: [
                  for (var i = 0; i < live.length; i++)
                    _LiveRow(
                        resident: live[i].$1,
                        visit: live[i].$2,
                        last: i == live.length - 1),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Text('EARLIER TODAY', style: text.labelSmall),
            ),
            if (today.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: SoftEmpty(
                    icon: Icons.history_rounded,
                    text: 'Completed visits will appear here.'),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoCard(children: [
                  for (var i = 0; i < today.length; i++)
                    _HistoryTile(resident: today[i].$1, visit: today[i].$2),
                ]),
              ),
            if (recent.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                child: Text('PAST 7 DAYS · ${recent.length}',
                    style: text.labelSmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoCard(children: [
                  for (final (r, v) in recent) _HistoryTile(resident: r, visit: v),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.resident, required this.visit});

  final Resident resident;
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = visit;
    // Transparent Material so ink splashes draw on the card behind.
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
      onTap: () => ResidentProfileScreen.open(context, resident.id, tab: 2),
      leading: ResidentAvatar(resident: resident, size: 40),
      title: Text('${v.visitorName} → ${resident.displayName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.labelLarge?.copyWith(fontSize: 13.5)),
      subtitle: Text(
          '${Formatters.dayDate(v.checkIn)} · ${Formatters.time(v.checkIn)}'
          '${v.checkOut == null ? '' : ' · ${Formatters.duration(v.duration)}'}'
          ' · ${v.purpose.label}',
          style: text.bodySmall?.copyWith(fontSize: 12)),
    ),
    );
  }
}

class _LiveRow extends StatelessWidget {
  const _LiveRow({required this.resident, required this.visit, required this.last});

  final Resident resident;
  final Visit visit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              GestureDetector(
                onTap: () =>
                    ResidentProfileScreen.open(context, resident.id, tab: 2),
                child: ResidentAvatar(resident: resident, size: 44),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(visit.visitorName,
                        style: text.titleSmall?.copyWith(fontSize: 14.5)),
                    Text(
                        '${visit.relation} · visiting ${resident.displayName}',
                        style: text.bodySmall?.copyWith(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                              color: Color(0xFF3DBE6B), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Text(
                            'In since ${Formatters.time(visit.checkIn)} · ${Formatters.duration(visit.duration)}',
                            style: text.labelMedium?.copyWith(
                                fontSize: 11.5, color: AppColors.forest)),
                      ],
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () => showCheckOutSheet(context, resident, visit),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.forest,
                  side: const BorderSide(color: AppColors.forest),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: text.labelMedium,
                ),
                child: const Text('Check out'),
              ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 70, endIndent: 14),
      ],
    );
  }
}
