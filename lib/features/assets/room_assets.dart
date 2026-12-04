import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../state/app_scope.dart';
import 'asset_detail.dart';
import 'asset_form.dart';
import 'asset_parts.dart';
import 'asset_sheets.dart';

/// "Things in this room" on a room's page: what is there, what is broken,
/// and a quick way to report a problem or add something.
class RoomAssets extends StatefulWidget {
  const RoomAssets({super.key, required this.roomId});

  final String roomId;

  @override
  State<RoomAssets> createState() => _RoomAssetsState();
}

class _RoomAssetsState extends State<RoomAssets> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.read(context).assets.start();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final store = app.assets;
    final manage = canManageAssets(context);
    final list = store.inRoom(widget.roomId)
      ..sort((a, b) {
        final p = b.openIssues.length.compareTo(a.openIssues.length);
        return p != 0 ? p : a.name.compareTo(b.name);
      });
    if (!store.loaded || (list.isEmpty && !manage)) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final broken = list.where((a) => a.openIssues.isNotEmpty).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 12, 8),
          child: Row(
            children: [
              Text('Things in this room', style: AppTypography.serif(20)),
              if (broken > 0) ...[
                const SizedBox(width: 8),
                SoftPill(
                  dense: true,
                  icon: Icons.build_rounded,
                  label: '$broken to fix',
                  color: AppColors.warning,
                  background: AppColors.warningSoft,
                ),
              ],
              const Spacer(),
              if (manage)
                TextButton.icon(
                  key: const ValueKey('room-add-asset'),
                  onPressed: () => showAssetForm(context, roomId: widget.roomId),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.forest),
                ),
            ],
          ),
        ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('Nothing listed yet — cots, fans, cupboards…', style: text.bodySmall),
          ),
        for (final a in list)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: AssetRow(
              asset: a,
              showWhere: false,
              onTap: () => AssetDetail.open(context, a.id),
            ),
          ),
        if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: OutlinedButton.icon(
              onPressed: () async {
                final pick = list.length == 1 ? list.first : null;
                if (pick != null) {
                  await showReportProblem(context, asset: pick);
                } else {
                  final a = await showModalBottomSheet<String>(
                    context: context,
                    backgroundColor: AppColors.ivory,
                    showDragHandle: true,
                    builder: (s) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        children: [
                          Text('What needs fixing?', style: AppTypography.serif(22)),
                          const SizedBox(height: 12),
                          for (final x in list)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: AssetRow(
                                  asset: x, showWhere: false, onTap: () => Navigator.pop(s, x.id)),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (a != null && context.mounted) {
                    await showReportProblem(context, asset: store.byId(a));
                  }
                }
              },
              icon: const Icon(Icons.report_problem_outlined),
              label: const Text('Report a problem in this room'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.attention,
                side: BorderSide(color: AppColors.attention.withValues(alpha: 0.4)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
      ],
    );
  }
}
