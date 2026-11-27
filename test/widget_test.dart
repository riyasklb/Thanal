import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thanal/core/theme/app_theme.dart';
import 'package:thanal/core/utils/formatters.dart';
import 'package:thanal/data/care_repository.dart';
import 'package:thanal/data/models.dart';
import 'package:thanal/features/residents/widgets/resident_tile.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Formatters', () {
    test('Indian rupee grouping', () {
      expect(Formatters.inr(999), '₹999');
      expect(Formatters.inr(18000), '₹18,000');
      expect(Formatters.inr(125000), '₹1,25,000');
    });

    test('relative day', () {
      final now = DateTime(2026, 11, 27, 10);
      expect(Formatters.relativeDay(DateTime(2026, 11, 27, 8), now: now),
          'Today');
      expect(Formatters.relativeDay(DateTime(2026, 11, 26), now: now),
          'Yesterday');
      expect(Formatters.relativeDay(DateTime(2026, 11, 24), now: now),
          '24 Nov');
    });
  });

  group('Care data', () {
    final repo = CareRepository(now: DateTime(2026, 11, 27));

    test('children are shown as first name + initial', () {
      final child =
          repo.residents().firstWhere((r) => r.careType == CareType.children);
      expect(child.displayName, matches(RegExp(r'^\w+ \w\.$')));
    });

    test('adults are shown by full name', () {
      final elder =
          repo.residents().firstWhere((r) => r.careType == CareType.elders);
      expect(elder.displayName, elder.fullName);
    });

    test('every resident belongs to a known home', () {
      final ids = CareRepository.homes.map((h) => h.id).toSet();
      expect(repo.residents().every((r) => ids.contains(r.homeId)), isTrue);
    });
  });

  testWidgets('Resident tile shows protected name and status', (tester) async {
    final repo = CareRepository(now: DateTime(2026, 11, 27));
    final hospitalised = repo
        .residents()
        .firstWhere((r) => r.status == ResidentStatus.hospital);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: ResidentTile(resident: hospitalised)),
    ));
    expect(find.text(hospitalised.displayName), findsOneWidget);
    expect(find.text('In hospital'), findsOneWidget);
  });
}
