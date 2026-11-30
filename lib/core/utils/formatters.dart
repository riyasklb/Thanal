/// Small, dependency-free formatters for the prototype.
abstract final class Formatters {
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "Today", "Yesterday", or "24 Nov".
  static String relativeDay(DateTime date, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    final d = _dateOnly(date);
    final diff = today.difference(d).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff == -1) return 'Tomorrow';
    // Within the coming week, the weekday reads better than a date.
    if (diff < -1 && diff > -7) return dayDate(date);
    return '${date.day} ${_months[date.month - 1]}';
  }

  /// "9:42 AM"
  static String time(DateTime date) {
    final h = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final m = date.minute.toString().padLeft(2, '0');
    return '$h:$m ${date.hour < 12 ? 'AM' : 'PM'}';
  }

  static String timeOfDay(int hour, int minute) =>
      time(DateTime(2000, 1, 1, hour, minute));

  /// "4 yrs", "7 months", "12 days" since [date].
  static String since(DateTime date, {DateTime? now}) {
    final days = (now ?? DateTime.now()).difference(date).inDays;
    if (days >= 365) {
      final y = days ~/ 365;
      return '$y yr${y == 1 ? '' : 's'}';
    }
    if (days >= 30) {
      final m = days ~/ 30;
      return '$m month${m == 1 ? '' : 's'}';
    }
    return '$days day${days == 1 ? '' : 's'}';
  }

  /// Indian digit grouping: 125000 → "1,25,000".
  static String inr(int amount) {
    final s = amount.toString();
    if (s.length <= 3) return '₹$s';
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '₹${parts.join(',')},$last3';
  }

  /// Short, for big figures on cards: under a lakh in full ("₹45,000"),
  /// then lakh and crore the Indian way — "₹1.5 L", "₹1.02 Cr".
  static String inrShort(int amount) {
    String trim(double v) {
      final t = v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
      return t.contains('.')
          ? t.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
          : t;
    }

    if (amount >= 10000000) return '₹${trim(amount / 10000000)} Cr';
    if (amount >= 100000) return '₹${trim(amount / 100000)} L';
    return inr(amount);
  }

  /// In words, as on a cheque or receipt: 150000 → "one lakh fifty thousand".
  static String inWords(int n) {
    if (n == 0) return 'zero';
    const ones = [
      '', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight',
      'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
      'sixteen', 'seventeen', 'eighteen', 'nineteen',
    ];
    const tens = [
      '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy',
      'eighty', 'ninety',
    ];
    String upTo99(int x) => x < 20
        ? ones[x]
        : '${tens[x ~/ 10]}${x % 10 == 0 ? '' : '-${ones[x % 10]}'}';
    String upTo999(int x) => [
          if (x >= 100) '${ones[x ~/ 100]} hundred',
          if (x % 100 != 0) upTo99(x % 100),
        ].join(' ');

    final parts = <String>[];
    final crore = n ~/ 10000000;
    final lakh = n % 10000000 ~/ 100000;
    final thousand = n % 100000 ~/ 1000;
    final rest = n % 1000;
    // Above 99 crore the crore count reads like any number ("one hundred crore").
    if (crore > 0) parts.add('${crore > 99 ? inWords(crore) : upTo99(crore)} crore');
    if (lakh > 0) parts.add('${upTo99(lakh)} lakh');
    if (thousand > 0) parts.add('${upTo99(thousand)} thousand');
    if (rest > 0) parts.add(upTo999(rest));
    return parts.join(' ');
  }

  /// 1246 → "1,246"
  static String number(int v) {
    final s = v.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  /// "Friday, 27 November"
  static String longDate(DateTime d) {
    const days = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday',
      'Friday', 'Saturday', 'Sunday',
    ];
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July',
      'August', 'September', 'October', 'November', 'December',
    ];
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
  }

  /// "in 25 min", "in 2 hr", "now"
  static String until(DateTime t, {DateTime? now}) {
    final m = t.difference(now ?? DateTime.now()).inMinutes;
    if (m <= 0) return 'now';
    if (m < 60) return 'in $m min';
    final h = m ~/ 60;
    final r = m % 60;
    return r == 0 ? 'in $h hr' : 'in $h hr $r min';
  }

  /// "2 hours ago", "Yesterday", "3 days ago"
  static String ago(DateTime t, {DateTime? now}) {
    final d = (now ?? DateTime.now()).difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} hour${d.inHours == 1 ? '' : 's'} ago';
    if (d.inDays == 1) return 'Yesterday';
    return '${d.inDays} days ago';
  }

  static const weekdaysShort = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
  static const monthsShort = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];

  /// "2 Dec"
  static String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  /// "2 Dec 2024"
  /// "Nov"
  static String month(DateTime d) => _months[d.month - 1];

  static String fullDate(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  /// "Tue, 2 Dec"
  static String dayDate(DateTime d) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
  }

  /// "1 hr 20 min", "35 min"
  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h == 0) return '${d.inMinutes.clamp(1, 59)} min';
    return m == 0 ? '$h hr' : '$h hr $m min';
  }

  static String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
