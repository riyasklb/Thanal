import 'package:flutter/widgets.dart';

import '../core/network/network_status.dart';
import '../core/push/push_service.dart';

import '../data/admission_draft.dart';
import '../data/care_repository.dart';
import '../data/models.dart';
import '../data/rooms/room.dart';
import 'quick_sign_in.dart';
import 'auth_store.dart';
import 'guests_store.dart';
import 'profile_store.dart';
import 'residents_store.dart';
import 'care_store.dart';
import '../data/care/care_api.dart';
import 'events_store.dart';
import 'rooms_store.dart';
import 'updates_store.dart';
import 'staff_store.dart';
import 'team_store.dart';
import 'chat_store.dart';
import 'assets_store.dart';

/// App-wide state: residents (via [ResidentsStore] over Supabase),
/// the admission draft, and the house repository.
class AppState extends ChangeNotifier {
  AppState(
      {CareRepository? repository,
      ResidentsStore? store,
      GuestsStore? guests,
      StaffStore? staff,
      AuthStore? auth,
      QuickSignIn? quick,
      ProfileStore? profile,
      TeamStore? team})
      : repository = repository ?? CareRepository(),
        store = store ?? ResidentsStore(),
        guests = guests ?? GuestsStore(),
        staff = staff ?? StaffStore(),
        auth = auth ?? AuthStore(),
        quick = quick ?? QuickSignIn(),
        profile = profile ?? ProfileStore(),
        team = team ?? TeamStore() {
    this.store.addListener(_dataChanged);
    care.addListener(_dataChanged);
    care.audit = this.auth.log;
    care.whoAmI = () => this.auth.current?.name ?? '';
    care.onResidentsChanged = this.store.refresh;
    rooms.addListener(_dataChanged);
    rooms.audit = this.auth.log;
    rooms.dbIdOf = this.store.api.dbId;
    rooms.onResidentsChanged = this.store.refresh;
    events.addListener(_dataChanged);
    events.audit = this.auth.log;
    updates.addListener(_dataChanged);
    updates.audit = this.auth.log;
    assets.addListener(_dataChanged);
    assets.audit = this.auth.log;
    this.guests.addListener(_dataChanged);
    this.staff.addListener(notifyListeners);
    this.auth.addListener(notifyListeners);
    this.quick.addListener(notifyListeners);
    this.profile.addListener(notifyListeners);
    this.team.addListener(notifyListeners);
    chat.addListener(notifyListeners);
    // A chat already open on screen doesn't pop up again.
    PushService.instance.onScreen =
        (t) => t.kind == 'chat' && t.id != null && t.id == chat.activeThread;
    // A donor arrived on their special day: put it in the bell panel now
    // (nurses and staff don't get live gate updates).
    PushService.instance.onReceived = (t) {
      if (t.kind == 'donor') this.guests.loadSpecial();
    };
    this.team.audit = this.auth.log;
    this.quick.refresh();
    this.profile.audit = this.auth.log;
    this.profile.onPhoto = this.auth.showMyPhoto;
    // Every change is stamped with who made it.
    this.store.audit = this.auth.log;
    this.guests.audit = this.auth.log;
    this.staff.audit = this.auth.log;
    // The staff list lives in Supabase: load it once someone is signed in.
    this.auth.addListener(_onAuth);
    this.auth.start(this.staff);
    // Connection back: check the login and reload whatever was missed.
    NetworkStatus.instance.onBackOnline(refreshAll);
  }

  /// When the house data last came in from the server (shown as
  /// "Updated 2 min ago" on the Overview).
  DateTime? dataAt;

  void _dataChanged() {
    if (NetworkStatus.instance.online) dataAt = DateTime.now();
    notifyListeners();
  }

  /// Quietly reloads everything the signed-in person sees — after the
  /// internet comes back, on pull-to-refresh, or the "Updated" chip.
  Future<void> refreshAll() async {
    await auth.recheck();
    if (auth.current == null || _signedIn == null) return;
    final role = auth.role;
    Future<void> quiet(Future<void> f) => f.catchError((_) {});
    await Future.wait([
      quiet(store.refresh()),
      quiet(guests.load(quiet: true)),
      if (role.seesResidents) quiet(rooms.load()),
      quiet(events.load()),
      quiet(updates.load()),
      if (role.seesHealth) quiet(care.load(quiet: true)),
      quiet(profile.load()),
      quiet(team.load()),
      quiet(chat.loadInbox()),
      quiet(assets.load()),
      quiet(staff.load()),
    ]);
    if (NetworkStatus.instance.online) {
      dataAt = DateTime.now();
      notifyListeners();
    }
  }

