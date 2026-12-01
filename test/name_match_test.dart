import 'package:flutter_test/flutter_test.dart';
import 'package:thanal/core/utils/name_match.dart';

void main() {
  group('NameMatch.like finds other spellings', () {
    const same = [
      ('Kunhikrishnan', 'Kunjikrishnan'),
      ('kunhi', 'Kunjikrishnan'),
      ('Shreedevi', 'Sreedevi Amma'),
      ('Tomas', 'Thomas Kurian'),
      ('Mariamma', 'Mariyamma Joseph'),
      ('Gopalakrishnapillai', 'Gopalakrishnan Pillai'),
      ('Velayudan', 'Velayudhan'),
      ('Ponnama', 'Ponnamma'),
      ('Kamalaxi', 'Kamalakshi Amma'),
      ('Abdul Rashid', 'Abdul Rasheed'),
    ];
    for (final (q, name) in same) {
      test('$q → $name', () => expect(NameMatch.like(q, name), isTrue));
    }
  });

  group('…but not different people', () {
    const different = [
      ('Sarojini', 'Saramma Thomas'),
      ('Ammu', 'Kamalakshi Amma'),
      ('Leela', 'Lekha'),
      ('Anil', 'Arun Kumar'),
      ('Thankamma', 'Kamalakshi Amma'),
      ('ab', 'Abdul Rasheed'), // too short to guess
    ];
    for (final (q, name) in different) {
      test('$q ≠ $name', () => expect(NameMatch.like(q, name), isFalse));
    }
  });

  test('key makes spellings identical', () {
    expect(NameMatch.key('Kunhikrishnan'), NameMatch.key('Kunjikrishnan'));
    expect(NameMatch.key('Shreedevi'), NameMatch.key('Sreedevi'));
  });
}
