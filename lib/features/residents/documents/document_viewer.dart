import 'package:flutter/material.dart';

import '../../../core/media/attachments.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/documents/doc_types.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../shared/by_line.dart';
import 'doc_forms.dart';

/// Full-screen files: swipe (or use the arrows) between them, pinch to zoom
/// photos, and see what each one is, who added it, and when it runs out.
Future<void> openDocumentViewer(BuildContext context,
    {required String residentId, required List<String> ids, int index = 0}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) =>
        DocumentViewer(residentId: residentId, ids: ids, index: index),
  ));
}

class DocumentViewer extends StatefulWidget {
  const DocumentViewer(
      {super.key, required this.residentId, required this.ids, this.index = 0});

  final String residentId;
  final List<String> ids;
  final int index;

  @override
  State<DocumentViewer> createState() => _DocumentViewerState();
}

class _DocumentViewerState extends State<DocumentViewer> {
  late final PageController _pages = PageController(initialPage: widget.index);
  late int _at = widget.index;
  bool _closing = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int to) => _pages.animateToPage(to,
      duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    // Live: an edit or a removal elsewhere shows here at once.
    final r = AppScope.of(context).store.byId(widget.residentId);
    final files = [
      if (r != null)
        for (final id in widget.ids)
          ...r.attachments.where((a) => a.id == id),
    ];
    if (r == null || files.isEmpty) {
      if (!_closing) {
        _closing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).maybePop();
        });
      }
      return const Scaffold(backgroundColor: Colors.black);
    }
    final i = _at.clamp(0, files.length - 1);
    final a = files[i];
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final pager = Stack(
      children: [
        PageView.builder(
          controller: _pages,
          itemCount: files.length,
          onPageChanged: (v) => setState(() => _at = v),
          itemBuilder: (_, k) => _Page(attachment: files[k]),
        ),
        if (files.length > 1) ...[
          if (i > 0)
            _Arrow(
                left: true, tooltip: 'Previous file', onTap: () => _go(i - 1)),
          if (i < files.length - 1)
            _Arrow(left: false, tooltip: 'Next file', onTap: () => _go(i + 1)),
        ],
      ],
    );
    final panel = _DetailsPanel(resident: r, attachment: a, wide: wide);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 16)),
            Text(
                files.length > 1
                    ? '${r.displayName} · ${i + 1} of ${files.length}'
                    : r.displayName,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: pager),
                SizedBox(width: 380, child: panel),
              ],
            )
          : Column(
              children: [
                Expanded(child: pager),
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                  child: panel,
                ),
              ],
            ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.left, required this.tooltip, required this.onTap});
  final bool left;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Positioned(
        left: left ? 12 : null,
        right: left ? null : 12,
        top: 0,
        bottom: 0,
        child: Center(
          child: IconButton.filled(
            tooltip: tooltip,
            onPressed: onTap,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white24,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
            ),
            icon: Icon(left
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded),
          ),
        ),
      );
}

/// One file: a zoomable photo, or a big "Open" for videos and documents.
class _Page extends StatelessWidget {
  const _Page({required this.attachment});
  final Attachment attachment;

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    if (a.kind == AttachmentKind.photo) {
      return InteractiveViewer(
        maxScale: 6,
        child: Center(
          child: attachmentImage(
            a,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const _Unavailable(),
          ),
        ),
      );
    }
    final video = a.kind == AttachmentKind.video;
    final pdf = a.name.toLowerCase().endsWith('.pdf');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 120,
              height: 140,
              decoration: BoxDecoration(
                color: video ? AppColors.forest : AppColors.sand,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                video
                    ? Icons.play_circle_outline_rounded
                    : pdf
                        ? Icons.picture_as_pdf_outlined
                        : Icons.description_outlined,
                size: 56,
                color: video ? AppColors.sun : AppColors.goldDeep,
              ),
            ),
            const SizedBox(height: 16),
            Text(a.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 15)),
            if (a.sizeBytes > 0)
              Text(_size(a.sizeBytes),
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => openAttachment(context, a),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.sun,
                foregroundColor: AppColors.forest,
                minimumSize: const Size(180, 50),
                shape: const StadiumBorder(),
              ),
              icon: Icon(video
                  ? Icons.play_arrow_rounded
                  : Icons.open_in_new_rounded),
              label: Text(video ? 'Play video' : 'Open ${pdf ? 'PDF' : 'file'}'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();
  @override
  Widget build(BuildContext context) => const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, color: Colors.white54, size: 40),
          SizedBox(height: 8),
          Text('Couldn’t load this photo. Check the internet.',
              style: TextStyle(color: Colors.white70)),
        ],
      );
}