  String? _signedIn;

  void _onAuth() {
    final me = auth.current;
    final id = me == null || me.mustSetPin ? null : me.id;
    if (id == _signedIn) return;
    _signedIn = id;
    if (id == null) {
      profile.clear();
      team.stop();
      chat.stop();
      staff.clear();
      guests.stop();
      store.stop();
      care.stop();
      rooms.stop();
      events.stop();
      updates.stop();
      assets.stop();
    } else {
      guests.start();
      store.start();
      if (auth.role.seesResidents) rooms.start();
      events.start();
      updates.start();
      assets.start();
      if (auth.role.seesHealth) care.start();
      profile.start(id);
      team.start(id, auth.role);
      chat.start(id);
      // Logins show staff photos, so refresh them once the list is in.
      staff.load().then((_) {
        if (auth.role.managesLogins) auth.loadAccounts().catchError((_) {});
      });
    }
  }

  /// Who is signed in, and what their role allows.
  final AuthStore auth;

  /// The signed-in person's own details (photo, emergency contact…).
  final ProfileStore profile;

  /// What to call the signed-in person: their chosen name, else first name.
  String get callMe {
    final chosen = profile.profile.preferredName.trim();
    return chosen.isNotEmpty ? chosen : auth.current?.firstName ?? 'there';
  }

  /// Sign in with fingerprint / phone lock instead of typing the PIN.
  final QuickSignIn quick;

  final CareRepository repository;
  final ResidentsStore store;

  /// Daily care: medicine record, stock, hospital, appointments, handover.
  late final CareStore care = CareStore(CareApi(store.api));

  /// Rooms & beds: dormitories, rooms, care rooms and other spaces.
  final RoomsStore rooms = RoomsStore();

  /// Celebrations, festivals, medical camps, visits — with checklists.
  final EventsStore events = EventsStore();

  /// Latest updates (announcements) for Home.
  final UpdatesStore updates = UpdatesStore();

  /// Every room with who sleeps in it, and the free-bed totals.
  BedBoard get beds => BedBoard(rooms.rooms, residents);

  /// Guests, donors, sponsors and groups visiting the house.
  final GuestsStore guests;

  /// The house team, department by department.
  final StaffStore staff;

  /// Everyone with a login, and requests between colleagues.
  final TeamStore team;

  /// Staff chat: one-to-one and group conversations.
  final ChatStore chat = ChatStore();

  /// Furniture, appliances, electronics: where, condition, repairs, servicing.
  final AssetsStore assets = AssetsStore();

  List<Resident> get residents => store.items;

  Resident? residentById(String id) => store.byId(id);

  /// Next register number for a care type, e.g. GB-E-1249.
  String nextResidentId(CareType type) {
    const prefix = {
      CareType.children: 'C',
      CareType.elders: 'E',
      CareType.palliative: 'P',
      CareType.specialNeeds: 'S',
      CareType.recovery: 'R',
      CareType.women: 'W',
    };
    final total = CareRepository.house.residents;
    return 'GB-${prefix[type]}-${total + residents.length}';
  }

  /// An interrupted admission, restored when the wizard reopens.
  AdmissionDraft? admissionDraft;

  void saveDraft(AdmissionDraft? draft) {
    admissionDraft = draft;
    notifyListeners();
  }

  /// Saves the admission and returns the resident with their register
  /// number from the database.
  Future<Resident> admit(Resident resident) async {
    final saved = await store.admit(resident);
    admissionDraft = null;
    return saved;
  }

  @override
  void dispose() {
    NetworkStatus.instance.removeBackOnline(refreshAll);
    store.removeListener(_dataChanged);
    care.removeListener(_dataChanged);
    care.dispose();
    rooms.removeListener(_dataChanged);
    rooms.dispose();
    events.removeListener(_dataChanged);
    events.dispose();
    updates.removeListener(_dataChanged);
    updates.dispose();
    guests.removeListener(_dataChanged);
    staff.removeListener(notifyListeners);
    auth.removeListener(notifyListeners);
    auth.removeListener(_onAuth);
    auth.dispose();
    quick.removeListener(notifyListeners);
    quick.dispose();
    profile.removeListener(notifyListeners);
    profile.dispose();
    store.dispose();
    guests.dispose();
    staff.dispose();
    chat.removeListener(notifyListeners);
    chat.dispose();
    assets.removeListener(_dataChanged);
    assets.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without subscribing (for callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
