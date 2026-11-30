import 'package:flutter/foundation.dart';

/// How much of someone's birth date is known. Only a full date gives a
/// birthday — a year or a guessed age would put the cake on a made-up day.
enum DobKnown {
  date('Full date known'),
  year('Only the year'),
  age('Only an age (a guess)');

  const DobKnown(this.label);
  final String label;
}

/// What staff entered for the date of birth, before it is saved.
@immutable
class DobValue {
  const DobValue({
    this.known = DobKnown.date,
    this.date,
    this.year = '',
    this.age = '',
  });

  /// From a saved record: an exact date, or (when it was a guess) the age.
  factory DobValue.saved(DateTime dob, bool approximate) => approximate
      ? DobValue(known: DobKnown.age, age: '${ageOn(dob, DateTime.now())}')
      : DobValue(known: DobKnown.date, date: dob);

  final DobKnown known;
  final DateTime? date;
  final String year;
  final String age;

  DobValue copyWith({DobKnown? known, DateTime? date, String? year, String? age}) =>
      DobValue(
        known: known ?? this.known,
        date: date ?? this.date,
        year: year ?? this.year,
        age: age ?? this.age,
      );

  /// Saved with dob_approximate = true: no birthday is shown.
  bool get approximate => known != DobKnown.date;

  int? get _year {
    final y = int.tryParse(year.trim());
    final now = DateTime.now().year;
    return y == null || y < now - 120 || y > now ? null : y;
  }

  int? get _age {
    final a = int.tryParse(age.trim());
    return a == null || a > 120 ? null : a;
  }

  /// Age in whole years today (about, unless the full date is known).
  int? get ageYears {
    final now = DateTime.now();
    return switch (known) {
      DobKnown.date => date == null ? null : ageOn(date!, now),
      DobKnown.year => _year == null ? null : now.year - _year!,
      DobKnown.age => _age,
    };
  }

  /// The date to store. A year becomes 1 July of that year (half a year off
  /// at most); an age counts back from today.
  DateTime? toDate() {
    final now = DateTime.now();
    return switch (known) {
      DobKnown.date => date,
      DobKnown.year => _year == null ? null : DateTime(_year!, 7, 1),
      DobKnown.age =>
        _age == null ? null : DateTime(now.year - _age!, now.month, now.day),
    };
  }

  /// What stops a save, in words — null when fine.
  String? get problem => switch (known) {
        DobKnown.date => date == null ? 'Choose the date of birth.' : null,
        DobKnown.year => _year == null
            ? 'Enter the year of birth, e.g. ${DateTime.now().year - 70}.'
            : null,
        DobKnown.age => _age == null ? 'Enter the age — a guess is fine.' : null,
      };

  static int ageOn(DateTime dob, DateTime now) {
    var a = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      a--;
    }
    return a;
  }
}
