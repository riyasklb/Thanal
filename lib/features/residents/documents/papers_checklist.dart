import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/documents/doc_types.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../shared/by_line.dart';
import 'doc_forms.dart';

/// "Papers on file · 3 of 5": what this resident should have, what is
/// missing, expired or can't be had — with one tap to add each.
class PapersChecklist extends StatelessWidget {
  const PapersChecklist({
    super.key,
    required this.resident,
    required this.canEdit,
    required this.onOpen,
  });

  final Resident resident;
  final bool canEdit;

  /// Open these files in the viewer.
  final void Function(List<Attachment> files) onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final papers = papersFor(resident);
    if (papers.isEmpty && !canEdit) return const SizedBox.shrink();

    final have = papers
        .where((p) =>
            p.state == PaperState.onFile || p.state == PaperState.expiring)
        .length;
    final unavailable =
        papers.where((p) => p.state == PaperState.unavailable).length;
    final total = papers.length - unavailable;
    final todo = papers.where((p) => p.state.needsAction).length;
    final done = total > 0 && have == total;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(done ? Icons.task_alt_rounded : Icons.fact_check_outlined,
                        size: 22,
                        color: done ? AppColors.success : AppColors.forest),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'Papers on file  '),
                          TextSpan(
                              text: papers.isEmpty ? '—' : '$have of $total',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.charcoal)),
                          if (unavailable > 0)
                            TextSpan(
                                text: '  · $unavailable not available',
                                style: text.bodySmall),
                        ]),
                        style: text.titleSmall,
                      ),
                    ),
                    if (todo > 0)
                      _Pill('$todo to do', AppColors.attention,
                          AppColors.attentionSoft)
                    else if (done)
                      const _Pill('All in', AppColors.success,
                          AppColors.successSoft),
                  ],
                ),
                if (total > 0) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: have / total,
                      minHeight: 6,
                      backgroundColor: AppColors.cream,
                      color: done ? AppColors.success : AppColors.gold,
                    ),
                  ),
                ],
                if (papers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        'Choose the papers this person should have, and we’ll show what is still missing.',
                        style: text.bodySmall?.copyWith(fontSize: 13)),
                  ),
              ],
            ),
          ),
          for (final p in papers) ...[
            const Divider(height: 1, color: AppColors.hairline),
            _PaperRow(
                resident: resident,
                paper: p,
                canEdit: canEdit,
                onOpen: onOpen),
          ],
          if (canEdit) ...[
            const Divider(height: 1, color: AppColors.hairline),
            TextButton.icon(
              onPressed: () => _trackAnother(context, resident, papers),
              style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppColors.forest),
              icon: const Icon(Icons.playlist_add_rounded, size: 20),
              label: const Text('Keep track of another paper'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaperRow extends StatelessWidget {
  const _PaperRow({
    required this.resident,
    required this.paper,
    required this.canEdit,
    required this.onOpen,
  });

  final Resident resident;
  final PaperStatus paper;
  final bool canEdit;
  final void Function(List<Attachment> files) onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = paper;
    final name = p.type.name;
    final (Color fg, Color bg, IconData icon) = switch (p.state) {
      PaperState.missing => (AppColors.attention, AppColors.attentionSoft, p.type.icon),
      PaperState.expired => (AppColors.attention, AppColors.attentionSoft, Icons.event_busy_outlined),
      PaperState.expiring => (AppColors.warning, AppColors.warningSoft, Icons.schedule_rounded),
      PaperState.unavailable => (AppColors.textSecondary, AppColors.neutralSoft, Icons.block_outlined),
      PaperState.onFile => (AppColors.success, AppColors.successSoft, Icons.check_rounded),
    };
    final newest = p.files.isEmpty ? null : p.files.first;
    // The by-line carries the time when we know who added it.
    final named = AppScope.of(context).team.who(newest?.by) != null;
    final more = p.files.length > 1 ? ' · ${p.files.length} files' : '';
    final String line = switch (p.state) {
      PaperState.missing =>
        p.type.hint.isEmpty ? 'Not on file yet' : 'Not on file yet · ${p.type.hint}',
      PaperState.expired => 'Ran out ${docDay(p.expires!)} — add the new one',
      PaperState.expiring =>
        'Runs out ${_inDays(p.expires!)} · ${docDay(p.expires!)}$more',
      PaperState.unavailable => 'Not available — ${p.reason}',
      PaperState.onFile => p.expires != null
          ? 'Valid till ${docDay(p.expires!)}$more'
          : named
              ? (p.files.length > 1 ? '${p.files.length} files' : 'On file')
              : 'Added ${whenSaid(newest!.addedAt)}$more',
    };
    final hasFiles = p.files.isNotEmpty;
    final wantsNew = p.state == PaperState.missing ||
        p.state == PaperState.expired ||
        p.state == PaperState.expiring;

    return InkWell(
      onTap: hasFiles
          ? () => onOpen(p.files)
          : canEdit
              ? () => showAddDocumentFlow(context, resident, category: name)
              : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(icon, size: 18, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: text.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal)),
                  const SizedBox(height: 1),
                  Text(line,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: p.state == PaperState.onFile ||
                                  p.state == PaperState.unavailable
                              ? AppColors.textSecondary
                              : fg)),
                  if (p.state == PaperState.onFile && newest != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: ByLine(newest.by, verb: 'Added by', at: newest.addedAt),
                    ),
                ],
              ),
            ),
            if (canEdit && wantsNew)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: FilledButton.tonalIcon(
                  onPressed: () =>
                      showAddDocumentFlow(context, resident, category: name),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: p.state == PaperState.expiring
                        ? AppColors.warningSoft
                        : AppColors.sage,
                    foregroundColor: AppColors.forest,
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: Text(p.state == PaperState.missing ? 'Add' : 'Add new'),
                ),
              )
            else if (hasFiles)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary),
              ),
            if (canEdit)
              _PaperMenu(resident: resident, paper: p)
            else
              const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}

