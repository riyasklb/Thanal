/// A donor who came in person today on one of their special days
/// (`public.donors_here_today`). Shown to everyone in the bell panel.
class SpecialVisit {
  const SpecialVisit({
    required this.visitId,
    required this.donorId,
    required this.who,
    required this.checkIn,
    required this.stillHere,
    required this.days,
  });

  final String visitId;
  final String donorId;
  final String who;
  final DateTime checkIn;
  final bool stillHere;

  /// What is special today, e.g. birthday, "Son Arjun’s birthday".
  final List<SpecialDay> days;

  static final _sombre = RegExp(
      r'memorial|remembrance|death|passed|ormma|shraddh|sraddh|chaatham|in memory',
      caseSensitive: false);

  /// Days to celebrate (not memorials), in order.
  List<SpecialDay> get happy =>
      [for (final d in days) if (!(d.kind == 'remember' && _sombre.hasMatch(d.title))) d];

  /// A day of remembrance — be gentle, don't wish.
  bool get sombre => happy.length < days.length;

  String get emoji => switch (happy.firstOrNull?.kind) {
        null => '🕯️',
        'birthday' || 'family' => '🎂',
        'anniversary' => '💐',
        _ => '✨',
      };

  /// "birthday (58)", "wedding anniversary", "Son Arjun’s birthday".
  String get what {
    final f = happy.firstOrNull;
    if (f == null) return 'a day of remembrance';
    final n = f.turning;
    return switch (f.kind) {
      'birthday' => n == null ? f.title : '${f.title} ($n)',
      'anniversary' => n == null ? f.title : '${f.title} ($n years)',
      _ => f.title,
    };
  }

  static SpecialVisit fromRow(Map<String, dynamic> r) => SpecialVisit(
        visitId: '${r['visit_id']}',
        donorId: '${r['donor_id']}',
        who: (r['who'] as String?)?.trim().isNotEmpty == true ? (r['who'] as String).trim() : 'A donor',
        checkIn: DateTime.parse(r['check_in'] as String).toLocal(),
        stillHere: r['still_here'] as bool? ?? false,
        days: [
          for (final o in (r['occasions'] as List? ?? const []).cast<Map<String, dynamic>>())
            SpecialDay(
              kind: o['kind'] as String? ?? 'remember',
              title: o['title'] as String? ?? '',
              turning: (o['turning'] as num?)?.toInt(),
            ),
        ],
      );
}

class SpecialDay {
  const SpecialDay({required this.kind, required this.title, this.turning});

  /// birthday · anniversary · family · remember
  final String kind;
  final String title;
  final int? turning;
}
