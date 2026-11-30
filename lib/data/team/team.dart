import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../auth/app_role.dart';
import '../staff/staff.dart';

/// Someone with a Thanal login, as their colleagues see them: work details
/// only. Date of birth, address, blood group and emergency contact stay
/// private (managers see those on the staff list).
/// Anyone who has ever had a login — enough to say who did something:
/// "Mini · Nurse". Former staff keep their name on old records.
@immutable
class Who {
  const Who({
    required this.userId,
    required this.name,
    required this.fullName,
    required this.role,
    required this.active,
    this.photoUrl,
  });

  final String userId;

  /// What colleagues call them (preferred name, else first name).
  final String name;
  final String fullName;
  final AppRole role;

  /// False once their login is turned off (left the job).
  final bool active;
  final String? photoUrl;
}

@immutable
class TeamMember {
  const TeamMember({
    required this.userId,
    required this.name,
    required this.role,
    required this.phone,
    this.preferredName,
    this.whatsapp,
    this.email,
    this.languages = const [],
    this.qualification,
    this.photoPath,
    this.photoUrl,
    this.staffId,
    this.job,
    this.department,
    this.workPlace,
    this.isHead = false,
    this.joined,
    this.responsibilities = const [],
  });

  final String userId;

  /// Full name on their login.
  final String name;

  /// "What should we call you?" from their own profile.
  final String? preferredName;
  final AppRole role;
  final String phone;

  /// Only when it's a different number from [phone].
  final String? whatsapp;
  final String? email;
  final List<String> languages;
  final String? qualification;
  final String? photoPath;
  final String? photoUrl;

  /// Their line in the staff list, when they're on it.
  final String? staffId;
  final String? job;
  final Department? department;
  final String? workPlace;
  final bool isHead;
  final DateTime? joined;
  final List<String> responsibilities;

  String get firstName {
    final parts = name
        .replaceFirst(RegExp(r'^(Dr\.|Sr\.)\s*'), '')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.isEmpty ? name : parts.first;
  }

  /// What colleagues call them.
  String get callName => preferredName ?? firstName;

  /// They are on the staff list with a job or department.
  bool get hasJob => job != null || department != null;

  /// "Staff nurse · Elder care", else the app role.
  String get jobLine => [
        if (job != null) job!,
        if (department != null) department!.short,
      ].join(' · ').ifEmpty(role.label);

  String get whatsappNumber => whatsapp ?? phone;

  TeamMember withPhoto(String? url) => TeamMember(
        userId: userId,
        name: name,
        preferredName: preferredName,
        role: role,
        phone: phone,
        whatsapp: whatsapp,
        email: email,
        languages: languages,
        qualification: qualification,
        photoPath: photoPath,
        photoUrl: url,
        staffId: staffId,
        job: job,
        department: department,
        workPlace: workPlace,
        isHead: isHead,
        joined: joined,
        responsibilities: responsibilities,
      );
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// What a colleague is asking for. Kept short so it reads on a lock
/// screen without naming any resident.
enum RequestKind {
  callMe('call_me', 'Please call me', 'Call me back when you can',
      Icons.phone_callback_outlined, AppColors.mist, AppColors.info),
  comeHelp('come_help', 'Need a hand', 'Come and help me here',
      Icons.front_hand_outlined, AppColors.blush, AppColors.attention),
  coverDuty('cover_duty', 'Cover my duty', 'Take over my work for a while',
      Icons.swap_horiz_rounded, AppColors.sand, AppColors.goldDeep),
  checkResident('check_resident', 'Check on a resident',
      'Look in on someone for me', Icons.elderly_outlined, AppColors.sage,
      AppColors.forest),
  other('other', 'Something else', 'Write what you need',
      Icons.chat_bubble_outline_rounded, AppColors.neutralSoft,
      AppColors.textSecondary);

  const RequestKind(
      this.key, this.label, this.hint, this.icon, this.tint, this.accent);

  final String key;
  final String label;
  final String hint;
  final IconData icon;
  final Color tint;
  final Color accent;

  static RequestKind from(Object? key) =>
      values.firstWhere((k) => k.key == key, orElse: () => other);
}

enum RequestStatus {
  open('Waiting', AppColors.warning),
  accepted('On it', AppColors.info),
  declined('Can’t now', AppColors.attention),
  done('Done', AppColors.success),
  cancelled('Cancelled', AppColors.textSecondary);

  const RequestStatus(this.label, this.color);
  final String label;
  final Color color;

  static RequestStatus from(Object? key) =>
      values.firstWhere((s) => s.name == key, orElse: () => open);
}

/// A request from one colleague to another — or to everyone in a role
/// ("any nurse"), where the first to take it gets it.
@immutable
class TeamRequest {
  const TeamRequest({
    required this.id,
    required this.fromUser,
    required this.fromName,
    required this.kind,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.toUser,
    this.toRole,
    this.message = '',
    this.place = '',
    this.urgent = false,
    this.takenBy,
    this.takenName,
    this.closedBy,
    this.reply = '',
  });

  final int id;
  final String fromUser;
  final String fromName;
  final String? toUser;
  final AppRole? toRole;
  final RequestKind kind;
  final String message;
  final String place;
  final bool urgent;
  final RequestStatus status;
  final String? takenBy;
  final String? takenName;

  /// Who closed it (done / can't / cancelled).
  final String? closedBy;
  final String reply;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Still needs someone (waiting, or someone is on it).
  bool get isOpen =>
      status == RequestStatus.open || status == RequestStatus.accepted;

  bool get toGroup => toRole != null;
}
