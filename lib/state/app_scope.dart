import 'package:flutter/widgets.dart';

import '../data/admission_draft.dart';
import '../data/care_repository.dart';
import '../data/models.dart';

/// App-wide state: the selected care home (null = all homes), the
/// resident register and the repository. Tiny on purpose — swap for
/// Riverpod/Bloc when the backend arrives.
class AppState extends ChangeNotifier {
  AppState({CareRepository? repository})
      : repository = repository ?? CareRepository();

  final CareRepository repository;

  late final List<Resident> _residents = repository.residents();
  List<Resident> get residents => List.unmodifiable(_residents);

  Resident residentById(String id) =>
      _residents.firstWhere((r) => r.id == id);

  String? _homeId;
  String? get homeId => _homeId;

  void selectHome(String? id) {
    if (id == _homeId) return;
    _homeId = id;
    notifyListeners();
  }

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
    final total =
        CareRepository.homes.fold<int>(0, (s, h) => s + h.residents);
    return 'GB-${prefix[type]}-${total + _residents.length - 11}';
  }

  /// An interrupted admission, restored when the wizard reopens.
  AdmissionDraft? admissionDraft;

  void saveDraft(AdmissionDraft? draft) {
    admissionDraft = draft;
    notifyListeners();
  }

  void admit(Resident resident) {
    _residents.insert(0, resident);
    admissionDraft = null;
    notifyListeners();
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
