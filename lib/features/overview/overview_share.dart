import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/toast.dart';

/// Today's numbers for the trustees — counts only. No resident names, no
/// health details, no donor names: safe to forward in a WhatsApp group.
class DailySummary {
  DailySummary({
    required this.at,
    required this.periodLabel,
    required this.periodPhrase,
    required this.residents,
    required this.inHospital,
    required this.onLeave,
    required this.admitted,
    required this.bedsTotal,
    required this.bedsFree,
    required this.buildings,
    required this.hereNow,
    required this.visits,
    required this.money,
    required this.gifts,
    required this.donors,
    required this.newDonors,
    required this.staff,
    required this.departments,
    required this.comingUp,
    required this.preparedBy,
    required this.showMoney,
  });

  final DateTime at;
  final String periodLabel;
  final String periodPhrase;
  final int residents, inHospital, onLeave, admitted;

  /// Null when rooms aren't set up (or not visible to this role).
  final int? bedsTotal, bedsFree;

  /// (building, beds, in use, free)
  final List<(String, int, int, int)> buildings;
  final int hereNow, visits, money, gifts, donors, newDonors, staff, departments;

  /// (when, what) — house events in the next 7 days.
  final List<(DateTime, String)> comingUp;
  final String preparedBy;
  final bool showMoney;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static String _when(DateTime d) => '${_days[d.weekday - 1]} ${Formatters.shortDate(d)}';

  /// The WhatsApp message (WhatsApp shows *bold* and _italic_).
  String get message {
    final b = StringBuffer()
      ..writeln('*Gandhibhavan today* — ${Formatters.longDate(at)} ${at.year}')
      ..writeln('_Thanal summary · ${periodLabel.toLowerCase()}_')
      ..writeln()
      ..writeln('🏠 *Residents in care: $residents*')
      ..writeln('    $inHospital in hospital · $onLeave on leave'
          '${admitted > 0 ? ' · $admitted admitted $periodPhrase' : ''}');
    if (bedsTotal != null) {
      b.writeln('🛏 *Beds: $bedsFree free* of $bedsTotal');
    }
    b
      ..writeln('🚪 *In the house now: $hereNow*')
      ..writeln('    $visits visit${visits == 1 ? '' : 's'} $periodPhrase');
    if (showMoney) {
      b
        ..writeln('💛 *Received $periodPhrase: ${Formatters.inr(money)}*')
        ..writeln('    $gifts gift${gifts == 1 ? '' : 's'}'
            '${newDonors > 0 ? ' · $newDonors new donor${newDonors == 1 ? '' : 's'}' : ''}'
            ' · $donors donors in all');
    }
    b.writeln('👥 *Staff: $staff* in $departments departments');
    if (comingUp.isNotEmpty) {
      b
        ..writeln()
        ..writeln('📅 *Coming up*');
      for (final (day, what) in comingUp.take(5)) {
        b.writeln('    • ${_when(day)} — $what');
      }
    }
    b
      ..writeln()
      ..writeln('_Counts only — no health details._')
      ..write('_Sent from Thanal${AppInfo.label.isEmpty ? '' : ' · ${AppInfo.label}'}_');
    return b.toString();
  }

  String get fileName {
    final d = '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
    return 'Gandhibhavan-summary-$d.pdf';
  }

  // ------------------------------------------------------------------ PDF

