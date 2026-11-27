import 'dart:math';

import '../api/residents_api.dart' show ApiException;
import 'donor.dart';
import 'guest_visit.dart';

/// Dummy REST backend for guest visits (`/guests`). Behaves like a server:
/// latency, validation, pass numbers and receipt numbers.
class GuestsApi {
  GuestsApi({DateTime? now}) {
    final t = now ?? DateTime.now();
    for (final g in [..._seed(t), ..._pastRecord(t)]) {
      _db[g.id] = g;
    }
    for (final d in _seedDonors(t)) {
      _donors[d.id] = d;
    }
    _pass = _db.values
        .where((g) => g.checkIn != null && _sameDay(g.checkIn!, t))
        .fold(0, (m, g) => max(m, g.passNo));
  }

  final _db = <String, GuestVisit>{};
  final _donors = <String, Donor>{};
  int _donorSeq = 20;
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
      donorId: g.donorId,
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
      donorId: g.donorId,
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

  /// POST /donations — a gift that arrived without a visit.
  Future<GuestVisit> recordGift(GuestVisit g) async {
    await _latency();
    final money = g.purpose == GuestPurpose.donateMoney ||
        g.purpose == GuestPurpose.sponsorMeal;
    if (money && g.amount <= 0) throw ApiException('Enter the amount received.');
    if (g.purpose == GuestPurpose.donateItems && g.items.isEmpty) {
      throw ApiException('Add what was received.');
    }
    if (g.phone.isNotEmpty && g.phone.length != 10) {
      throw ApiException('Phone should be 10 digits.');
    }
    final at = g.checkIn ?? DateTime.now();
    final saved = GuestVisit(
      id: _id(),
      name: g.name.trim().isEmpty && g.organisation.trim().isEmpty
          ? 'Anonymous well-wisher'
          : g.name,
      phone: g.phone,
      organisation: g.organisation,
      purpose: g.purpose,
      status: GuestStatus.done,
      checkIn: at,
      checkOut: at,
      occasion: g.occasion,
      meal: g.meal,
      servings: g.servings,
      items: g.items,
      amount: g.amount,
      payMode: g.amount > 0 ? g.payMode : null,
      receiptNo: g.amount > 0 ? 'GBIT/26-27/${_receipt++}' : '',
      notes: g.notes,
      donorId: g.donorId,
      inPerson: false,
      reference: g.reference,
    );
    return _db[saved.id] = saved;
  }

  Future<GuestVisit> markThanked(String id) async {
    final g = _get(id);
    return _db[id] = g.copyWith(thanked: true);
  }

  // ---------------------------------------------------------------- Donors

  /// GET /donors
  Future<List<Donor>> listDonors() async {
    await _latency();
    return _donors.values.toList();
  }

  /// POST /donors or PUT /donors/:id — phone must be unique.
  Future<Donor> saveDonor(Donor d) async {
    await _latency();
    if (d.name.trim().length < 2 && d.organisation.trim().length < 2) {
      throw ApiException('Enter a name.');
    }
    if (d.phone.isNotEmpty && d.phone.length != 10) {
      throw ApiException('Phone should be 10 digits.');
    }
    if (d.phone.isNotEmpty) {
      final clash = _donors.values
          .where((o) => o.phone == d.phone && o.id != d.id)
          .firstOrNull;
      if (clash != null) {
        throw ApiException('${clash.who} already has a profile with this phone.');
      }
    }
    final saved = d.id.isEmpty
        ? Donor(
            id: 'D-${_donorSeq++}',
            name: d.name,
            kind: d.kind,
            since: DateTime.now(),
            phone: d.phone,
            organisation: d.organisation,
            place: d.place,
            email: d.email,
            tags: d.tags,
            remember: d.remember,
            notes: d.notes,
            okToContact: d.okToContact,
            anonymous: d.anonymous,
          )
        : d;
    return _donors[saved.id] = saved;
  }

