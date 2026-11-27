import 'package:flutter/foundation.dart';

import '../data/guests/donor.dart';
import '../data/guests/guest_visit.dart';
import '../data/guests/guests_api.dart';

/// Cache over [GuestsApi] — guests, donors, sponsors and groups visiting
/// the house (not a particular resident).
class GuestsStore extends ChangeNotifier {
  GuestsStore({GuestsApi? api}) : api = api ?? GuestsApi();

  final GuestsApi api;
  final _items = <String, GuestVisit>{};
  final _donors = <String, Donor>{};
  bool loading = false;

  List<GuestVisit> get all => _items.values.toList();

  Future<void> load() async {
    loading = true;
    notifyListeners();
    final list = await api.list();
    final donors = await api.listDonors();
    _items
      ..clear()
      ..addEntries(list.map((g) => MapEntry(g.id, g)));
    _donors
      ..clear()
      ..addEntries(donors.map((d) => MapEntry(d.id, d)));
    loading = false;
    notifyListeners();
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<GuestVisit> get inHouse => all
      .where((g) => g.status == GuestStatus.inHouse)
      .toList()
    ..sort((a, b) => a.checkIn!.compareTo(b.checkIn!));

  /// Bookings still to arrive, soonest first (includes ones running late).
  List<GuestVisit> get expected => all
      .where((g) => g.status == GuestStatus.expected)
      .toList()
    ..sort((a, b) => a.expectedAt!.compareTo(b.expectedAt!));

  List<GuestVisit> expectedOn(DateTime day) =>
      expected.where((g) => _sameDay(g.expectedAt!, day)).toList();

  /// Finished visits at the gate, newest first.
  List<GuestVisit> get history => all
      .where((g) => g.status == GuestStatus.done && g.inPerson)
      .toList()
    ..sort((a, b) => b.checkOut!.compareTo(a.checkOut!));

  List<GuestVisit> doneOn(DateTime day) =>
      history.where((g) => _sameDay(g.checkIn!, day)).toList();

  /// People currently in the house as guests (groups counted in full).
  int get peopleInHouse => inHouse.fold(0, (n, g) => n + g.groupSize);

  Future<GuestVisit> _put(Future<GuestVisit> call) async {
    final g = await call;
    _items[g.id] = g;
    notifyListeners();
    return g;
  }

  Future<GuestVisit> book(GuestVisit g) => _put(api.book(g));
  Future<GuestVisit> walkIn(GuestVisit g) => _put(api.walkIn(g));
  Future<GuestVisit> arrive(String id,
          {required String escort, required bool photoConsent}) =>
      _put(api.arrive(id, escort: escort, photoConsent: photoConsent));
  Future<GuestVisit> checkOut(String id,
          {List<String>? items,
          int? amount,
          PayMode? payMode,
          int? servings,
          String notes = ''}) =>
      _put(api.checkOut(id,
          items: items,
          amount: amount,
          payMode: payMode,
          servings: servings,
          notes: notes));
  Future<GuestVisit> cancel(String id) => _put(api.cancel(id));
  Future<GuestVisit> markThanked(String id) => _put(api.markThanked(id));
  Future<GuestVisit> recordGift(GuestVisit g) => _put(api.recordGift(g));

  /// Everything received — at the gate or sent — newest first.
  List<GuestVisit> get gifts => all
      .where((g) =>
          g.status == GuestStatus.done &&
          (g.amount > 0 || g.items.isNotEmpty || g.meal != null))
      .toList()
    ..sort((a, b) => b.checkIn!.compareTo(a.checkIn!));

  /// Money received in the current month.
  int receivedThisMonth(DateTime now) => gifts
      .where((g) => g.checkIn!.year == now.year && g.checkIn!.month == now.month)
      .fold(0, (s, g) => s + g.amount);

  // ---------------------------------------------------------------- Donors

  List<Donor> get donors => _donors.values.toList()
    ..sort((a, b) => a.who.toLowerCase().compareTo(b.who.toLowerCase()));

  Donor? donorById(String? id) => id == null ? null : _donors[id];

  /// Matches name, organisation, phone (any part) or place.
  List<Donor> searchDonors(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return donors;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return donors.where((d) {
      return d.name.toLowerCase().contains(q) ||
          d.organisation.toLowerCase().contains(q) ||
          d.place.toLowerCase().contains(q) ||
          d.tags.any((t) => t.toLowerCase().contains(q)) ||
          (digits.length >= 3 && d.phone.contains(digits));
    }).toList();
  }

  /// The donor already saved with this phone, if any.
  Donor? donorByPhone(String phone) => phone.length == 10
      ? _donors.values.where((d) => d.phone == phone).firstOrNull
      : null;

  /// Every visit by this donor, newest first (bookings included).
  List<GuestVisit> recordFor(String donorId) => all
      .where((g) => g.donorId == donorId && g.status != GuestStatus.cancelled)
      .toList()
    ..sort((a, b) => (b.checkIn ?? b.expectedAt!)
        .compareTo(a.checkIn ?? a.expectedAt!));

  DonorStats statsFor(String donorId) {
    final record = recordFor(donorId);
    final done = record.where((g) => g.status == GuestStatus.done).toList();
    // Someone in the house right now has visited too; money is recorded at
    // check-out, so totals still come from finished visits.
    final visited = record
        .where((g) =>
            g.status == GuestStatus.done || g.status == GuestStatus.inHouse)
        .toList();
    return DonorStats(
      visits: visited.where((g) => g.inPerson).length,
      sent: visited.where((g) => !g.inPerson).length,
      totalGiven: done.fold(0, (s, g) => s + g.amount),
      meals: done.where((g) => g.purpose == GuestPurpose.sponsorMeal).length,
      itemGifts: done.where((g) => g.items.isNotEmpty).length,
      lastVisit: visited.isEmpty ? null : visited.first.checkIn,
      upcoming:
          record.where((g) => g.status == GuestStatus.expected).length,
    );
  }

  Future<Donor> saveDonor(Donor d) async {
    final saved = await api.saveDonor(d);
    _donors[saved.id] = saved;
    notifyListeners();
    return saved;
  }

  Future<GuestVisit> linkDonor(String visitId, String donorId) =>
      _put(api.linkDonor(visitId, donorId));
}
