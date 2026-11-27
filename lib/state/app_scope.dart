import 'package:flutter/widgets.dart';

import '../data/admission_draft.dart';
import '../data/care_repository.dart';
import '../data/models.dart';
import 'guests_store.dart';
import 'residents_store.dart';
import 'staff_store.dart';

/// App-wide state: residents (via [ResidentsStore] over the dummy API),
/// the admission draft, and the house repository.
class AppState extends ChangeNotifier {
  AppState(
      {CareRepository? repository,
      ResidentsStore? store,
      GuestsStore? guests,
      StaffStore? staff})
      : repository = repository ?? CareRepository(),
        store = store ?? ResidentsStore(),
        guests = guests ?? GuestsStore(),
        staff = staff ?? StaffStore() {
    this.store.addListener(notifyListeners);
    this.guests.addListener(notifyListeners);
    this.staff.addListener(notifyListeners);
    this.store.load();
    this.guests.load();
    this.staff.load();
  }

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

  Future<void> admit(Resident resident) async {
    admissionDraft = null;
    await store.admit(resident);
  }

  @override
  void dispose() {
    store.removeListener(notifyListeners);
    guests.removeListener(notifyListeners);
    staff.removeListener(notifyListeners);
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
