import 'dart:math';

import '../api/residents_api.dart' show ApiException;
import 'guest_visit.dart';

/// Dummy REST backend for guest visits (`/guests`). Behaves like a server:
/// latency, validation, pass numbers and receipt numbers.
class GuestsApi {
  GuestsApi({DateTime? now}) {
    final t = now ?? DateTime.now();
    for (final g in _seed(t)) {
      _db[g.id] = g;
    }
    _pass = _db.values
        .where((g) => g.checkIn != null && _sameDay(g.checkIn!, t))
        .fold(0, (m, g) => max(m, g.passNo));
  }

  final _db = <String, GuestVisit>{};
  final _rand = Random(7);
  int _seq = 100;
  int _pass = 0;
  int _receipt = 2417;

  Future<void> _latency() =>
      Future.delayed(Duration(milliseconds: 300 + _rand.nextInt(300)));

  String _id() => 'G-${_seq++}';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  GuestVisit _get(String id) =>
      _db[id] ?? (throw ApiException('Visit not found.'));

  /// GET /guests
  Future<List<GuestVisit>> list() async {
    await _latency();
    return _db.values.toList();
  }

  /// POST /guests (status: expected)
  Future<GuestVisit> book(GuestVisit g) async {
    await _latency();
    if (g.expectedAt == null) throw ApiException('Choose a date and time.');
    if (g.expectedAt!.isBefore(DateTime.now().subtract(const Duration(hours: 1)))) {
      throw ApiException('That time has already passed.');
    }
    final saved = GuestVisit(
      id: _id(),
      name: g.name,
      phone: g.phone,
      organisation: g.organisation,
      groupSize: g.groupSize,
      purpose: g.purpose,
      status: GuestStatus.expected,
      expectedAt: g.expectedAt,
      occasion: g.occasion,
      meal: g.meal,
      servings: g.servings,
      items: g.items,
      amount: g.amount,
      payMode: g.payMode,
      activity: g.activity,
      notes: g.notes,
    );
    return _db[saved.id] = saved;
  }

  /// POST /guests/walk-in (status: inHouse, pass issued)
  Future<GuestVisit> walkIn(GuestVisit g) async {
    await _latency();
    final saved = GuestVisit(
      id: _id(),
      passNo: ++_pass,
      name: g.name,
      phone: g.phone,
      organisation: g.organisation,
      groupSize: g.groupSize,
      purpose: g.purpose,
      status: GuestStatus.inHouse,
      checkIn: DateTime.now(),
      occasion: g.occasion,
      meal: g.meal,
      servings: g.servings,
      items: g.items,
      amount: g.amount,
      payMode: g.payMode,
      activity: g.activity,
      escort: g.escort,
      photoConsent: g.photoConsent,
      notes: g.notes,
    );
    return _db[saved.id] = saved;
  }

  /// PATCH /guests/:id/arrived
  Future<GuestVisit> arrive(String id,
      {required String escort, required bool photoConsent}) async {
    await _latency();
    final g = _get(id);
    if (g.status != GuestStatus.expected) {
      throw ApiException('This visit is not waiting to arrive.');
    }
    return _db[id] = g.copyWith(
      status: GuestStatus.inHouse,
      passNo: ++_pass,
      checkIn: DateTime.now(),
      escort: escort,
      photoConsent: photoConsent,
    );
  }

  /// PATCH /guests/:id/check-out — records what was actually given.
  Future<GuestVisit> checkOut(
    String id, {
    List<String>? items,
    int? amount,
    PayMode? payMode,
    int? servings,
    String notes = '',
  }) async {
    await _latency();
    final g = _get(id);
    if (g.status != GuestStatus.inHouse) {
      throw ApiException('${g.who} is not checked in.');
    }
    final paid = amount ?? g.amount;
    if (paid < 0) throw ApiException('Amount can’t be negative.');
    return _db[id] = g.copyWith(
      status: GuestStatus.done,
      checkOut: DateTime.now(),
      items: items,
      amount: paid,
      payMode: payMode,
      servings: servings,
      receiptNo: paid > 0 ? 'GBIT/26-27/${_receipt++}' : '',
      notes: [g.notes, notes].where((n) => n.trim().isNotEmpty).join(' · '),
    );
  }

  /// DELETE /guests/:id (booking cancelled)
  Future<GuestVisit> cancel(String id) async {
    await _latency();
    final g = _get(id);
    return _db[id] = g.copyWith(status: GuestStatus.cancelled);
  }

  Future<GuestVisit> markThanked(String id) async {
    final g = _get(id);
    return _db[id] = g.copyWith(thanked: true);
  }

  // ------------------------------------------------------------------ Seed

