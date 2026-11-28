import 'package:flutter/widgets.dart';

import '../data/admission_draft.dart';
import '../data/care_repository.dart';
import '../data/models.dart';
import 'quick_sign_in.dart';
import 'auth_store.dart';
import 'guests_store.dart';
import 'residents_store.dart';
import 'staff_store.dart';

/// App-wide state: residents (via [ResidentsStore] over Supabase),
/// the admission draft, and the house repository.
class AppState extends ChangeNotifier {
  AppState(
      {CareRepository? repository,
      ResidentsStore? store,
      GuestsStore? guests,
      StaffStore? staff,
      AuthStore? auth,
      QuickSignIn? quick})
      : repository = repository ?? CareRepository(),
        store = store ?? ResidentsStore(),
        guests = guests ?? GuestsStore(),
        staff = staff ?? StaffStore(),
        auth = auth ?? AuthStore(),
        quick = quick ?? QuickSignIn() {
    this.store.addListener(notifyListeners);
    this.guests.addListener(notifyListeners);
    this.staff.addListener(notifyListeners);
    this.auth.addListener(notifyListeners);
    this.quick.addListener(notifyListeners);
    this.quick.refresh();
    // Every change is stamped with who made it.
    this.store.audit = this.auth.log;
    this.guests.audit = this.auth.log;
    this.staff.audit = this.auth.log;
    // The staff list lives in Supabase: load it once someone is signed in.
    this.auth.addListener(_onAuth);
    this.auth.start(this.staff);
  }

  String? _signedIn;

  void _onAuth() {
    final me = auth.current;
    final id = me == null || me.mustSetPin ? null : me.id;
    if (id == _signedIn) return;
    _signedIn = id;
    if (id == null) {
      staff.clear();
      guests.stop();
      store.stop();
    } else {
      guests.start();
      store.start();
      // Logins show staff photos, so refresh them once the list is in.
      staff.load().then((_) {
        if (auth.role.managesLogins) auth.loadAccounts().catchError((_) {});
      });
    }
  }

  /// Who is signed in, and what their role allows.
  final AuthStore auth;

  /// Sign in with fingerprint / phone lock instead of typing the PIN.
  final QuickSignIn quick;

  final CareRepository repository;
  final ResidentsStore store;

  /// Guests, donors, sponsors and groups visiting the house.
  final GuestsStore guests;

  /// The house team, department by department.
  final StaffStore staff;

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
    store.removeListener(notifyListeners);
    guests.removeListener(notifyListeners);
    staff.removeListener(notifyListeners);
    auth.removeListener(notifyListeners);
    auth.removeListener(_onAuth);
    auth.dispose();
    quick.removeListener(notifyListeners);
    quick.dispose();
    store.dispose();
    guests.dispose();
    staff.dispose();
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
