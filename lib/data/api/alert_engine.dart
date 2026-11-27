import '../../core/utils/formatters.dart';
import '../models.dart';

/// The "AI alerts" service (prototype).
///
/// Today this runs transparent clinical-style checks over each resident's
/// records; the API boundary (`ResidentsApi.analyse`) is where a real model
/// can be plugged in later without touching the UI. Every alert carries the
/// evidence that triggered it, so staff can verify before acting.
abstract final class AlertEngine {
  static const _allergyMap = {
    'penicillin': ['amoxicillin', 'ampicillin', 'augmentin', 'penicillin'],
    'sulfa': ['sulfamethoxazole', 'co-trimoxazole', 'septran', 'sulfasalazine'],
    'aspirin': ['aspirin', 'ecosprin'],
    'nsaid': ['ibuprofen', 'diclofenac', 'naproxen'],
  };

  static List<AiAlert> analyse(Resident r, DateTime now) {
    final out = <AiAlert>[];
    AiAlert alert(AlertKind kind, AlertSeverity sev, String title,
            String message, List<String> evidence) =>
        AiAlert(
          id: '${kind.name}-${r.id}',
          residentId: r.id,
          kind: kind,
          severity: sev,
          title: title,
          message: message,
          evidence: evidence,
          createdAt: now,
        );

    // 1. Allergy ↔ medicine conflict
    for (final allergy in r.allergies) {
      final key = _allergyMap.keys.firstWhere(
          (k) => allergy.toLowerCase().contains(k),
          orElse: () => '');
      if (key.isEmpty) continue;
      for (final m in r.medications) {
        if (_allergyMap[key]!.any((d) => m.name.toLowerCase().contains(d))) {
          out.add(alert(
            AlertKind.allergyConflict,
            AlertSeverity.critical,
            'Possible allergy conflict',
            '${m.name} may react with ${r.firstName}’s $allergy allergy. '
                'Hold the next dose and confirm with the doctor.',
            [
              'Allergy on record: $allergy',
              'Prescribed: ${m.name} ${m.dose}${m.purpose == null ? '' : ' (${m.purpose})'}',
            ],
          ));
        }
      }
    }

    final present = r.status == ResidentStatus.present;
    final h = r.vitalsHistory;

    if (present && h.isNotEmpty) {
      final last = h.last;

      // 2. Low oxygen
      if (last.spo2 != null && last.spo2! < 94) {
        out.add(alert(
          AlertKind.lowOxygen,
          last.spo2! < 92 ? AlertSeverity.critical : AlertSeverity.high,
          'Low oxygen level',
          'SpO₂ read ${last.spo2}% ${_when(last.takenAt, now)}. Recheck now and inform the duty doctor if it stays below 94%.',
          [
            'Latest SpO₂: ${last.spo2}% (${_date(last.takenAt)})',
            if (h.length > 1) 'Usual range: ${_range(h.take(h.length - 1).map((v) => v.spo2))}%',
          ],
        ));
      }

      // 3. Rising blood pressure
      final sys = h.map((v) => v.systolic).whereType<int>().toList();
      if (sys.length >= 8) {
        final recent = _avg(sys.sublist(sys.length - 3));
        final before = _avg(sys.sublist(sys.length - 10 < 0 ? 0 : sys.length - 10, sys.length - 3));
        final rise = recent - before;
        if (rise >= 10 || sys.last >= 150) {
          out.add(alert(
            AlertKind.bloodPressure,
            sys.last >= 160 ? AlertSeverity.high : AlertSeverity.medium,
            'Blood pressure rising',
            'Systolic BP has climbed over the last few days to ${last.bloodPressure}. '
                'Check salt intake and medicine timing; review with the doctor.',
            [
              'Last 3 days average: ${recent.round()} mmHg',
              'Previous week average: ${before.round()} mmHg (+${rise.round()})',
              'Latest reading: ${last.bloodPressure}',
            ],
          ));
        }
      }

      // 4. High sugar
      final sugars = h.map((v) => v.sugar).whereType<int>().toList();
      if (sugars.length >= 3) {
        final high = sugars.sublist(sugars.length - 3).where((s) => s >= 180).length;
        if (high >= 2) {
          out.add(alert(
            AlertKind.bloodSugar,
            AlertSeverity.medium,
            'Blood sugar running high',
            '$high of the last 3 readings were above 180 mg/dL. '
                'Review diet and diabetes medicines.',
            ['Last 3 readings: ${sugars.sublist(sugars.length - 3).join(', ')} mg/dL'],
          ));
        }
      }

      // 5. Weight loss
      final weights = h.where((v) => v.weight != null).toList();
      if (weights.length >= 2) {
        final first = weights.first;
        final drop = first.weight! - weights.last.weight!;
        final days = weights.last.takenAt.difference(first.takenAt).inDays;
        if (drop >= 2 && days <= 45) {
          out.add(alert(
            AlertKind.weightLoss,
            AlertSeverity.medium,
            'Unplanned weight loss',
            '${r.firstName} has lost ${drop.toStringAsFixed(1)} kg in $days days. '
                'Check appetite, meals eaten and mood.',
            [
              '${_date(first.takenAt)}: ${first.weight} kg',
              '${_date(weights.last.takenAt)}: ${weights.last.weight} kg',
            ],
          ));
        }
      }

      // 6. Vitals overdue
      final age = now.difference(last.takenAt).inDays;
      if (age >= 3) {
        out.add(alert(
          AlertKind.vitalsOverdue,
          AlertSeverity.low,
          'Vitals overdue',
          'No vitals recorded for $age days.',
          ['Last recorded: ${_date(last.takenAt)} by ${last.takenBy}'],
        ));
      }
    }

    // 7. No visitors
    if (present && r.approvedVisitors.isNotEmpty) {
      final last = r.lastVisit;
      final days = last == null ? null : now.difference(last.checkIn).inDays;
      if (days == null || days >= 45) {
        out.add(alert(
          AlertKind.noVisitors,
          AlertSeverity.low,
          'No visitors for a while',
          days == null
              ? 'No visits recorded yet. A call from family could lift ${r.firstName}’s day.'
              : 'Last visit was $days days ago. Consider calling ${r.approvedVisitors.first.name}.',
          [
            if (last != null) 'Last visit: ${_date(last.checkIn)} — ${last.visitorName}',
            '${r.approvedVisitors.length} approved visitor${r.approvedVisitors.length == 1 ? '' : 's'} on file',
          ],
        ));
      }
    }

    // 8. Birthday
    final d = r.daysToBirthday(now);
    if (d <= 7) {
      out.add(alert(
        AlertKind.birthday,
        AlertSeverity.info,
        d == 0 ? 'Birthday today 🎂' : 'Birthday in $d day${d == 1 ? '' : 's'}',
        d == 0
            ? '${r.firstName} turns ${r.ageOn(now)} today. Plan a small celebration!'
            : '${r.firstName} turns ${r.ageOn(now) + 1}. Plan a small celebration.',
        ['Date of birth: ${_date(r.dateOfBirth)}${r.dobApproximate ? ' (approx.)' : ''}'],
      ));
    }

    out.sort((a, b) => a.severity.rank.compareTo(b.severity.rank));
    return out;
  }

  static double _avg(List<int> v) => v.reduce((a, b) => a + b) / v.length;

  static String _range(Iterable<int?> values) {
    final v = values.whereType<int>().toList()..sort();
    return v.isEmpty ? '—' : '${v.first}–${v.last}';
  }

  static const _m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static String _date(DateTime d) => '${d.day} ${_m[d.month - 1]} ${d.year}';

  static String _when(DateTime t, DateTime now) {
    final days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(t.year, t.month, t.day))
        .inDays;
    if (days == 0) return 'today at ${Formatters.time(t)}';
    if (days == 1) return 'yesterday';
    return '$days days ago';
  }
}