enum _PaperAction { unavailable, neededAgain, stop }

class _PaperMenu extends StatelessWidget {
  const _PaperMenu({required this.resident, required this.paper});
  final Resident resident;
  final PaperStatus paper;

  @override
  Widget build(BuildContext context) {
    final name = paper.type.name;
    final tracked = resident.papersNeeded.contains(name);
    final items = <PopupMenuEntry<_PaperAction>>[
      if (paper.state == PaperState.missing)
        const PopupMenuItem(
            value: _PaperAction.unavailable,
            child: ListTile(
                leading: Icon(Icons.block_outlined),
                title: Text('It isn’t available…'),
                contentPadding: EdgeInsets.zero)),
      if (paper.state == PaperState.unavailable)
        const PopupMenuItem(
            value: _PaperAction.neededAgain,
            child: ListTile(
                leading: Icon(Icons.undo_rounded),
                title: Text('We can get it now'),
                contentPadding: EdgeInsets.zero)),
      if (tracked)
        const PopupMenuItem(
            value: _PaperAction.stop,
            child: ListTile(
                leading: Icon(Icons.playlist_remove_rounded),
                title: Text('Not needed for this person'),
                contentPadding: EdgeInsets.zero)),
    ];
    if (items.isEmpty) return const SizedBox(width: 12);
    return PopupMenuButton<_PaperAction>(
      tooltip: 'More for $name',
      icon: const Icon(Icons.more_vert_rounded, color: AppColors.textSecondary),
      itemBuilder: (_) => items,
      onSelected: (action) async {
        final r = resident;
        final unavailable = {...r.papersUnavailable};
        var needed = [...r.papersNeeded];
        String done;
        switch (action) {
          case _PaperAction.unavailable:
            final why = await _askWhy(context, name);
            if (why == null) return;
            unavailable[name] = why;
            done = 'Marked $name as not available';
          case _PaperAction.neededAgain:
            unavailable.remove(name);
            done = '$name is on the to-do list again';
          case _PaperAction.stop:
            needed = [for (final n in needed) if (n != name) n];
            unavailable.remove(name);
            done = 'Stopped asking for $name';
        }
        if (!context.mounted) return;
        await _savePapers(context, r, needed, unavailable, done);
      },
    );
  }
}

Future<void> _savePapers(BuildContext context, Resident r, List<String> needed,
    Map<String, String> unavailable, String done) async {
  try {
    await AppScope.read(context)
        .store
        .savePapers(r.id, needed: needed, unavailable: unavailable);
    showToast(r.displayName, title: done);
  } catch (e) {
    showToast('$e', title: 'Couldn’t update the papers', tone: ToastTone.error);
  }
}

/// Why a paper can't be had — kept so the next person doesn't chase it.
Future<String?> _askWhy(BuildContext context, String name) {
  return showAppSheet<String>(
    context,
    title: 'Why isn’t it available?',
    subtitle:
        'So nobody keeps chasing the $name. You can add it later if it turns up.',
    builder: (_) => const _WhyForm(),
  );
}

class _WhyForm extends StatefulWidget {
  const _WhyForm();
  @override
  State<_WhyForm> createState() => _WhyFormState();
}

class _WhyFormState extends State<_WhyForm> {
  static const _reasons = [
    'Never had one',
    'Lost',
    'Applied for — waiting',
    'Family has it',
    'Found on the street — no papers',
  ];
  final _why = TextEditingController();

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in _reasons)
              ChoiceChip(
                label: Text(r),
                selected: _why.text == r,
                onSelected: (_) => setState(() => _why.text = r),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _why,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Or write the reason'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _why.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _why.text.trim()),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: AppColors.forest,
            foregroundColor: AppColors.ivory,
            shape: const StadiumBorder(),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

Future<void> _trackAnother(
    BuildContext context, Resident r, List<PaperStatus> papers) async {
  final have = {for (final p in papers) p.type.name};
  final choices = [
    for (final t in docTypesFor(r))
      if (t.group != DocGroup.media && t.name != 'Other' && !have.contains(t.name))
        t
  ];
  if (choices.isEmpty) {
    showToast('Every kind of paper is already on the list.',
        tone: ToastTone.info);
    return;
  }
  final t = await showAppSheet<DocType>(
    context,
    title: 'Which paper should ${r.displayName} have?',
    subtitle: 'It joins the checklist until it is added.',
    builder: (sheet) =>
        DocTypeGrid(types: choices, onPick: (t) => Navigator.pop(sheet, t)),
  );
  if (t == null || !context.mounted) return;
  await _savePapers(context, r, [...r.papersNeeded, t.name],
      r.papersUnavailable, 'Added ${t.name} to the checklist');
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.fg, this.bg);
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      );
}

/// "today", "tomorrow", "in 12 days".
String _inDays(DateTime d) {
  final n = DateTime.now();
  final days = DateTime(d.year, d.month, d.day)
      .difference(DateTime(n.year, n.month, n.day))
      .inDays;
  return days <= 0 ? 'today' : days == 1 ? 'tomorrow' : 'in $days days';
}
