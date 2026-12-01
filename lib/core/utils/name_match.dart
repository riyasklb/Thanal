import 'dart:math' as math;

/// Finds names the way people actually type them in Kerala.
///
/// The same name is written many ways in English letters — Kunjikrishnan /
/// Kunhikrishnan, Sreedevi / Shreedevi, Thomas / Tomas, Mariyamma /
/// Mariamma, Kamalakshi / Kamalaxi. Plain "contains" misses all of these.
///
/// [key] turns a name into a simple sound-alike form (sh→s, th→t, nj/nh→n,
/// ee→i, double letters → one…), so different spellings of the same sound
/// become identical. [like] then compares those keys, allowing one small
/// slip (two for long names).
abstract final class NameMatch {
  // Order matters: two-letter sounds first, then single letters.
  static const _pairs = [
    ('zh', 'l'), ('nj', 'n'), ('nh', 'n'), ('ny', 'n'), ('ng', 'n'),
    ('sh', 's'), ('ck', 'k'), ('ch', 'c'), ('th', 't'), ('dh', 'd'),
    ('bh', 'b'), ('ph', 'f'), ('kh', 'k'), ('gh', 'g'), ('jh', 'j'),
    ('ee', 'i'), ('ea', 'i'), ('ie', 'i'), ('oo', 'u'), ('ou', 'u'),
    ('aa', 'a'), ('w', 'v'), ('q', 'k'), ('x', 'ks'), ('y', 'i'),
    ('z', 's'),
  ];

  static final _notLetter = RegExp('[^a-z]');
  static final _doubled = RegExp(r'([a-z])\1+');
  static final _silentH = RegExp(r'h\b');
  static final _spaces = RegExp(r'\s+');

  /// "Kunhikrishnan" → "kunikrisnan"; "Shreedevi Amma" → "sridevi ama".
  static String key(String s) {
    var t = s.toLowerCase().replaceAll(_notLetter, ' ');
    for (final (a, b) in _pairs) {
      t = t.replaceAll(a, b);
    }
    t = t.replaceAllMapped(_doubled, (m) => m[1]!);
    t = t.replaceAll(_silentH, '');
    return t.replaceAll(_spaces, ' ').trim();
  }

  /// Does [query] sound like (part of) [name]? Needs at least 3 letters.
  static bool like(String query, String name) {
    final q = key(query);
    if (q.replaceAll(' ', '').length < 3) return false;
    final n = key(name);
    if (n.contains(q)) return true;
    // Run-together names: "Gopalakrishnapillai" for "Gopalakrishnan Pillai".
    if (_close(q.replaceAll(' ', ''), n.replaceAll(' ', ''))) return true;
    // Every word typed must be close to some word of the name.
    final words = n.split(' ');
    return q.split(' ').every((a) => words.any((b) => _close(a, b)));
  }

  /// [a] (typed) is close to the start or the whole of [b].
  static bool _close(String a, String b) {
    if (b.startsWith(a)) return true;
    final allowed = a.length >= 8
        ? 2
        : a.length >= 4
            ? 1
            : 0;
    if (allowed == 0) return false;
    return distance(a, b, allowed) <= allowed ||
        distance(a, b.substring(0, math.min(b.length, a.length)), allowed) <=
            allowed;
  }

  /// Edit distance (letters added, removed or changed), giving up early
  /// once it is past [limit].
  static int distance(String a, String b, [int limit = 1 << 20]) {
    if ((a.length - b.length).abs() > limit) return limit + 1;
    var prev = List<int>.generate(b.length + 1, (j) => j);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      var best = i;
      for (var j = 1; j <= b.length; j++) {
        cur[j] = math.min(
          math.min(prev[j] + 1, cur[j - 1] + 1),
          prev[j - 1] + (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1),
        );
        best = math.min(best, cur[j]);
      }
      if (best > limit) return limit + 1;
      prev = cur;
    }
    return prev[b.length];
  }
}