String _size(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).ceil()} KB';
}

/// What the file is, who added it, and what can be done with it.
class _DetailsPanel extends StatelessWidget {
  const _DetailsPanel(
      {required this.resident, required this.attachment, required this.wide});

  final Resident resident;
  final Attachment attachment;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = attachment;
    final type = docTypeOf(a.category);
    final now = DateTime.now();
    final expired = a.expiredOn(now);
    final soon = !expired &&
        a.expiresOn != null &&
        a.expiresOn!.isBefore(now.add(const Duration(days: 30)));
    final keeps = canKeepPapers(context);
    final removes = keeps && canRemoveDocument(context, a);

    return Material(
      color: AppColors.ivory,
      borderRadius: wide
          ? null
          : const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 18, 20, MediaQuery.paddingOf(context).bottom + 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _Tag(icon: type.icon, label: type.name),
                if (expired)
                  _Tag(
                      icon: Icons.event_busy_outlined,
                      label: 'Expired ${docDay(a.expiresOn!)}',
                      fg: AppColors.attention,
                      bg: AppColors.attentionSoft)
                else if (soon)
                  _Tag(
                      icon: Icons.schedule_rounded,
                      label: 'Runs out ${docDay(a.expiresOn!)}',
                      fg: AppColors.warning,
                      bg: AppColors.warningSoft),
              ],
            ),
            const SizedBox(height: 10),
            Text(a.label, style: AppTypography.serif(22, height: 1.2)),
            const SizedBox(height: 12),
            _Fact('Date on the paper',
                a.docDate == null ? 'Not written down' : Formatters.fullDate(a.docDate!)),
            if (a.expiresOn != null)
              _Fact('Valid until', Formatters.fullDate(a.expiresOn!)),
            _Fact('File',
                [a.kind.label, if (a.sizeBytes > 0) _size(a.sizeBytes)].join(' · ')),
            if (a.notes.trim().isNotEmpty) _Fact('Notes', a.notes.trim()),
            const SizedBox(height: 10),
            ByLine(a.by, verb: 'Added by', at: a.addedAt),
            if (a.updatedBy != null) ...[
              const SizedBox(height: 4),
              ByLine(a.updatedBy, verb: 'Details changed by'),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (keeps)
                  OutlinedButton.icon(
                    onPressed: () => editDocument(context, resident, a),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit details'),
                  ),
                if (a.kind != AttachmentKind.photo)
                  OutlinedButton.icon(
                    onPressed: () => openAttachment(context, a),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Open'),
                  ),
                if (removes)
                  TextButton.icon(
                    onPressed: () => removeDocument(context, resident, a),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.attention),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Remove'),
                  ),
              ],
            ),
            if (keeps && !removes)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    'Only the person who added it, or a manager, can remove it.',
                    style: text.bodySmall?.copyWith(fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: text.bodySmall?.copyWith(fontSize: 13)),
          ),
          Expanded(
            child: Text(value,
                style: text.bodyMedium?.copyWith(
                    color: AppColors.charcoal, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(
      {required this.icon,
      required this.label,
      this.fg = AppColors.forest,
      this.bg = AppColors.sage});
  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
          ],
        ),
      );
}