  Future<Uint8List> pdf() async {
    // Fonts with the ₹ sign. If they can't be fetched (offline), fall back
    // to the built-in font and write "Rs." instead.
    pw.Font? regular, bold, serif;
    try {
      regular = await PdfGoogleFonts.notoSansRegular();
      bold = await PdfGoogleFonts.notoSansBold();
      serif = await PdfGoogleFonts.playfairDisplayBold();
    } catch (_) {}
    final rupee = regular != null;
    String inr(int v) {
      final s = Formatters.inr(v);
      return rupee ? s : s.replaceFirst('₹', 'Rs. ');
    }

    pw.MemoryImage? emblem;
    try {
      final data = await rootBundle.load('assets/images/splash_emblem.png');
      emblem = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {}

    const forest = PdfColor.fromInt(0xFF1E3D34);
    const green = PdfColor.fromInt(0xFF2F5D50);
    const gold = PdfColor.fromInt(0xFFC98A3D);
    const sun = PdfColor.fromInt(0xFFF5D97A);
    const ivory = PdfColor.fromInt(0xFFF7F3EA);
    const cream = PdfColor.fromInt(0xFFEFE9DD);
    const ink = PdfColor.fromInt(0xFF1E293B);
    const soft = PdfColor.fromInt(0xFF475569);

    final theme = pw.ThemeData.withFont(base: regular, bold: bold);
    final doc = pw.Document(title: 'Gandhibhavan today', author: preparedBy);

    pw.Widget stat(String value, String label, String detail) => pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: cream, width: 1),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(value,
                  style: const pw.TextStyle(
                      fontSize: 22, fontWeight: pw.FontWeight.bold, color: ink)),
              pw.SizedBox(height: 2),
              pw.Text(label,
                  style: const pw.TextStyle(
                      fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: ink)),
              pw.SizedBox(height: 2),
              pw.Text(detail, style: const pw.TextStyle(fontSize: 9, color: soft)),
            ],
          ),
        );

    final stats = <pw.Widget>[
      stat('$residents', 'Residents in care',
          '$inHospital in hospital · $onLeave on leave'),
      if (bedsTotal != null)
        stat('$bedsFree', 'Beds free', 'of $bedsTotal beds'),
      stat('$hereNow', 'In the house now',
          '$visits visit${visits == 1 ? '' : 's'} $periodPhrase'),
      if (showMoney)
        stat(inr(money), 'Received $periodPhrase',
            '$gifts gift${gifts == 1 ? '' : 's'}'),
      if (showMoney)
        stat('$donors', 'Donors',
            newDonors > 0 ? '$newDonors new $periodPhrase' : 'in all'),
      stat('$staff', 'Staff', '$departments departments'),
    ];

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      theme: theme,
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Header band
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              gradient: const pw.LinearGradient(colors: [forest, green]),
              borderRadius: pw.BorderRadius.circular(16),
            ),
            child: pw.Row(
              children: [
                if (emblem != null) ...[
                  pw.Image(emblem, width: 58, height: 58),
                  pw.SizedBox(width: 16),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                          '${Formatters.longDate(at)} ${at.year}'.toUpperCase(),
                          style: const pw.TextStyle(
                              fontSize: 9, color: sun, letterSpacing: 1.2)),
                      pw.SizedBox(height: 4),
                      pw.Text('Gandhibhavan today',
                          style: pw.TextStyle(
                              font: serif,
                              fontSize: 26,
                              fontWeight: pw.FontWeight.bold,
                              color: ivory)),
                      pw.SizedBox(height: 4),
                      pw.Text('Daily summary · $periodLabel',
                          style: const pw.TextStyle(fontSize: 10, color: ivory)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.GridView(
            crossAxisCount: 3,
            childAspectRatio: 0.62,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: stats,
          ),
          if (buildings.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text('Beds by building',
                style: pw.TextStyle(
                    font: serif,
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: ink)),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: ['Building', 'Beds', 'In use', 'Free'],
              data: [
                for (final (name, beds, used, free) in buildings)
                  [name, '$beds', '$used', free == 0 ? 'Full' : '$free'],
              ],
              border: null,
              headerStyle: const pw.TextStyle(
                  fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: ivory),
              headerDecoration: const pw.BoxDecoration(color: green),
              cellStyle: const pw.TextStyle(fontSize: 9.5, color: ink),
              rowDecoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: cream))),
              cellAlignments: {
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            ),
          ],
          if (comingUp.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text('Coming up',
                style: pw.TextStyle(
                    font: serif,
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: ink)),
            pw.SizedBox(height: 6),
            for (final (day, what) in comingUp.take(6))
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Row(
                  children: [
                    pw.Container(
                      width: 70,
                      child: pw.Text(_when(day),
                          style: const pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: gold)),
                    ),
                    pw.Expanded(
                        child: pw.Text(what,
                            style: const pw.TextStyle(fontSize: 10, color: ink))),
                  ],
                ),
              ),
          ],
          pw.Spacer(),
          pw.Divider(color: cream),
          pw.Text(
            'Prepared by $preparedBy at ${Formatters.time(at)} · Thanal'
            '${AppInfo.label.isEmpty ? '' : ' ${AppInfo.label.toLowerCase()}'}'
            ' · Counts only — no health details.',
            style: const pw.TextStyle(fontSize: 8.5, color: soft),
          ),
        ],
      ),
    ));
    return doc.save();
  }
}

/// The "Share today" sheet: a preview, then WhatsApp, PDF or copy.
Future<void> showShareSummary(BuildContext context, DailySummary s) =>
    showAppSheet<void>(
      context,
      title: 'Share today’s summary',
      subtitle: 'Counts only — no names or health details. Safe for the '
          'trustees’ group.',
      builder: (_) => _ShareSheet(summary: s),
    );

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.summary});
  final DailySummary summary;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  bool _making = false;
  final _pdfKey = GlobalKey();

  Future<void> _whatsapp() async {
    final uri = Uri.parse(
        'https://wa.me/?text=${Uri.encodeComponent(widget.summary.message)}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication)
        .catchError((_) => false);
    if (!ok) {
      showToast('Is WhatsApp installed? You can copy the text instead.',
          tone: ToastTone.warning);
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _pdf() async {
    setState(() => _making = true);
    try {
      final bytes = await widget.summary.pdf();
      // On iPad the share menu needs to know where to point.
      final box = _pdfKey.currentContext?.findRenderObject() as RenderBox?;
      final bounds = box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size;
      await Printing.sharePdf(
          bytes: bytes, filename: widget.summary.fileName, bounds: bounds);
    } catch (_) {
      showToast('Couldn’t make the PDF. Please try again.',
          tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.summary.message));
    showToast('Copied — paste it in any chat.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, MediaQuery.paddingOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A WhatsApp-like bubble so they see exactly what will be sent.
          Container(
            constraints: const BoxConstraints(maxHeight: 340),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F6DE),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFCFE8C2)),
            ),
            child: SingleChildScrollView(
              child: Text(
                widget.summary.message.replaceAll('*', '').replaceAll('_', ''),
                style: text.bodyMedium?.copyWith(
                    color: AppColors.charcoal, height: 1.45, fontSize: 13.5),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('share-whatsapp'),
                  onPressed: _whatsapp,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1FA855),
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 20),
                  label: const Text('WhatsApp'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: _pdfKey,
                  onPressed: _making ? null : _pdf,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forest,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  icon: _making
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.picture_as_pdf_rounded, size: 20),
                  label: Text(_making ? 'Making PDF…' : 'PDF'),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _copy,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    side: const BorderSide(color: AppColors.forest),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
