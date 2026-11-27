import 'package:flutter/foundation.dart';

import '../data/guests/guest_visit.dart';
import '../data/guests/guests_api.dart';

/// Cache over [GuestsApi] — guests, donors, sponsors and groups visiting
/// the house (not a particular resident).
class GuestsStore extends ChangeNotifier {
  GuestsStore({GuestsApi? api}) : api = api ?? GuestsApi();

  final GuestsApi api;
  final _items = <String, GuestVisit>{};
  bool loading = false;

  List<GuestVisit> get all => _items.values.toList();

  Future<void> load() async {
    loading = true;
    notifyListeners();
    final list = await api.list();
    _items
      ..clear()
      ..addEntries(list.map((g) => MapEntry(g.id, g)));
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

  /// Finished visits, newest first.
  List<GuestVisit> get history => all
      .where((g) => g.status == GuestStatus.done)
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
}