  /// PATCH /guests/:id { donorId }
  Future<GuestVisit> linkDonor(String visitId, String donorId) async {
    await _latency();
    final g = _get(visitId);
    return _db[visitId] = g.copyWith(donorId: donorId);
  }

  // ------------------------------------------------------------------ Seed

  static List<Donor> _seedDonors(DateTime now) => [
        Donor(
          id: 'D-01',
          name: 'Lakshmi Amma',
          kind: DonorKind.person,
          since: DateTime(2023, 3, 14),
          phone: '9387654321',
          place: 'Punalur',
          tags: const ['Meal sponsor', 'Every year'],
          remember: const [
            RememberDate(label: 'Husband K. Raghavan’s memorial', month: 3, day: 14),
          ],
          notes: 'Prefers breakfast. Comes with her grandson. Likes to serve the elders herself.',
        ),
        Donor(
          id: 'D-02',
          name: 'Suresh Kumar',
          kind: DonorKind.organisation,
          since: DateTime(2021, 8, 2),
          phone: '9447667788',
          organisation: 'Rotary Club Pathanapuram',
          place: 'Pathanapuram',
          email: 'rotary.ptpm@example.org',
          tags: const ['Meal sponsor', 'Organisation', 'Events'],
          remember: const [
            RememberDate(label: 'Club anniversary lunch', month: 11, day: 28),
          ],
          notes: 'Sponsors lunch on the club anniversary and Onam. Needs 80G receipt in the club’s name.',
        ),
        Donor(
          id: 'D-03',
          name: 'Thomas Mathew',
          kind: DonorKind.person,
          since: DateTime(2024, 1, 10),
          phone: '9846098765',
          place: 'Adoor',
          tags: const ['Monthly', 'Groceries'],
          notes: 'Brings rice and bedsheets almost every month.',
        ),
        Donor(
          id: 'D-04',
          name: 'Fathima Beevi',
          kind: DonorKind.person,
          since: DateTime(2025, 5, 20),
          phone: '9656123456',
          place: 'Kollam',
          tags: const ['Cash'],
          anonymous: true,
          notes: 'Does not want her name on the donor board.',
        ),
        Donor(
          id: 'D-05',
          name: 'Ramesh & Sindhu',
          kind: DonorKind.family,
          since: DateTime(2022, 11, 26),
          phone: '9995554443',
          place: 'Thiruvananthapuram',
          tags: const ['Meal sponsor', 'Every year'],
          remember: const [
            RememberDate(label: 'Wedding anniversary dinner', month: 11, day: 26),
            RememberDate(label: 'Son Arjun’s birthday', month: 6, day: 9),
          ],
        ),
        Donor(
          id: 'D-06',
          name: 'Prof. Deepa Nair',
          kind: DonorKind.organisation,
          since: DateTime(2024, 7, 1),
          phone: '9447012345',
          organisation: 'NSS Unit, SN College Kollam',
          place: 'Kollam',
          tags: const ['Volunteers', 'Organisation'],
          notes: 'Comes with 15–20 students. Good with cleaning drives and music.',
        ),
      ];

