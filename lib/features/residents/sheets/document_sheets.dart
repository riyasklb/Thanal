import 'package:flutter/material.dart';

import '../../../core/media/attachments.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/documents/doc_types.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../shared/by_line.dart';
import '../documents/doc_forms.dart';
import '../documents/document_viewer.dart';
import '../documents/papers_checklist.dart';
import '../widgets/profile_parts.dart';

export '../../../data/documents/doc_types.dart' show medicalCategories;
export '../documents/doc_forms.dart' show showAddDocumentFlow;

/// "Documents & media" on the profile: the papers checklist, then every
/// file as a card — filter by Papers, Medical or Photos & videos, tap to
/// see it full screen.
class DocumentsCard extends StatefulWidget {
  const DocumentsCard(
      {super.key, required this.resident, this.only, this.emptyText});

  final Resident resident;

  /// Show only these categories (no checklist, no filters).
  final Set<String>? only;
  final String? emptyText;

  @override
  State<DocumentsCard> createState() => _DocumentsCardState();
}

class _DocumentsCardState extends State<DocumentsCard> {
  static const _firstFew = 8;
  DocGroup? _group;
  bool _all = false;

  void _open(List<Attachment> files, int index) => openDocumentViewer(
        context,
        residentId: widget.resident.id,
        ids: [for (final f in files) f.id],
        index: index,
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = widget.resident;
    final only = widget.only;
    if (!canKeepPapers(context)) {
      return const SoftEmpty(
          icon: Icons.lock_outline_rounded,
          text: 'Papers and medical files are kept by nurses and managers.');
    }

    final files = [
      for (final a in r.attachments)
        if (only == null || only.contains(a.category)) a
    ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    final counts = <DocGroup, int>{};
    for (final a in files) {
      final g = docTypeOf(a.category).group;
      counts[g] = (counts[g] ?? 0) + 1;
    }
    // A filter whose files were all removed falls back to All.
    final group = counts.containsKey(_group) ? _group : null;
    final shown = group == null
        ? files
        : [for (final a in files) if (docTypeOf(a.category).group == group) a];
    final visible = _all ? shown : shown.take(_firstFew).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (only == null) ...[
          PapersChecklist(
            resident: r,
            canEdit: true,
            onOpen: (list) => _open(list, 0),
          ),
          const SizedBox(height: 16),
        ],
        if (files.isEmpty)
          SoftEmpty(
              icon: Icons.folder_open_outlined,
              text: widget.emptyText ??
                  'No files yet. Photograph papers as they come in — they are kept safe here.')
        else ...[
          if (only == null && counts.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _Filter(
                      label: 'All · ${files.length}',
                      selected: group == null,
                      onTap: () => setState(() => _group = null)),
                  for (final g in DocGroup.values)
                    if (counts[g] case final n?)
                      _Filter(
                          label: '${g.label} · $n',
                          icon: g.icon,
                          selected: group == g,
                          onTap: () => setState(() => _group = g)),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          LayoutBuilder(builder: (context, box) {
            final cols = (box.maxWidth / 190).floor().clamp(2, 6);
            const gap = 12.0;
            final w = (box.maxWidth - (cols - 1) * gap) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (i, a) in visible.indexed)
                  SizedBox(
                    width: w,
                    child: _DocCard(
                        attachment: a, onTap: () => _open(shown, i)),
                  ),
              ],
            );
          }),
          if (shown.length > _firstFew)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () => setState(() => _all = !_all),
                icon: Icon(_all
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded),
                label: Text(_all ? 'Show fewer' : 'See all ${shown.length}',
                    style: text.labelLarge),
              ),
            ),
        ],
      ],
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter(
      {required this.label,
      required this.selected,
      required this.onTap,
      this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          avatar: icon == null
              ? null
              : Icon(icon,
                  size: 16,
                  color: selected ? AppColors.ivory : AppColors.forest),
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
          selectedColor: AppColors.forest,
          backgroundColor: AppColors.surface,
          side: BorderSide(
              color: selected ? AppColors.forest : AppColors.hairline),
          labelStyle: TextStyle(
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.ivory : AppColors.charcoal),
          shape: const StadiumBorder(),
        ),
      );
}

/// One file: a big preview, what it is, its date and who added it.
class _DocCard extends StatelessWidget {
  const _DocCard({required this.attachment, required this.onTap});
  final Attachment attachment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = attachment;
    final team = AppScope.of(context).team;
    final who = team.who(a.by);
    final now = DateTime.now();
    final expired = a.expiredOn(now);
    final soon = !expired &&
        a.expiresOn != null &&
        a.expiresOn!.isBefore(now.add(const Duration(days: 30)));
    final sub = [
      if (a.title.trim().isNotEmpty) a.category,
      a.docDate != null ? 'Dated ${docDay(a.docDate!)}' : 'Added ${whenSaid(a.addedAt)}',
    ].join(' · ');

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: expired ? AppColors.attention : AppColors.hairline,
            width: expired ? 1.4 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Preview(a),
                  if (a.kind == AttachmentKind.video)
                    const Center(
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: Color(0x99000000),
                        child: Icon(Icons.play_arrow_rounded,
                            color: Colors.white),
                      ),
                    ),
                  if (expired || soon)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: expired ? AppColors.attention : AppColors.warning,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                            expired
                                ? 'Expired'
                                : 'Runs out ${docDay(a.expiresOn!)}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                          height: 1.25)),
                  const SizedBox(height: 2),
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12)),
                  if (who != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        WhoAvatar(who: who, size: 16),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                              team.isMe(a.by) ? 'by you' : 'by ${who.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.a);
  final Attachment a;

  @override
  Widget build(BuildContext context) {
    final tile = _iconTile();
    if (a.kind != AttachmentKind.photo) return tile;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ColoredBox(
      color: AppColors.cream,
      child: attachmentImage(a,
          fit: BoxFit.cover,
          cacheWidth: (240 * dpr).round(),
          errorBuilder: (_, _, _) => tile),
    );
  }

  Widget _iconTile() {
    final video = a.kind == AttachmentKind.video;
    final ext = a.name.contains('.') ? a.name.split('.').last.toUpperCase() : '';
    final pdf = ext == 'PDF';
    return Container(
      color: video ? AppColors.forest : AppColors.sand,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            video
                ? Icons.videocam_rounded
                : pdf
                    ? Icons.picture_as_pdf_outlined
                    : docTypeOf(a.category).icon,
            size: 36,
            color: video ? AppColors.sun : AppColors.goldDeep,
          ),
          if (!video && ext.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(ext,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldDeep)),
          ],
        ],
      ),
    );
  }
}