  static List<GuestVisit> _seed(DateTime now) {
    DateTime at(int dayOffset, int h, int m) =>
        DateTime(now.year, now.month, now.day + dayOffset, h, m);
    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));
    DateTime later(int minutes) {
      // Round to the next quarter hour so bookings look natural.
      final t = now.add(Duration(minutes: minutes));
      return DateTime(t.year, t.month, t.day, t.hour, (t.minute ~/ 15) * 15);
    }

    return [
      // In the house now
      GuestVisit(
        id: 'G-001',
        passNo: 3,
        name: 'Prof. Deepa Nair',
        phone: '9447012345',
        organisation: 'NSS Unit, SN College Kollam',
        groupSize: 18,
        purpose: GuestPurpose.volunteer,
        status: GuestStatus.inHouse,
        checkIn: ago(75),
        activity: 'Cleaning the elders’ block · songs after lunch',
        escort: 'Warden Bindu',
      ),
      GuestVisit(
        id: 'G-002',
        passNo: 4,
        name: 'Thomas Mathew',
        phone: '9846098765',
        groupSize: 2,
        purpose: GuestPurpose.donateItems,
        status: GuestStatus.inHouse,
        checkIn: ago(18),
        items: const ['Rice 50 kg', 'Bedsheets 20'],
        escort: 'Store keeper Raju',
      ),
      // Expected today
      GuestVisit(
        id: 'G-003',
        name: 'Sr. Lissy',
        phone: '9495011223',
        organisation: 'St. Mary’s School, Punalur',
        groupSize: 32,
        purpose: GuestPurpose.groupVisit,
        status: GuestStatus.expected,
        expectedAt: later(45),
        activity: 'Class 9 students · cultural programme',
      ),
      GuestVisit(
        id: 'G-004',
        name: 'Anitha Rajan',
        phone: '9061234567',
        groupSize: 5,
        purpose: GuestPurpose.celebrate,
        status: GuestStatus.expected,
        expectedAt: later(150),
        occasion: 'Daughter Meera’s 10th birthday',
        items: const ['Cake', 'Sweets for children'],
      ),
      // Done today
      GuestVisit(
        id: 'G-005',
        passNo: 1,
        name: 'Lakshmi Amma',
        phone: '9387654321',
        purpose: GuestPurpose.sponsorMeal,
        status: GuestStatus.done,
        checkIn: ago(390),
        checkOut: ago(330),
        meal: MealSlot.breakfast,
        servings: 1229,
        occasion: 'In memory of husband K. Raghavan',
        amount: 12000,
        payMode: PayMode.upi,
        receiptNo: 'GBIT/26-27/2415',
        thanked: true,
      ),
      GuestVisit(
        id: 'G-006',
        passNo: 2,
        name: 'Haris',
        phone: '9745001122',
        organisation: 'Friends of Pathanapuram',
        groupSize: 4,
        purpose: GuestPurpose.donateItems,
        status: GuestStatus.done,
        checkIn: ago(240),
        checkOut: ago(215),
        items: const ['Vegetables 30 kg', 'Coconut oil 10 L'],
      ),
      // Upcoming
      GuestVisit(
        id: 'G-007',
        name: 'Suresh Kumar',
        phone: '9447667788',
        organisation: 'Rotary Club Pathanapuram',
        groupSize: 12,
        purpose: GuestPurpose.sponsorMeal,
        status: GuestStatus.expected,
        expectedAt: at(1, 12, 30),
        meal: MealSlot.lunch,
        servings: 1229,
        occasion: 'Club’s 25th anniversary',
        amount: 18000,
        payMode: PayMode.upi,
      ),
      GuestVisit(
        id: 'G-008',
        name: 'Dr. Jacob Varghese',
        phone: '9847112233',
        organisation: 'Holy Cross Hospital',
        groupSize: 6,
        purpose: GuestPurpose.volunteer,
        status: GuestStatus.expected,
        expectedAt: at(2, 9, 30),
        activity: 'Free eye camp for elders',
      ),
      GuestVisit(
        id: 'G-009',
        name: 'Mini George',
        phone: '9020304050',
        organisation: 'Kerala Gramin Bank staff',
        groupSize: 9,
        purpose: GuestPurpose.donateItems,
        status: GuestStatus.expected,
        expectedAt: at(4, 15, 0),
        items: const ['Christmas gifts for children', 'Blankets 50'],
      ),
      // History
      GuestVisit(
        id: 'G-010',
        passNo: 5,
        name: 'Ramesh & Sindhu',
        phone: '9995554443',
        groupSize: 3,
        purpose: GuestPurpose.sponsorMeal,
        status: GuestStatus.done,
        checkIn: at(-1, 19, 0),
        checkOut: at(-1, 20, 10),
        meal: MealSlot.dinner,
        servings: 1229,
        occasion: 'Wedding anniversary',
        amount: 15000,
        payMode: PayMode.cheque,
        receiptNo: 'GBIT/26-27/2412',
        thanked: true,
      ),
      GuestVisit(
        id: 'G-011',
        passNo: 2,
        name: 'Fathima Beevi',
        phone: '9656123456',
        purpose: GuestPurpose.donateMoney,
        status: GuestStatus.done,
        checkIn: at(-2, 11, 15),
        checkOut: at(-2, 11, 40),
        amount: 5001,
        payMode: PayMode.cash,
        receiptNo: 'GBIT/26-27/2409',
      ),
      GuestVisit(
        id: 'G-012',
        passNo: 1,
        name: 'Arun',
        phone: '9400111222',
        purpose: GuestPurpose.enquiry,
        status: GuestStatus.done,
        checkIn: at(-3, 10, 30),
        checkOut: at(-3, 11, 5),
        notes: 'Asked about admitting his uncle (dementia)',
      ),
    ];
  }
}
