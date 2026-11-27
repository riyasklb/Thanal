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

  static String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
