import 'package:image_picker/image_picker.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/guests/donor.dart';
import '../data/guests/guest_visit.dart';
import '../data/guests/guests_api.dart';
import '../data/guests/special_visit.dart';

/// Cache over [GuestsApi] (Supabase) — guests, donors, sponsors and groups
/// visiting the house (not a particular resident). Loaded after sign-in,
/// kept up to date live across phones, cleared on sign-out.
class GuestsStore extends ChangeNotifier {
  GuestsStore({GuestsApi? api}) : api = api ?? GuestsApi();

  final GuestsApi api;
  final _items = <String, GuestVisit>{};
  final _donors = <String, Donor>{};
  bool loading = false;
  bool loaded = false;

  /// Why the last load failed.
  String? error;

  RealtimeChannel? _live;
  Timer? _debounce;

  List<GuestVisit> get all => _items.values.toList();

  /// Donors here today on a special day (for everyone's bell panel).
  List<SpecialVisit> specialToday = const [];

  Future<void> loadSpecial() async {
    specialToday = await api.specialToday();
    notifyListeners();
  }

  /// Visitors still in the house after this many hours are checked out
  /// automatically by the server (null = off). Managers can change it.
  int? autoCheckoutHours = 4;

  /// When this visit will be checked out automatically (null = never).
  DateTime? autoOutAt(DateTime checkIn) => autoCheckoutHours == null
      ? null
      : checkIn.add(Duration(hours: autoCheckoutHours!));

  Future<void> setAutoCheckout(int? hours) async {
    await api.setAutoCheckoutHours(hours);
    autoCheckoutHours = hours;
    notifyListeners();
    // A shorter limit may mean some visitors are already past it.
    try {
      await api.runAutoCheckOut();
    } catch (_) {}
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      loading = true;
      notifyListeners();
    }
    // Anyone past the time limit is checked out first, so the list is right
    // even if the 5-minute server job hasn't run yet.
    if (!quiet) {
      try {
        await api.runAutoCheckOut();
      } catch (_) {}
    }
    try {
      autoCheckoutHours = await api.autoCheckoutHours();
    } catch (_) {}
    try {
      final list = await api.list();
      final donors = await api.listDonors();
      _items
        ..clear()
        ..addEntries(list.map((g) => MapEntry(g.id, g)));
      // Same photo as before: keep its link, so it isn't downloaded again.
      final kept = {
        for (final d in donors)
          d.id: (() {
            final old = _donors[d.id];
            return old != null && old.photoPath == d.photoPath && old.photoUrl != null
                ? d.copyWith(photoUrl: old.photoUrl)
                : d;
          })()
      };
      _donors
        ..clear()
        ..addAll(kept);
      specialToday = await api.specialToday();
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }

  /// Signed in: load, and follow changes made on other phones.
  Future<void> start() async {
    await load();
    _live ??= api.watch(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 600),
          () => load(quiet: true));
    });
  }

  /// Signed out: stop following and forget everything on this phone.
  void stop() {
    _debounce?.cancel();
    final ch = _live;
    _live = null;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    _items.clear();
    _donors.clear();
    loaded = false;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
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


  /// Set by AppState: records who did what in the activity log.
  void Function(String action, String detail)? audit;

  Future<GuestVisit> _put(Future<GuestVisit> call, [String? action]) async {
    final g = await call;
    if (action != null) {
      final who = g.name.trim().isEmpty ? 'Guest' : g.name.trim();
      audit?.call(action, g.amount > 0 ? '$who · ₹${g.amount}' : who);
    }
    _items[g.id] = g;
    notifyListeners();
    return g;
  }

  Future<GuestVisit> book(GuestVisit g) => _put(api.book(g), 'Booked a visit');
  Future<GuestVisit> walkIn(GuestVisit g) => _put(api.walkIn(g), 'Guest checked in');
  Future<GuestVisit> arrive(String id,
          {required String escort, required bool photoConsent}) =>
      _put(api.arrive(id, escort: escort, photoConsent: photoConsent), 'Guest checked in');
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
          notes: notes), 'Guest checked out');
  Future<GuestVisit> cancel(String id) => _put(api.cancel(id), 'Cancelled a visit');
  Future<GuestVisit> markThanked(String id) => _put(api.markThanked(id));
  Future<GuestVisit> recordGift(GuestVisit g) => _put(api.recordGift(g), 'Recorded donation');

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

  /// Saves the profile; [photo] replaces their photo, [removePhoto]
  /// takes it off.
  Future<Donor> saveDonor(Donor d, {XFile? photo, bool removePhoto = false}) async {
    var saved = await api.saveDonor(d);
    if (photo != null || (removePhoto && saved.photoPath != null)) {
      saved = await api.setDonorPhoto(saved, removePhoto ? null : photo);
    }
    _donors[saved.id] = saved;
    notifyListeners();
    return saved;
  }

  /// Visitors' birthdays, anniversaries and dates within [days], soonest
  /// first — for "call to wish" reminders.
  List<(Donor, Occasion)> occasionsWithin(int days, [DateTime? now]) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final out = <(Donor, Occasion)>[];
    for (final d in _donors.values) {
      for (final o in d.occasions(n)) {
        if (o.date.difference(today).inDays <= days) out.add((d, o));
      }
    }
    out.sort((a, b) => a.$2.date.compareTo(b.$2.date));
    return out;
  }

  Future<GuestVisit> linkDonor(String visitId, String donorId) =>
      _put(api.linkDonor(visitId, donorId));
}
