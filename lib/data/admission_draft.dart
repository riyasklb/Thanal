import 'models.dart';

/// Mutable, in-progress admission. Survives closing the wizard (saved as
/// a draft in AppState) so an interrupted intake is never lost.
class AdmissionDraft {
  CareType? careType;
  String? homeId;

  // Person
  bool nameUnknown = false;
  String fullName = '';
  String preferredName = '';
  String? gender;
  String age = '';
  bool ageApproximate = true;
  String nativePlace = '';
  String motherTongue = 'Malayalam';
  String idDocument = 'None';
  String idLast4 = '';
  String marks = '';

  // Referral
  String? source;
  String referredBy = '';
  String reference = '';
  Set<String> reasons = {};
  String notes = '';

  // Health on arrival
  Mobility? mobility;
  Set<String> conditions = {};
  String allergies = '';
  String bloodGroup = 'Unknown';
  String diet = 'Regular';
  bool doctorReview = true;
  bool hospitalReferral = false;

  // Family, bed, approval
  bool noFamily = false;
  String contactName = '';
  String contactRelation = '';
  String contactPhone = '';
  String? bed;
  bool approved = false;

  int step = 0;

  bool get isEmpty =>
      careType == null && fullName.isEmpty && source == null && step == 0;

  String get displayName => nameUnknown
      ? 'Unidentified ${gender == 'Female' ? 'woman' : gender == 'Male' ? 'man' : 'person'}'
      : fullName.trim();
}
