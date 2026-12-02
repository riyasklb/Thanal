import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart' show PdfGoogleFonts;

import '../../../data/auth/account.dart';
import 'activity_kinds.dart';
import 'activity_parts.dart' show clock, longDay;

/// The activity log as a printable report: what the screen shows now
/// (period and filters applied), newest first, grouped by day.
Future<Uint8List> activityReportPdf({
  required List<ActivityEntry> entries,
  required String period,
  required String filters,
  required String preparedBy,
}) async {
  pw.Font? regular, bold, serif;
  try {
    regular = await PdfGoogleFonts.notoSansRegular();
    bold = await PdfGoogleFonts.notoSansBold();
    serif = await PdfGoogleFonts.playfairDisplayBold();
  } catch (_) {} // Offline: built-in font.
  String safe(String s) => regular == null ? s.replaceAll('₹', 'Rs. ') : s;

  pw.MemoryImage? emblem;
  try {
    final data = await rootBundle.load('assets/images/splash_emblem.png');
    emblem = pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {}

  const forest = PdfColor.fromInt(0xFF1E3D34);
  const gold = PdfColor.fromInt(0xFFC98A3D);
  const cream = PdfColor.fromInt(0xFFEFE9DD);
  const ivory = PdfColor.fromInt(0xFFF7F3EA);
  const ink = PdfColor.fromInt(0xFF1E293B);
  const soft = PdfColor.fromInt(0xFF64748B);
  const red = PdfColor.fromInt(0xFFB4433A);

  final people = {for (final e in entries) e.actorId ?? e.actorName}.length;
  final flagged = entries.where(isSensitive).length;
  final byArea = <ActivityArea, int>{};
  for (final e in entries) {
    byArea.update(ActivityArea.of(e), (v) => v + 1, ifAbsent: () => 1);
  }
  final areas = byArea.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final byDay = <DateTime, List<ActivityEntry>>{};
  for (final e in entries) {
    byDay
        .putIfAbsent(DateTime(e.at.year, e.at.month, e.at.day), () => [])
        .add(e);
  }

  final now = DateTime.now();
  final doc = pw.Document(title: 'Activity report', author: preparedBy);
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);

  pw.Widget stat(String v, String l) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: cream),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(v,
                  style: pw.TextStyle(
                      font: serif, fontSize: 20, color: forest)),
              pw.Text(l, style: const pw.TextStyle(fontSize: 9, color: soft)),
            ],
          ),
        ),
      );

  doc.addPage(pw.MultiPage(
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 30),
    header: (c) => c.pageNumber == 1
        ? pw.SizedBox()
        : pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 8),
            child: pw.Text('Activity report · $period',
                style: const pw.TextStyle(fontSize: 8.5, color: soft))),
    footer: (c) => pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
            'From the Thanal activity log — entries can’t be changed. Contains names: share only within the trust.',
            style: const pw.TextStyle(fontSize: 7.5, color: soft)),
        pw.Text('${c.pageNumber} / ${c.pagesCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: soft)),
      ],
    ),
    build: (c) => [
      // ------------------------------------------------------- title
      pw.Container(
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(
            color: forest, borderRadius: pw.BorderRadius.circular(12)),
        child: pw.Row(
          children: [
            if (emblem != null) ...[
              pw.Image(emblem, width: 40, height: 40),
              pw.SizedBox(width: 12),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Activity report',
                      style: pw.TextStyle(
                          font: serif, fontSize: 22, color: ivory)),
                  pw.Text('Gandhibhavan · $period',
                      style: const pw.TextStyle(fontSize: 10, color: ivory)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Prepared ${longDay(now)}, ${clock(now)}',
                    style: const pw.TextStyle(fontSize: 8.5, color: ivory)),
                pw.Text('by $preparedBy',
                    style: const pw.TextStyle(fontSize: 8.5, color: ivory)),
              ],
            ),
          ],
        ),
      ),
      if (filters.isNotEmpty) ...[
        pw.SizedBox(height: 8),
        pw.Text('Showing only: $filters',
            style: pw.TextStyle(
                fontSize: 9, color: gold, fontWeight: pw.FontWeight.bold)),
      ],
      pw.SizedBox(height: 12),
      pw.Row(children: [
        stat('${entries.length}', 'actions'),
        stat('$people', people == 1 ? 'person' : 'people'),
        stat(areas.isEmpty ? '—' : areas.first.key.short, 'busiest area'),
        stat('$flagged', 'worth a look'),
      ]),
      if (areas.isNotEmpty) ...[
        pw.SizedBox(height: 10),
        pw.Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in areas)
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: pw.BoxDecoration(
                  color: cream, borderRadius: pw.BorderRadius.circular(10)),
              child: pw.Text('${a.key.label} · ${a.value}',
                  style: const pw.TextStyle(fontSize: 8.5, color: ink)),
            ),
        ]),
      ],
      pw.SizedBox(height: 14),
      if (entries.isEmpty)
        pw.Text('Nothing was recorded for this period.',
            style: const pw.TextStyle(fontSize: 11, color: soft)),
      // -------------------------------------------------------- days
      for (final MapEntry(key: day, value: list) in byDay.entries) ...[
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 6, bottom: 4),
          child: pw.Text(
              '${longDay(day).toUpperCase()} · ${list.length} action${list.length == 1 ? '' : 's'}',
              style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: gold,
                  letterSpacing: 0.6)),
        ),
        pw.Table(
          columnWidths: const {
            0: pw.FixedColumnWidth(48),
            1: pw.FlexColumnWidth(2.2),
            2: pw.FlexColumnWidth(4),
            3: pw.FlexColumnWidth(2),
          },
          border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: cream, width: 0.6)),
          children: [
            for (final e in list)
              pw.TableRow(
                verticalAlignment: pw.TableCellVerticalAlignment.top,
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 5),
                    child: pw.Text(clock(e.at),
                        style: const pw.TextStyle(fontSize: 8.5, color: soft)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.fromLTRB(0, 5, 6, 5),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(e.action,
                            style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: isSensitive(e) ? red : ink)),
                        pw.Text(ActivityArea.of(e).label,
                            style:
                                const pw.TextStyle(fontSize: 7.5, color: soft)),
                      ],
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.fromLTRB(0, 5, 6, 5),
                    child: pw.Text(safe(e.detail.isEmpty ? '—' : e.detail),
                        style: const pw.TextStyle(fontSize: 8.5, color: ink)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 5),
                    child: pw.Text(
                        [
                          e.actorName,
                          if (e.actorRole != null) e.actorRole!.label,
                        ].join(' · '),
                        style: const pw.TextStyle(fontSize: 8.5, color: soft)),
                  ),
                ],
              ),
          ],
        ),
      ],
    ],
  ));
  return doc.save();
}
