import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart' show PdfGoogleFonts;

import '../../../data/care/care_models.dart';
import '../../../data/models.dart';

/// Which parts of the record go into the PDF.
class RecordSections {
  RecordSections({
    this.photo = true,
    this.health = true,
    this.medicines = true,
    this.vitals = true,
    this.hospital = true,
    this.family = true,
    this.documents = true,
    this.journey = true,
  });

  bool photo, health, medicines, vitals, hospital, family, documents, journey;
}

/// Everything that goes into one resident's full record.
class ResidentRecord {
  const ResidentRecord({
    required this.resident,
    required this.trips,
    required this.appointments,
    required this.doses,
    required this.dosesFrom,
    required this.preparedBy,
    required this.preparedRole,
    required this.house,
    this.bedLabel,
  });

  final Resident resident;
  final List<HospitalTrip> trips;
  final List<CareAppointment> appointments;
  final List<DoseRecord> doses;
  final DateTime dosesFrom;
  final String preparedBy;
  final String preparedRole;
  final String house;
  final String? bedLabel;
}

// --------------------------------------------------------------- formatting

const _mon = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
String _date(DateTime d) => '${d.day} ${_mon[d.month - 1]} ${d.year}';
String _clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String _dateTime(DateTime d) => '${_date(d)}, ${_clock(d)}';
String _tod(int h, int m) {
  final hh = h % 12 == 0 ? 12 : h % 12;
  return m == 0
      ? '$hh ${h < 12 ? 'AM' : 'PM'}'
      : '$hh:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

String _stay(DateTime from, DateTime to) {
  final days = DateTime(to.year, to.month, to.day)
      .difference(DateTime(from.year, from.month, from.day))
      .inDays;
  if (days < 1) return 'Today';
  if (days < 60) return '$days day${days == 1 ? '' : 's'}';
  final months = days ~/ 30;
  if (months < 24) return '$months months';
  final y = days ~/ 365;
  final m = (days % 365) ~/ 30;
  return m == 0 ? '$y years' : '$y yr $m mo';
}

String _exitLabel(String? k) => switch (k) {
      'family' => 'Went home with family',
      'transferred' => 'Transferred',
      'recovered' => 'Discharged — recovered',
      'passed' => 'Passed away',
      'absconded' => 'Left without telling us',
      _ => 'Left the home',
    };

// -------------------------------------------------------------------- build

/// The resident's full record as an A4 PDF — every section the care team
/// keeps, from admission to today. Confidential: every page says so.
Future<Uint8List> residentRecordPdf(
    ResidentRecord rec, RecordSections show) async {
  pw.Font? regular, bold, heading, malayalam;
  try {
    regular = await PdfGoogleFonts.notoSansRegular();
    bold = await PdfGoogleFonts.notoSansBold();
    heading = await PdfGoogleFonts.manropeExtraBold();
  } catch (_) {} // Offline: built-in font.
  try {
    malayalam = await PdfGoogleFonts.notoSansMalayalamRegular();
  } catch (_) {}

  // The built-in font only has Latin-1: swap the few characters it lacks.
  String t(String s) => regular != null
      ? s
      : s
          .replaceAll('’', "'")
          .replaceAll('‘', "'")
          .replaceAll('“', '"')
          .replaceAll('”', '"')
          .replaceAll('—', '-')
          .replaceAll('–', '-')
          .replaceAll('→', '->')
          .replaceAll('₹', 'Rs. ')
          .replaceAll('•', '·');

  pw.MemoryImage? emblem;
  try {
    final data = await rootBundle.load('assets/images/splash_emblem.png');
    emblem = pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {}

  final r = rec.resident;
  pw.MemoryImage? photo;
  if (show.photo && r.hasPhoto) {
    try {
      final res = await http
          .get(Uri.parse(r.photoUrl!))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) photo = pw.MemoryImage(res.bodyBytes);
    } catch (_) {}
  }

  const forest = PdfColor.fromInt(0xFF1E3D34);
  const green = PdfColor.fromInt(0xFF2F5D50);
  const gold = PdfColor.fromInt(0xFFC98A3D);
  const goldDeep = PdfColor.fromInt(0xFF9E5917);
  const sand = PdfColor.fromInt(0xFFF5E6CF);
  const sage = PdfColor.fromInt(0xFFDDE8E2);
  const cream = PdfColor.fromInt(0xFFEFE9DD);
  const ivory = PdfColor.fromInt(0xFFF7F3EA);
  const ink = PdfColor.fromInt(0xFF1E293B);
  const soft = PdfColor.fromInt(0xFF475569);
  const faint = PdfColor.fromInt(0xFF64748B);
  const red = PdfColor.fromInt(0xFFB0472F);
  const redSoft = PdfColor.fromInt(0xFFF6E2DA);

  final now = DateTime.now();
  final until = r.leftOn ?? now;
  final doc = pw.Document(
    title: 'Full record · ${r.fullName}',
    author: rec.preparedBy,
    creator: 'Thanal',
    subject: 'Confidential resident record',
  );
  final theme = pw.ThemeData.withFont(
    base: regular,
    bold: bold,
    fontFallback: [if (malayalam != null) malayalam],
  );

  // ------------------------------------------------------------ helpers

  pw.Widget section(String title, {String? note}) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 18, bottom: 8),
        padding: const pw.EdgeInsets.only(bottom: 5),
        decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: gold, width: 1.2))),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.Text(t(title),
                  style:
                      pw.TextStyle(font: heading, fontSize: 14, color: forest)),
            ),
            if (note != null)
              pw.Text(t(note),
                  style: const pw.TextStyle(fontSize: 8.5, color: faint)),
          ],
        ),
      );

  pw.Widget none(String s) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Text(t(s),
            style: pw.TextStyle(
                fontSize: 9.5, color: faint, fontStyle: pw.FontStyle.italic)),
      );

  pw.Widget label(String s) => pw.Text(t(s.toUpperCase()),
      style: pw.TextStyle(
          fontSize: 7, color: faint, letterSpacing: 0.6, fontWeight: pw.FontWeight.bold));

  pw.Widget field(String l, String v, {PdfColor? color}) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 7),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            label(l),
            pw.SizedBox(height: 1.5),
            pw.Text(t(v.trim().isEmpty ? '—' : v),
                style: pw.TextStyle(fontSize: 10, color: color ?? ink)),
          ],
        ),
      );

  /// Two-column grid of fields.
  pw.Widget grid(List<(String, String)> items, {int cols = 3}) {
    final rows = <pw.TableRow>[];
    for (var i = 0; i < items.length; i += cols) {
      rows.add(pw.TableRow(children: [
        for (var j = i; j < i + cols; j++)
          j < items.length
              ? pw.Padding(
                  padding: const pw.EdgeInsets.only(right: 10),
                  child: field(items[j].$1, items[j].$2))
              : pw.SizedBox(),
      ]));
    }
    return pw.Table(children: rows);
  }

  pw.Widget table(
    List<String> headers,
    List<List<String>> rows, {
    Map<int, pw.TableColumnWidth>? widths,
    Set<int> boldCols = const {0},
    PdfColor? Function(int row)? rowColor,
  }) =>
      pw.Table(
        columnWidths: widths,
        border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: cream, width: 0.6)),
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: sage),
            repeat: true,
            children: [
              for (final h in headers)
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(6, 5, 6, 5),
                  child: pw.Text(t(h.toUpperCase()),
                      style: pw.TextStyle(
                          fontSize: 7,
                          color: forest,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.5)),
                ),
            ],
          ),
          for (var i = 0; i < rows.length; i++)
            pw.TableRow(
              decoration: pw.BoxDecoration(
                  color: rowColor?.call(i) ??
                      (i.isOdd ? const PdfColor.fromInt(0xFFFBF9F4) : null)),
              verticalAlignment: pw.TableCellVerticalAlignment.top,
              children: [
                for (var c = 0; c < rows[i].length; c++)
                  pw.Padding(
                    padding: const pw.EdgeInsets.fromLTRB(6, 4.5, 6, 4.5),
                    child: pw.Text(t(rows[i][c].isEmpty ? '—' : rows[i][c]),
                        style: pw.TextStyle(
                            fontSize: 8.5,
                            color: ink,
                            fontWeight: boldCols.contains(c)
                                ? pw.FontWeight.bold
                                : pw.FontWeight.normal)),
                  ),
              ],
            ),
        ],
      );

  pw.Widget chip(String s, PdfColor bg, PdfColor fg) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: pw.BoxDecoration(
            color: bg, borderRadius: pw.BorderRadius.circular(9)),
        child: pw.Text(t(s),
            style: pw.TextStyle(
                fontSize: 8.5, color: fg, fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget stat(String v, String l) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: cream),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                alignment: pw.Alignment.centerLeft,
                child: pw.Text(t(v),
                    maxLines: 1,
                    style: pw.TextStyle(
                        font: heading, fontSize: 16, color: forest)),
              ),
              pw.Text(t(l), style: const pw.TextStyle(fontSize: 8, color: soft)),
            ],
          ),
        ),
      );

  // ------------------------------------------------------------ numbers

  final current = r.currentMedicines;
  final past = r.pastMedicines;
  final conditions = r.activeConditions;
  final pastConditions = [for (final c in r.conditions) if (!c.active) c];
  final visits = [...r.visits]..sort((a, b) => b.checkIn.compareTo(a.checkIn));
  final vitals = [...r.vitalsHistory]
    ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
  final journey = [...r.timeline]..sort((a, b) => b.at.compareTo(a.at));
  final docs = [...r.attachments]..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  // Doses in the last 30 days, per medicine.
  final perMed = <String, Map<DoseState, int>>{};
  for (final d in rec.doses) {
    perMed.putIfAbsent(d.medName, () => {}).update(d.state, (v) => v + 1,
        ifAbsent: () => 1);
  }

  final minor = r.isMinor;
  final bed = rec.bedLabel ?? r.room;

  // ------------------------------------------------------------------ page

  doc.addPage(pw.MultiPage(
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(34, 30, 34, 30),
    header: (c) => c.pageNumber == 1
        ? pw.SizedBox()
        : pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.only(bottom: 4),
            decoration: const pw.BoxDecoration(
                border:
                    pw.Border(bottom: pw.BorderSide(color: cream, width: 0.8))),
            child: pw.Row(children: [
              pw.Expanded(
                child: pw.Text(t('${r.fullName} · Register ${r.id}'),
                    style: pw.TextStyle(
                        fontSize: 8.5,
                        color: forest,
                        fontWeight: pw.FontWeight.bold)),
              ),
              pw.Text(t('Full record · ${_date(now)}'),
                  style: const pw.TextStyle(fontSize: 8, color: faint)),
            ]),
          ),
    footer: (c) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
              t(minor
                  ? 'CONFIDENTIAL · Child’s record — identity protected. Do not share outside Gandhibhavan.'
                  : 'CONFIDENTIAL · Resident record from Thanal. Share only with people caring for them.'),
              style: pw.TextStyle(
                  fontSize: 7.5, color: red, fontWeight: pw.FontWeight.bold)),
          pw.Text('${c.pageNumber} / ${c.pagesCount}',
              style: const pw.TextStyle(fontSize: 7.5, color: faint)),
        ],
      ),
    ),
    build: (c) => [
      // ============================================================ cover
      pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: pw.BoxDecoration(
          gradient: const pw.LinearGradient(colors: [forest, green]),
          borderRadius: pw.BorderRadius.circular(12),
        ),
        child: pw.Row(
          children: [
            if (emblem != null) ...[
              pw.Image(emblem, width: 42, height: 42),
              pw.SizedBox(width: 12),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('FULL RESIDENT RECORD',
                      style: pw.TextStyle(
                          fontSize: 8,
                          letterSpacing: 1.4,
                          color: const PdfColor.fromInt(0xFFF5D97A),
                          fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 2),
                  pw.Text(t(rec.house),
                      style: pw.TextStyle(
                          font: heading, fontSize: 17, color: ivory)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(t('Prepared ${_dateTime(now)}'),
                    style: const pw.TextStyle(fontSize: 8.5, color: ivory)),
                pw.Text(t('by ${rec.preparedBy} (${rec.preparedRole})'),
                    style: const pw.TextStyle(fontSize: 8.5, color: ivory)),
              ],
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 16),

      // ========================================================= identity
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 92,
            height: 110,
            decoration: pw.BoxDecoration(
              color: sand,
              borderRadius: pw.BorderRadius.circular(10),
              image: photo == null
                  ? null
                  : pw.DecorationImage(image: photo, fit: pw.BoxFit.cover),
            ),
            alignment: pw.Alignment.center,
            child: photo != null
                ? null
                : pw.Text(
                    r.fullName
                        .split(' ')
                        .where((p) => p.isNotEmpty)
                        .take(2)
                        .map((p) => p[0].toUpperCase())
                        .join(),
                    style: pw.TextStyle(
                        font: heading, fontSize: 30, color: goldDeep)),
          ),
          pw.SizedBox(width: 16),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(t(r.fullName),
                    style:
                        pw.TextStyle(font: heading, fontSize: 24, color: ink)),
                pw.SizedBox(height: 3),
                pw.Text(
                    t('${r.dobApproximate ? 'About ' : ''}${r.ageOn(until)} years · ${r.gender} · ${r.careType.singular}'),
                    style: const pw.TextStyle(fontSize: 11, color: soft)),
                pw.SizedBox(height: 8),
                pw.Wrap(spacing: 6, runSpacing: 6, children: [
                  chip('Register ${r.id}', sage, forest),
                  chip(r.status.label,
                      r.status == ResidentStatus.present ? sage : sand,
                      r.status == ResidentStatus.present ? forest : goldDeep),
                  if (r.bloodGroup.trim().isNotEmpty)
                    chip('Blood ${r.bloodGroup}', redSoft, red),
                  if (minor) chip('Child — identity protected', sand, goldDeep),
                ]),
                if (r.allergies.isNotEmpty) ...[
                  pw.SizedBox(height: 8),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8, vertical: 5),
                    decoration: pw.BoxDecoration(
                        color: redSoft,
                        borderRadius: pw.BorderRadius.circular(6)),
                    child: pw.Text(
                        t('ALLERGIES: ${r.allergies.join(', ')}'),
                        style: pw.TextStyle(
                            fontSize: 9.5,
                            color: red,
                            fontWeight: pw.FontWeight.bold)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 14),
      pw.Row(children: [
        stat(_stay(r.admittedOn, until), r.hasLeft ? 'stayed with us' : 'with us'),
        stat('${current.length}', 'current medicines'),
        stat('${conditions.length}', 'health conditions'),
        stat('${r.visits.length}', 'family visits'),
        stat('${rec.trips.length}', 'hospital trips'),
      ]),

      section('Personal details'),
      grid([
        ('Full name', r.fullName),
        ('Date of birth',
            r.dobApproximate ? 'About ${r.dateOfBirth.year}' : _date(r.dateOfBirth)),
        ('Gender', r.gender),
        ('Care type', r.careType.singular),
        ('Native place', r.nativePlace),
        ('Language', r.language),
        ('Admitted on', _date(r.admittedOn)),
        ('Room & bed', bed),
        ('Case worker', r.caseWorker),
        ('Mobility', r.mobility.label),
        ('Food', r.diet),
        ('Blood group', r.bloodGroup),
      ]),
      if (r.hasLeft)
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 4),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
              color: cream, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Text(
              t('${_exitLabel(r.exitKind)}${r.leftOn == null ? '' : ' on ${_date(r.leftOn!)}'}'
                  '${r.exitNotes.trim().isEmpty ? '' : ' · ${r.exitNotes.trim()}'}'),
              style: pw.TextStyle(
                  fontSize: 10, color: ink, fontWeight: pw.FontWeight.bold)),
        ),

      // =========================================================== health
      if (show.health) ...[
        section('Health', note: '${conditions.length} active · ${pastConditions.length} resolved'),
        if (r.conditions.isEmpty)
          none('No medical conditions recorded.')
        else
          table(
            ['Condition', 'Severity', 'Since', 'Status', 'Notes'],
            [
              for (final c in [...conditions, ...pastConditions])
                [
                  c.name,
                  c.severity.label,
                  _date(c.since),
                  c.active ? 'Active' : 'Resolved',
                  c.notes,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2.4),
              1: pw.FlexColumnWidth(1.1),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(3),
            },
          ),
        if (r.goals.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          label('Care goals'),
          pw.SizedBox(height: 4),
          for (final g in r.goals)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 5),
              child: pw.Row(children: [
                pw.Expanded(
                    child: pw.Text(t(g.title),
                        style: const pw.TextStyle(fontSize: 9.5, color: ink))),
                pw.Container(
                  width: 120,
                  height: 6,
                  decoration: pw.BoxDecoration(
                      color: cream, borderRadius: pw.BorderRadius.circular(3)),
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Container(
                    width: 120 * g.progress.clamp(0, 1).toDouble(),
                    height: 6,
                    decoration: pw.BoxDecoration(
                        color: green, borderRadius: pw.BorderRadius.circular(3)),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Text('${(g.progress * 100).round()}%',
                    style: const pw.TextStyle(fontSize: 9, color: soft)),
              ]),
            ),
        ],
      ],

      // ======================================================== medicines
      if (show.medicines) ...[
        section('Medicines', note: '${current.length} current · ${past.length} stopped or finished'),
        if (current.isEmpty)
          none('No medicines on the chart right now.')
        else
          table(
            ['Medicine', 'When', 'How', 'For · prescribed by', 'Course'],
            [
              for (final m in current)
                [
                  '${m.label}${m.form == MedicineForm.tablet ? '' : ' (${m.form.label.toLowerCase()})'}',
                  m.asNeeded
                      ? 'When needed (SOS)'
                      : m.times.map((x) => _tod(x.hour, x.minute)).join(', '),
                  m.instructions,
                  [m.purpose, m.prescribedBy].where((x) => x.trim().isNotEmpty).join(' · '),
                  m.endOn == null
                      ? 'Since ${_date(m.startOn)}'
                      : '${_date(m.startOn)} → ${_date(m.endOn!)}',
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.8),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(2.2),
              4: pw.FlexColumnWidth(1.8),
            },
          ),
        if (past.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          label('Stopped and finished'),
          pw.SizedBox(height: 4),
          table(
            ['Medicine', 'From', 'Until', 'Why it stopped'],
            [
              for (final m in past)
                [
                  m.label,
                  _date(m.startOn),
                  _date(m.stoppedOn ?? m.endOn ?? m.startOn),
                  m.stoppedOn != null
                      ? (m.stopReason.isEmpty ? 'Stopped' : m.stopReason)
                      : 'Course finished',
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2.4),
              1: pw.FlexColumnWidth(1.3),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(3),
            },
          ),
        ],
        pw.SizedBox(height: 10),
        label('Medicine record · since ${_date(rec.dosesFrom)}'),
        pw.SizedBox(height: 4),
        if (perMed.isEmpty)
          none('No doses recorded in this period.')
        else
          table(
            ['Medicine', 'Given', 'Refused', 'Held', 'Missed'],
            [
              for (final e in perMed.entries)
                [
                  e.key,
                  '${e.value[DoseState.given] ?? 0}',
                  '${e.value[DoseState.refused] ?? 0}',
                  '${e.value[DoseState.held] ?? 0}',
                  '${e.value[DoseState.missed] ?? 0}',
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1),
              2: pw.FlexColumnWidth(1),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(1),
            },
          ),
      ],

      // =========================================================== vitals
      if (show.vitals && vitals.isNotEmpty) ...[
        section('Vitals', note: vitals.length > 40
            ? 'Latest 40 of ${vitals.length} readings'
            : '${vitals.length} reading${vitals.length == 1 ? '' : 's'}'),
        table(
          ['Taken', 'BP', 'Sugar', 'Pulse', 'SpO₂', 'Weight', 'By'],
          [
            for (final v in vitals.take(40))
              [
                _dateTime(v.takenAt),
                v.bloodPressure == '—' ? '' : v.bloodPressure,
                v.sugar == null ? '' : '${v.sugar}',
                v.pulse == null ? '' : '${v.pulse}',
                v.spo2 == null ? '' : '${v.spo2}%',
                v.weight == null ? '' : '${v.weight} kg',
                v.takenBy,
              ],
          ],
          widths: const {
            0: pw.FlexColumnWidth(2.4),
            1: pw.FlexColumnWidth(1.1),
            2: pw.FlexColumnWidth(1),
            3: pw.FlexColumnWidth(1),
            4: pw.FlexColumnWidth(1),
            5: pw.FlexColumnWidth(1.1),
            6: pw.FlexColumnWidth(1.6),
          },
          boldCols: const {},
        ),
      ],

      // ================================================ hospital & doctors
      if (show.hospital) ...[
        section('Hospital trips', note: '${rec.trips.length} in total'),
        if (rec.trips.isEmpty)
          none('No hospital trips.')
        else
          table(
            ['Hospital', 'Why', 'Went', 'Back', 'Outcome'],
            [
              for (final h in rec.trips)
                [
                  '${h.hospital}${h.urgent ? ' (urgent)' : ''}',
                  h.reason,
                  _date(h.leftAt),
                  h.returnedAt == null
                      ? 'Still there'
                      : '${_date(h.returnedAt!)} · ${h.daysAway(now)} d',
                  h.outcome,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.6),
              4: pw.FlexColumnWidth(2.4),
            },
          ),
        section('Appointments', note: '${rec.appointments.length} in total'),
        if (rec.appointments.isEmpty)
          none('No appointments recorded.')
        else
          table(
            ['When', 'What', 'Where · with', 'Status', 'Outcome'],
            [
              for (final a in rec.appointments)
                [
                  _dateTime(a.at),
                  a.label,
                  [a.place, a.withWhom].where((x) => x.trim().isNotEmpty).join(' · '),
                  a.status.label,
                  a.outcome.isNotEmpty ? a.outcome : a.notes,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.8),
              1: pw.FlexColumnWidth(1.8),
              2: pw.FlexColumnWidth(2.2),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(2.4),
            },
            rowColor: (i) => rec.appointments[i].status == AppointmentStatus.missed
                ? redSoft
                : null,
          ),
      ],

      // ============================================================ legal
      if (r.legal != null) ...[
        section('Legal & custody'),
        grid([
          ('Authority', r.legal!.authority),
          ('Case number', r.legal!.caseNumber),
          ('Status', r.legal!.status),
          ('Next hearing', _date(r.legal!.nextHearing)),
          ('Guardian', r.legal!.guardian ?? ''),
        ]),
      ],

      // =================================================== family & visits
      if (show.family) ...[
        section('Family & approved visitors',
            note: '${r.approvedVisitors.length} approved'),
        if (r.approvedVisitors.isEmpty)
          none('No approved visitors yet.')
        else
          table(
            ['Name', 'Relation', 'Phone', 'ID checked', 'Approved'],
            [
              for (final v in r.approvedVisitors)
                [
                  '${v.name}${v.isGuardian ? ' (guardian)' : ''}',
                  v.relation,
                  v.phoneLast4.isEmpty ? '' : '•••• ${v.phoneLast4}',
                  v.idProof == IdProof.none
                      ? 'Not verified'
                      : '${v.idProof.label}${v.idLast4.isEmpty ? '' : ' ••${v.idLast4}'}',
                  _date(v.approvedOn),
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(1.8),
              4: pw.FlexColumnWidth(1.3),
            },
          ),
        section('Visits', note: '${visits.length} in total'),
        if (visits.isEmpty)
          none('No visits recorded.')
        else
          table(
            ['When', 'Visitor', 'Relation', 'Why', 'Stayed'],
            [
              for (final v in visits)
                [
                  _dateTime(v.checkIn),
                  v.visitorName,
                  v.relation,
                  v.purpose.label,
                  v.checkOut == null
                      ? 'Here now'
                      : _dur(v.checkOut!.difference(v.checkIn)),
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(1.4),
              4: pw.FlexColumnWidth(1.1),
            },
          ),
        if (r.belongings.isNotEmpty) ...[
          section('Belongings kept for them'),
          pw.Wrap(spacing: 6, runSpacing: 6, children: [
            for (final b in r.belongings) chip(b, cream, ink),
          ]),
        ],
      ],

      // ======================================================== documents
      if (show.documents) ...[
        section('Documents on file', note: '${docs.length} kept in Thanal'),
        if (docs.isEmpty)
          none('No documents uploaded yet.')
        else
          table(
            ['Document', 'Type', 'Dated', 'Expires', 'Added'],
            [
              for (final d in docs)
                [
                  d.label,
                  d.category,
                  d.docDate == null ? '' : _date(d.docDate!),
                  d.expiresOn == null
                      ? ''
                      : '${_date(d.expiresOn!)}${d.expiredOn(now) ? ' (expired)' : ''}',
                  _date(d.addedAt),
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(2.6),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.5),
              4: pw.FlexColumnWidth(1.3),
            },
          ),
        if (r.papersNeeded.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
                color: sand, borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Text(
                t('Still to collect: ${r.papersNeeded.join(', ')}'),
                style: pw.TextStyle(
                    fontSize: 9,
                    color: goldDeep,
                    fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ],

      // ========================================================== journey
      if (show.journey) ...[
        section('Journey', note: '${journey.length} entries, newest first'),
        if (journey.isEmpty)
          none('Nothing recorded yet.')
        else
          table(
            ['When', 'What happened', 'Details'],
            [
              for (final j in journey)
                [_dateTime(j.at), j.title, j.detail],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.7),
              1: pw.FlexColumnWidth(2.2),
              2: pw.FlexColumnWidth(4.4),
            },
          ),
      ],

      // ======================================================= sign-off
      pw.SizedBox(height: 26),
      pw.Row(children: [
        for (final who in ['Prepared by', 'Checked by (Manager)'])
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.only(right: 24),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(height: 26),
                  pw.Container(height: 0.8, color: faint),
                  pw.SizedBox(height: 3),
                  pw.Text(
                      t(who == 'Prepared by'
                          ? '$who · ${rec.preparedBy}'
                          : '$who · name & signature'),
                      style: const pw.TextStyle(fontSize: 8.5, color: soft)),
                  pw.Text(t('Date: ____________'),
                      style: const pw.TextStyle(fontSize: 8.5, color: soft)),
                ],
              ),
            ),
          ),
      ]),
    ],
  ));

  return doc.save();
}

String _dur(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return m == 0 ? '$h hr' : '$h hr $m min';
}
