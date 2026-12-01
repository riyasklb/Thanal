/// Which stretch of time the Overview numbers cover.
///
/// Comparisons are always like for like: "this week" on a Tuesday afternoon
/// is compared with last Monday to last Tuesday afternoon — never with the
/// whole of last week, which would make every Monday look like a collapse.
enum OverviewPeriod {
  today('Today', 'today', 'yesterday by this time', 'yesterday'),
  week('This week', 'this week', 'this time last week', 'last week'),
  month('This month', 'this month', 'this time last month', 'last month');

  const OverviewPeriod(this.label, this.phrase, this.comparedTo, this.previousName);

  /// "This week"
  final String label;

  /// "this week" (in a sentence)
  final String phrase;

  /// "this time last week"
  final String comparedTo;

  /// "last week" (the whole of it)
  final String previousName;

  /// When this period began.
  DateTime start(DateTime now) => switch (this) {
        today => DateTime(now.year, now.month, now.day),
        week => DateTime(now.year, now.month, now.day - (now.weekday - 1)),
        month => DateTime(now.year, now.month),
      };

  /// When the previous period began.
  DateTime previousStart(DateTime now) {
    final s = start(now);
    return switch (this) {
      today => DateTime(s.year, s.month, s.day - 1),
      week => DateTime(s.year, s.month, s.day - 7),
      month => DateTime(s.year, s.month - 1),
    };
  }

  /// The same stretch of the previous period, up to the same point in it:
  /// yesterday until this hour, last week until this weekday and hour,
  /// last month until this date (or its last day, if shorter).
  (DateTime, DateTime) sameStretchBefore(DateTime now) {
    final s = start(now);
    final ps = previousStart(now);
    var pe = ps.add(now.difference(s));
    if (pe.isAfter(s)) pe = s;
    return (ps, pe);
  }

  /// The whole previous period.
  (DateTime, DateTime) wholePrevious(DateTime now) =>
      (previousStart(now), start(now));

  /// Buckets for the little trend lines, oldest first and ending with the
  /// current (unfinished) one: 14 days, 8 weeks or 12 months.
  List<(DateTime, DateTime)> buckets(DateTime now) {
    final s = start(now);
    final out = <(DateTime, DateTime)>[];
    switch (this) {
      case today:
        for (var i = 13; i >= 0; i--) {
          final a = DateTime(s.year, s.month, s.day - i);
          out.add((a, DateTime(a.year, a.month, a.day + 1)));
        }
      case week:
        for (var i = 7; i >= 0; i--) {
          final a = DateTime(s.year, s.month, s.day - 7 * i);
          out.add((a, DateTime(a.year, a.month, a.day + 7)));
        }
      case month:
        for (var i = 11; i >= 0; i--) {
          final a = DateTime(s.year, s.month - i);
          out.add((a, DateTime(a.year, a.month + 1)));
        }
    }
    return out;
  }

  /// What the trend line spans, for screen readers and tooltips.
  String get trendSpan => switch (this) {
        today => 'last 14 days',
        week => 'last 8 weeks',
        month => 'last 12 months',
      };
}

bool inRange(DateTime t, DateTime from, DateTime to) =>
    !t.isBefore(from) && t.isBefore(to);

/// " · up 20% on this time last week" — or nothing when there's nothing
/// fair to compare with.
String compareText(num now, num before, OverviewPeriod p) {
  if (before <= 0) return '';
  final pct = ((now - before) * 100 / before).round();
  if (pct == 0) return ' · same as ${p.comparedTo}';
  return ' · ${pct > 0 ? 'up' : 'down'} ${pct.abs()}% on ${p.comparedTo}';
}