  /// Older visits so profiles show a real track record.
  static List<GuestVisit> _pastRecord(DateTime now) {
    DateTime d(int y, int m, int day, int h) => DateTime(y, m, day, h);
    GuestVisit done(String id, String donorId, String name, GuestPurpose p,
            DateTime at,
            {String org = '',
            String phone = '',
            int group = 1,
            MealSlot? meal,
            String occasion = '',
            List<String> items = const [],
            int amount = 0,
            PayMode? pay,
            String receipt = '',
            String activity = '',
            bool thanked = true}) =>
        GuestVisit(
          id: id,
          donorId: donorId,
          passNo: 1,
          name: name,
          phone: phone,
          organisation: org,
          groupSize: group,
          purpose: p,
          status: GuestStatus.done,
          checkIn: at,
          checkOut: at.add(const Duration(minutes: 70)),
          meal: meal,
          servings: meal == null ? 0 : 1180,
          occasion: occasion,
          items: items,
          amount: amount,
          payMode: pay,
          receiptNo: receipt,
          activity: activity,
          thanked: thanked,
        );
    GuestVisit sent(String id, String? donorId, String name, GuestPurpose p,
            DateTime at,
            {String org = '',
            String phone = '',
            String occasion = '',
            List<String> items = const [],
            int amount = 0,
            PayMode? pay,
            String ref = '',
            String receipt = '',
            bool thanked = true}) =>
        GuestVisit(
          id: id,
          donorId: donorId,
          name: name,
          phone: phone,
          organisation: org,
          purpose: p,
          status: GuestStatus.done,
          checkIn: DateTime(at.year, at.month, at.day, 11),
          checkOut: DateTime(at.year, at.month, at.day, 11),
          occasion: occasion,
          items: items,
          amount: amount,
          payMode: pay,
          receiptNo: receipt,
          thanked: thanked,
          inPerson: false,
          reference: ref,
        );
    const lp = '9387654321', rp = '9447667788', tp = '9846098765';
    const fp = '9656123456', sp = '9995554443', np = '9447012345';
    return [
      // Lakshmi Amma — memorial breakfast every March, plus extras
      done('H-01', 'D-01', 'Lakshmi Amma', GuestPurpose.sponsorMeal, d(2023, 3, 14, 7),
          phone: lp, meal: MealSlot.breakfast, occasion: 'In memory of husband K. Raghavan',
          amount: 9000, pay: PayMode.cash, receipt: 'GBIT/22-23/3120'),
      done('H-02', 'D-01', 'Lakshmi Amma', GuestPurpose.sponsorMeal, d(2024, 3, 14, 7),
          phone: lp, meal: MealSlot.breakfast, occasion: 'In memory of husband K. Raghavan',
          amount: 10000, pay: PayMode.upi, receipt: 'GBIT/23-24/3502'),
      done('H-03', 'D-01', 'Lakshmi Amma', GuestPurpose.donateItems, d(2024, 12, 20, 11),
          phone: lp, items: const ['Blankets 40'], ),
      done('H-04', 'D-01', 'Lakshmi Amma', GuestPurpose.sponsorMeal, d(2025, 3, 14, 7),
          phone: lp, meal: MealSlot.breakfast, occasion: 'In memory of husband K. Raghavan',
          amount: 11000, pay: PayMode.upi, receipt: 'GBIT/24-25/3790'),
      // Rotary Club
      done('H-05', 'D-02', 'Suresh Kumar', GuestPurpose.sponsorMeal, d(2024, 11, 28, 12),
          org: 'Rotary Club Pathanapuram', phone: rp, group: 10, meal: MealSlot.lunch,
          occasion: 'Club’s 23rd anniversary', amount: 15000, pay: PayMode.cheque,
          receipt: 'GBIT/24-25/2210'),
      done('H-06', 'D-02', 'Suresh Kumar', GuestPurpose.sponsorMeal, d(2025, 9, 5, 12),
          org: 'Rotary Club Pathanapuram', phone: rp, group: 14, meal: MealSlot.lunch,
          occasion: 'Onam sadya', amount: 22000, pay: PayMode.upi, receipt: 'GBIT/25-26/1180'),
      done('H-07', 'D-02', 'Suresh Kumar', GuestPurpose.sponsorMeal, d(2025, 11, 28, 12),
          org: 'Rotary Club Pathanapuram', phone: rp, group: 11, meal: MealSlot.lunch,
          occasion: 'Club’s 24th anniversary', amount: 16500, pay: PayMode.cheque,
          receipt: 'GBIT/25-26/1990'),
      // Thomas Mathew — monthly groceries
      for (var i = 1; i <= 5; i++)
        done('H-1$i', 'D-03', 'Thomas Mathew', GuestPurpose.donateItems,
            DateTime(now.year, now.month - i, 12, 11),
            phone: tp, items: i.isEven
                ? const ['Rice 50 kg', 'Dal 10 kg']
                : const ['Rice 50 kg', 'Bedsheets 15'],
            thanked: i != 1),
      // Fathima Beevi — cash, anonymous
      done('H-21', 'D-04', 'Fathima Beevi', GuestPurpose.donateMoney, d(2025, 5, 20, 11),
          phone: fp, amount: 3000, pay: PayMode.cash, receipt: 'GBIT/25-26/0412'),
      done('H-22', 'D-04', 'Fathima Beevi', GuestPurpose.donateMoney, d(2026, 4, 2, 10),
          phone: fp, amount: 5001, pay: PayMode.cash, receipt: 'GBIT/26-27/0108'),
      // Ramesh & Sindhu
      done('H-31', 'D-05', 'Ramesh & Sindhu', GuestPurpose.sponsorMeal, d(2024, 11, 26, 19),
          phone: sp, group: 3, meal: MealSlot.dinner, occasion: 'Wedding anniversary',
          amount: 12000, pay: PayMode.upi, receipt: 'GBIT/24-25/2190'),
      done('H-32', 'D-05', 'Ramesh & Sindhu', GuestPurpose.celebrate, d(2025, 6, 9, 16),
          phone: sp, group: 4, occasion: 'Son Arjun’s birthday', items: const ['Cake', 'Sweets']),
      done('H-33', 'D-05', 'Ramesh & Sindhu', GuestPurpose.sponsorMeal, d(2025, 11, 26, 19),
          phone: sp, group: 3, meal: MealSlot.dinner, occasion: 'Wedding anniversary',
          amount: 14000, pay: PayMode.upi, receipt: 'GBIT/25-26/1975'),
      // NSS SN College
      done('H-41', 'D-06', 'Prof. Deepa Nair', GuestPurpose.volunteer, d(2025, 8, 15, 9),
          org: 'NSS Unit, SN College Kollam', phone: np, group: 20,
          activity: 'Independence Day programme with elders'),
      done('H-42', 'D-06', 'Prof. Deepa Nair', GuestPurpose.volunteer, d(2026, 1, 24, 9),
          org: 'NSS Unit, SN College Kollam', phone: np, group: 16,
          activity: 'Cleaning drive · garden'),
      // Gifts that came without a visit
      sent('R-01', 'D-04', 'Fathima Beevi', GuestPurpose.donateMoney,
          now.subtract(const Duration(days: 21)),
          phone: fp, amount: 2500, pay: PayMode.upi, ref: 'UTR 4521 8833 0912',
          receipt: 'GBIT/26-27/2298'),
      sent('R-02', 'D-01', 'Lakshmi Amma', GuestPurpose.donateMoney,
          now.subtract(const Duration(days: 62)),
          phone: lp, amount: 10000, pay: PayMode.bank, occasion: 'For medicines',
          ref: 'NEFT · SBI Punalur', receipt: 'GBIT/26-27/1920'),
      sent('R-03', 'D-02', 'Suresh Kumar', GuestPurpose.donateMoney,
          now.subtract(const Duration(days: 120)),
          org: 'Rotary Club Pathanapuram', phone: rp, amount: 25000,
          pay: PayMode.bank, occasion: 'Two wheelchairs', ref: 'RTGS · Federal Bank',
          receipt: 'GBIT/26-27/1544'),
      sent('R-04', null, 'Anonymous well-wisher', GuestPurpose.donateMoney,
          now.subtract(const Duration(days: 5)),
          amount: 5000, pay: PayMode.cheque, ref: 'Cheque 004512 · came by post',
          receipt: 'GBIT/26-27/2402', thanked: false),
      sent('R-05', null, '', GuestPurpose.donateItems,
          now.subtract(const Duration(days: 2)),
          org: 'Pathanapuram Rice Mill', items: const ['Rice 100 kg'],
          ref: 'Shop delivery', thanked: false),
    ];
  }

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
        donorId: 'D-06',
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
        donorId: 'D-03',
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
        donorId: 'D-01',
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
        donorId: 'D-02',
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
        donorId: 'D-05',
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
        donorId: 'D-04',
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
