import 'package:flutter/material.dart';

import '../../../core/media/attachments.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/auth/app_role.dart';
import '../../../data/documents/doc_types.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../../core/widgets/when_picker.dart';

/// Nurses, managers and admins keep residents' papers — the same people the
/// database lets read and add them.
bool canKeepPapers(BuildContext context) =>
    AppScope.of(context).auth.role.seesHealth;

/// Managers remove any file; everyone else only what they added themselves.
bool canRemoveDocument(BuildContext context, Attachment a) {
  final app = AppScope.of(context);
  final role = app.auth.role;
  return role == AppRole.superAdmin ||
      role == AppRole.manager ||
      app.team.isMe(a.by);
}

DateTime addMonths(DateTime d, int months) =>
    DateTime(d.year, d.month + months, d.day);

/// "12 Nov" this year, "12 Nov 2024" otherwise.
String docDay(DateTime d) => d.year == DateTime.now().year
    ? Formatters.shortDate(d)
    : Formatters.fullDate(d);

// ------------------------------------------------------------------ Add

/// Add papers or photos: choose the kind (unless [category] is given),
/// capture or pick — several pages for papers — then a few details.
/// [only] limits the kinds offered (e.g. [medicalCategories]).
Future<void> showAddDocumentFlow(BuildContext context, Resident r,
    {Set<String>? only, String? category}) async {
  final type = category != null
      ? docTypeOf(category)
      : await pickDocType(context, r, only: only);
  if (type == null || !context.mounted) return;
  final media = type.group == DocGroup.media;
  final files = await pickAttachments(
    context,
    category: type.name,
    pages: !media,
    sources: media
        ? const {AttachSource.camera, AttachSource.video, AttachSource.gallery}
        : const {AttachSource.camera, AttachSource.gallery, AttachSource.file},
  );
  if (files.isEmpty || !context.mounted) return;

  var ready = files;
  DocDetails? details;
  if (!media) {
    details = await showDocDetailsSheet(context,
        type: type, pages: files.length);
    if (!context.mounted) return;
    // Closing the sheet keeps the pages — losing a photographed paper is
    // worse than a paper without a date.
    if (details != null) ready = details.applyTo(files);
  }

  final store = AppScope.read(context).store;
  final n = ready.length;
  final busy = showToast(
      n == 1 ? type.name : '$n files',
      title: 'Saving…',
      tone: ToastTone.progress);
  try {
    await store.addAttachments(r.id, ready);
    hideToast(busy);
    showToast(
      !media && (details == null || details.isEmpty)
          ? 'Open it any time to add the date and details.'
          : 'Kept under ${type.name}.',
      title: n == 1
          ? '${type.name} added'
          : media
              ? '$n photos & videos added'
              : '$n pages added',
    );
  } catch (e) {
    hideToast(busy);
    showToast('$e',
        title: 'Couldn’t save ${type.name}', tone: ToastTone.error);
  }
}

/// The kinds of paper, grouped, with a hint under each.
Future<DocType?> pickDocType(BuildContext context, Resident r,
    {Set<String>? only, String title = 'What are you adding?'}) {
  final types = [
    for (final t in docTypesFor(r))
      if (only == null || only.contains(t.name)) t
  ];
  return showAppSheet<DocType>(
    context,
    title: title,
    subtitle: 'The kind decides where it is kept and what is still missing.',
    builder: (sheet) => DocTypeGrid(
      types: types,
      onPick: (t) => Navigator.pop(sheet, t),
    ),
  );
}

/// Kinds of paper as tiles, under a heading per group.
class DocTypeGrid extends StatelessWidget {
  const DocTypeGrid({super.key, required this.types, required this.onPick});

