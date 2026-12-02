import 'app_role.dart';

/// A login: one person, one mobile number, one role.
class Account {
  const Account({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    this.staffId,
    this.active = true,
    this.mustSetPin = true,
    this.createdBy,
    required this.createdAt,
    this.lastSignIn,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String phone;
  final AppRole role;

  /// The person in the staff list, when they work in the house.
  final String? staffId;

  /// Turned off logins can't sign in.
  final bool active;

  /// True until they choose their own PIN with the one-time code.
  final bool mustSetPin;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime? lastSignIn;
  final String? photoUrl;

  String get firstName {
    final parts = name.split(' ').where((p) => !p.endsWith('.')).toList();
    return parts.isEmpty ? name : parts.first;
  }

  /// "••••3210" — the full number stays on the person's profile.
  String get phoneMasked => '••••${phone.substring(phone.length - 4)}';

  Account copyWith({
    AppRole? role,
    bool? active,
    bool? mustSetPin,
    DateTime? lastSignIn,
    String? Function()? photoUrl,
  }) =>
      Account(
        id: id,
        name: name,
        phone: phone,
        role: role ?? this.role,
        staffId: staffId,
        active: active ?? this.active,
        mustSetPin: mustSetPin ?? this.mustSetPin,
        createdBy: createdBy,
        createdAt: createdAt,
        lastSignIn: lastSignIn ?? this.lastSignIn,
        photoUrl: photoUrl != null ? photoUrl() : this.photoUrl,
      );
}

/// One line in the activity log: who did what, when.
class ActivityEntry {
  const ActivityEntry({
    this.id,
    this.actorId,
    required this.at,
    required this.actorName,
    this.actorRole,
    required this.action,
    this.detail = '',
  });

  final int? id;

  /// The login that did it (null for the system).
  final String? actorId;
  final DateTime at;
  final String actorName;
  final AppRole? actorRole;
  final String action;
  final String detail;
}

/// What happens after someone types their mobile number.
enum SignInStep {
  /// Has a PIN — ask for it.
  pin,

  /// New or reset — ask for the one-time code, then a new PIN.
  oneTimeCode,
}
