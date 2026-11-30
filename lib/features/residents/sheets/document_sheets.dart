import 'package:flutter/material.dart';

import '../../../core/widgets/toast.dart';

import '../../../core/media/attachments.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../widgets/profile_parts.dart';

const _categories = [
  ('ID proof', Icons.badge_outlined),
  ('Prescription', Icons.receipt_long_outlined),
  ('Lab / scan report', Icons.biotech_outlined),
  ('Hospital discharge', Icons.local_hospital_outlined),
  ('Medical papers', Icons.medical_information_outlined),
  ('Photos & videos', Icons.perm_media_outlined),
  ('Police letter', Icons.local_police_outlined),
  ('CWC order', Icons.gavel_rounded),
  ('Consent & undertaking', Icons.draw_outlined),
  ('Other', Icons.folder_outlined),
];

/// Files that belong in Medical records on the Health tab.
const medicalCategories = {
  'Prescription',
  'Lab / scan report',
  'Hospital discharge',
  'Medical papers',
};

/// Choose what kind of file it is, then capture or pick it. [only] limits
/// the choice (e.g. to [medicalCategories] on the Health tab).
Future<void> showAddDocumentFlow(BuildContext context, Resident r,
    {Set<String>? only}) async {
  final category = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What are you adding?',
                  style: AppTypography.serif(22, height: 1.2)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, icon) in _categories)
                    if ((only == null || only.contains(label)) &&
                        (r.careType.isMinor || label != 'CWC order'))
                      ActionChip(
                        avatar: Icon(icon, size: 18, color: AppColors.forest),
                        label: Text(label),
                        labelStyle: text.labelLarge,
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.hairline),
                        shape: const StadiumBorder(),
                        onPressed: () => Navigator.pop(context, label),
                      ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  if (category == null || !context.mounted) return;
  final files = await pickAttachments(
    context,
    category: category,
    sources: category == 'Photos & videos'
        ? const {AttachSource.camera, AttachSource.video, AttachSource.gallery}
        : const {AttachSource.camera, AttachSource.gallery, AttachSource.file},
  );
  if (files.isEmpty || !context.mounted) return;
  await AppScope.read(context).store.addAttachments(r.id, files);
  showToast('Added to $category.',
      title: '${files.length} file${files.length == 1 ? '' : 's'} added');
}

/// "Documents & media" on the profile — grouped by category.
class DocumentsCard extends StatelessWidget {
  const DocumentsCard(
      {super.key, required this.resident, this.only, this.emptyText});

  final Resident resident;

  /// Show only these categories.
  final Set<String>? only;
  final String? emptyText;

  Future<void> _confirmRemove(BuildContext context, Attachment a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this file?'),
        content: Text('${a.name} will be removed from ${resident.displayName}’s record.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.attention),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await AppScope.read(context).store.removeAttachment(resident.id, a.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final files = [
      for (final a in resident.attachments)
        if (only == null || only!.contains(a.category)) a
    ];
    if (files.isEmpty) {
      return SoftEmpty(
          icon: Icons.folder_open_outlined,
          text: emptyText ??
              'No documents yet. Add ID proof, referral letters or medical papers.');
    }
    final byCategory = <String, List<Attachment>>{};
    for (final a in files) {
      (byCategory[a.category] ??= []).add(a);
    }
    return InfoCard(children: [
      for (final (i, e) in byCategory.entries.indexed)
        Padding(
          padding: EdgeInsets.fromLTRB(14, 12, 14, i == byCategory.length - 1 ? 14 : 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${e.key} · ${e.value.length}',
                  style: text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final a in e.value)
                    SizedBox(
                      width: 72,
                      child: GestureDetector(
                        onLongPress: () => _confirmRemove(context, a),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AttachmentThumb(
                              attachment: a,
                              size: 72,
                              onTap: () => openAttachment(context, a),
                            ),
                            const SizedBox(height: 4),
                            Text(Formatters.shortDate(a.addedAt),
                                style: text.bodySmall?.copyWith(fontSize: 11)),
                            // Who added it — tiny, under the date.
                            if (AppScope.of(context).team.who(a.by) case final w?)
                              Text(
                                  AppScope.of(context).team.isMe(a.by) ? 'by you' : 'by ${w.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall?.copyWith(
                                      fontSize: 11, color: AppColors.charcoal)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
    ]);
  }
}