  final List<DocType> types;
  final ValueChanged<DocType> onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final groups = <DocGroup, List<DocType>>{};
    for (final t in types) {
      (groups[t.group] ??= []).add(t);
    }
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 640 ? 3 : box.maxWidth >= 400 ? 2 : 1;
      final w = (box.maxWidth - (cols - 1) * 10) / cols;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in groups.entries) ...[
            if (groups.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(e.key.label.toUpperCase(),
                    style: text.labelSmall?.copyWith(
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary)),
              ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in e.value)
                  SizedBox(
                      width: w,
                      child: _TypeTile(type: t, onTap: () => onPick(t))),
              ],
            ),
            const SizedBox(height: 18),
          ],
        ],
      );
    });
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.type, required this.onTap});
  final DocType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: AppColors.sage, shape: BoxShape.circle),
                child: Icon(type.icon, size: 20, color: AppColors.forest),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type.name,
                        style: text.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    if (type.hint.isNotEmpty)
                      Text(type.hint,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- Details

/// What staff write about a paper: what it is, its date, when it runs out.
@immutable
class DocDetails {
  const DocDetails(
      {this.category, this.title = '', this.docDate, this.expiresOn, this.notes = ''});

  /// A different kind, when it was filed under the wrong one.
  final String? category;
  final String title;
  final DateTime? docDate;
  final DateTime? expiresOn;
  final String notes;

  bool get isEmpty =>
      title.trim().isEmpty &&
      docDate == null &&
      expiresOn == null &&
      notes.trim().isEmpty;

  /// The same details on every page; pages are numbered so each can be found.
  List<Attachment> applyTo(List<Attachment> files) {
    final base = title.trim();
    return [
      for (final (i, f) in files.indexed)
        f.copyWith(
          title: files.length == 1
              ? base
              : '${base.isEmpty ? f.category : base} · page ${i + 1} of ${files.length}',
          docDate: docDate,
          expiresOn: expiresOn,
          notes: notes.trim(),
        ),
    ];
  }
}

/// Asks for the details after adding ([pages] files), or to change them
/// ([editing]). Returns null when closed.
Future<DocDetails?> showDocDetailsSheet(
  BuildContext context, {
  required DocType type,
  int pages = 1,
  Attachment? editing,
  Resident? resident,
}) {
  return showAppSheet<DocDetails>(
    context,
    title: editing == null ? 'A few details' : 'Change details',
    subtitle: editing != null
        ? null
        : pages > 1
            ? '$pages pages of ${type.name}. These help find it later — all are optional.'
            : '${type.name}. These help find it later — all are optional.',
    builder: (_) =>
        _DetailsForm(type: type, editing: editing, resident: resident),
  );
}

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({required this.type, this.editing, this.resident});
  final DocType type;
  final Attachment? editing;
  final Resident? resident;

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late DocType _type = widget.type;
  late final _title = TextEditingController(text: widget.editing?.title ?? '');
  late final _notes = TextEditingController(text: widget.editing?.notes ?? '');
  late DateTime? _date = widget.editing?.docDate;
  late DateTime? _expires = widget.editing != null
      ? widget.editing!.expiresOn
      : widget.type.validMonths == null
          ? null
          : addMonths(_today, widget.type.validMonths!);

  /// Once someone sets the expiry themselves, stop suggesting one.
  bool _expiryTouched = false;

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? value, {bool future = false}) {
    final now = _today;
    return pickDate(
      context,
      initial: value ?? now,
      first: DateTime(1930),
      last: DateTime(now.year + 30),
      title: future ? 'Valid until' : 'Date on the paper',
    );
  }

  Future<void> _changeType() async {
    final r = widget.resident;
    if (r == null) return;
    final t = await pickDocType(context, r, title: 'What kind of paper is it?');
    if (t != null && mounted) setState(() => _type = t);
  }

  void _save({bool skip = false}) {
    Navigator.pop(
      context,
      skip
          ? const DocDetails()
          : DocDetails(
              category: _type.name == widget.type.name ? null : _type.name,
              title: _title.text.trim(),
              docDate: _date,
              expiresOn: _expires,
              notes: _notes.text.trim(),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final months = _type.validMonths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.editing != null && widget.resident != null) ...[
          _FieldBox(
            label: 'Kind of paper',
            value: _type.name,
            icon: _type.icon,
            onTap: _changeType,
            trailing: const Icon(Icons.swap_horiz_rounded,
                size: 20, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'What is it?',
            hintText: _type.hint.isEmpty ? null : _type.hint,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _FieldBox(
                label: 'Date on the paper',
                value: _date == null ? 'Not set' : Formatters.fullDate(_date!),
                icon: Icons.event_outlined,
                onTap: () async {
                  final d = await _pick(_date);
                  if (d == null) return;
                  setState(() {
                    _date = d;
                    if (!_expiryTouched && months != null) {
                      _expires = addMonths(d, months);
                    }
                  });
                },
                onClear: _date == null ? null : () => setState(() => _date = null),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _FieldBox(
                label: 'Valid until',
                value: _expires == null
                    ? 'Doesn’t run out'
                    : Formatters.fullDate(_expires!),
                icon: Icons.event_available_outlined,
                onTap: () async {
                  final d = await _pick(_expires, future: true);
                  if (d == null) return;
                  setState(() {
                    _expires = d;
                    _expiryTouched = true;
                  });
                },
                onClear: _expires == null
                    ? null
                    : () => setState(() {
                          _expires = null;
                          _expiryTouched = true;
                        }),
              ),
            ),
          ],
        ),
        if (months != null && !_expiryTouched)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
                'A ${_type.name.toLowerCase()} is usually good for $months months — we’ll remind you before it runs out.',
                style: text.bodySmall?.copyWith(fontSize: 12)),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Notes',
            hintText: 'Where the original is kept, who issued it…',
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: AppColors.forest,
            foregroundColor: AppColors.ivory,
            shape: const StadiumBorder(),
          ),
          child: Text(widget.editing == null ? 'Save' : 'Save changes'),
        ),
        if (widget.editing == null) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => _save(skip: true),
            child: const Text('Skip — save without details'),
          ),
        ],
      ],
    );
  }
}

