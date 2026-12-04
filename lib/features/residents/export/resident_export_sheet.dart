import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/icon_badge.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import 'resident_record_pdf.dart';

/// "Full record (PDF)" — pick what goes in, then save, print or share it.
/// Care team only (the screen hides the button for everyone else, and the
/// database won't hand health records to other roles anyway).
Future<void> showResidentExportSheet(BuildContext context, Resident r) =>
    showAppSheet<void>(
      context,
      title: 'Full record',
      subtitle: '${r.isMinor ? r.displayName : r.fullName} · a PDF to save, print or share',
      builder: (_) => _ExportForm(resident: r),
    );

class _ExportForm extends StatefulWidget {
  const _ExportForm({required this.resident});

  final Resident resident;

  @override
  State<_ExportForm> createState() => _ExportFormState();
}

class _ExportFormState extends State<_ExportForm> {
  // Children's photos stay out unless someone chooses to add them.
  late final _show = RecordSections(photo: !widget.resident.isMinor);
  final _shareKey = GlobalKey();

  static String _d2(int n) => n.toString().padLeft(2, '0');

  Future<void> _make() async {
    final app = AppScope.read(context);
    final r = widget.resident;
    final me = app.auth.current;
    final now = DateTime.now();
    final dosesFrom = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 30));

    final (trips, appointments, doses) =
        await app.care.api.historyOf(r.id, dosesFrom: dosesFrom);
    final bytes = await residentRecordPdf(
      ResidentRecord(
        resident: r,
        trips: trips,
        appointments: appointments,
        doses: doses,
        dosesFrom: dosesFrom.isBefore(r.admittedOn) ? r.admittedOn : dosesFrom,
        preparedBy: me?.name ?? 'Thanal',
        preparedRole: app.auth.role.label,
        house: 'Gandhibhavan International Trust',
      ),
      _show,
    );

    // Everything about a resident is signed — so is taking a copy.
    try {
      await app.store.logJourney(
          r.id,
          'Full record exported',
          'A PDF of the full record was made in Thanal.');
    } catch (_) {}

    final safeName = r.fullName.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
    final file =
        'Thanal-record-${r.id}-$safeName-${now.year}-${_d2(now.month)}-${_d2(now.day)}.pdf';
    if (!mounted) return;
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    final bounds =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    Navigator.of(context).pop();
    await Printing.sharePdf(bytes: bytes, filename: file, bounds: bounds);
    showToast('Saved to their Journey that you made a copy.',
        title: 'Record ready');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = widget.resident;
    final docs = r.attachments.length;

    Widget option(String title, String subtitle, bool value,
            ValueChanged<bool> set) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SwitchRow(
            title: title,
            subtitle: subtitle,
            value: value,
            onChanged: (v) => setState(() => set(v)),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.sage,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            children: [
              const IconBadge(
                  icon: Icons.picture_as_pdf_rounded,
                  size: 46,
                  iconSize: 24,
                  background: Colors.white,
                  foreground: AppColors.forest),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Everything from admission to today — personal details, health, medicines, hospital trips, family, documents and every Journey entry.',
                  style: text.bodyMedium?.copyWith(color: AppColors.charcoal),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('WHAT TO INCLUDE', style: text.labelSmall),
        const SizedBox(height: 8),
        option(
            'Photo',
            r.isMinor
                ? 'Off for children — protect their identity'
                : (r.hasPhoto ? 'On the first page' : 'No photo on file'),
            _show.photo,
            (v) => _show.photo = v),
        option(
            'Health',
            r.activeConditions.isEmpty
                ? 'Allergies, conditions and care goals'
                : '${r.activeConditions.length} condition${r.activeConditions.length == 1 ? '' : 's'}, allergies, care goals',
            _show.health, (v) => _show.health = v),
        option(
            'Medicines',
            r.currentMedicines.isEmpty
                ? 'The chart and 30-day dose record'
                : '${r.currentMedicines.length} on the chart · dose record for 30 days',
            _show.medicines,
            (v) => _show.medicines = v),
        if (r.vitalsHistory.isNotEmpty)
          option('Vitals', '${r.vitalsHistory.length} readings',
              _show.vitals, (v) => _show.vitals = v),
        option('Hospital & appointments', 'Every trip and booking',
            _show.hospital, (v) => _show.hospital = v),
        option('Family & visits',
            '${r.approvedVisitors.length} approved · ${r.visits.length} visit${r.visits.length == 1 ? '' : 's'}',
            _show.family, (v) => _show.family = v),
        option('Documents list', docs == 0 ? 'None yet' : '$docs on file (names and dates)',
            _show.documents, (v) => _show.documents = v),
        option('Journey', '${r.timeline.length} entries, newest first',
            _show.journey, (v) => _show.journey = v),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.attentionSoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline_rounded,
                  size: 18, color: AppColors.attention),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Confidential. Every page says so, and their Journey will show that you made a copy.',
                  style: text.bodySmall?.copyWith(color: AppColors.charcoal),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        KeyedSubtree(
          key: _shareKey,
          child: AsyncButton(
            key: const ValueKey('export-make-pdf'),
            label: 'Make PDF',
            icon: Icons.picture_as_pdf_rounded,
            onPressed: () async {
              try {
                await _make();
              } catch (e) {
                throw e is String ? e : 'Couldn’t make the PDF. Please try again.';
              }
            },
          ),
        ),
      ],
    );
  }
}