/// A tappable box that looks like a form field (for dates and choices).
class _FieldBox extends StatelessWidget {
  const _FieldBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.onClear,
    this.trailing,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.bodySmall?.copyWith(fontSize: 12)),
                    Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoal)),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  tooltip: 'Clear',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 18),
                )
              else if (trailing != null)
                Padding(padding: const EdgeInsets.all(8), child: trailing),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------- Edit / remove

Future<void> editDocument(
    BuildContext context, Resident r, Attachment a) async {
  final d = await showDocDetailsSheet(context,
      type: docTypeOf(a.category), editing: a, resident: r);
  if (d == null || !context.mounted) return;
  final updated = a.copyWith(
    category: d.category,
    title: d.title,
    docDate: d.docDate,
    clearDocDate: d.docDate == null,
    expiresOn: d.expiresOn,
    clearExpiry: d.expiresOn == null,
    notes: d.notes,
  );
  try {
    await AppScope.read(context).store.updateDocument(r.id, updated);
    showToast(updated.label, title: 'Details saved');
  } catch (e) {
    showToast('$e', title: 'Couldn’t save the details', tone: ToastTone.error);
  }
}

/// Asks, then removes. True when the file is gone.
Future<bool> removeDocument(
    BuildContext context, Resident r, Attachment a) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Remove this file?'),
      content: Text(
          '“${a.label}” will be removed from ${r.displayName}’s record for everyone. This can’t be undone.'),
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
  if (ok != true || !context.mounted) return false;
  try {
    await AppScope.read(context).store.removeAttachment(r.id, a.id);
    showToast(a.label, title: 'File removed');
    return true;
  } catch (e) {
    showToast('$e', title: 'Couldn’t remove the file', tone: ToastTone.error);
    return false;
  }
}
