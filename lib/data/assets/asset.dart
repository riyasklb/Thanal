import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// What kind of thing it is. Decides the icon and colour in lists.
enum AssetCategory {
  furniture('furniture', 'Furniture', Icons.chair_outlined, AppColors.goldDeep, AppColors.sand),
  appliance('appliance', 'Appliance', Icons.kitchen_outlined, AppColors.info, AppColors.mist),
  electronics('electronics', 'Electronics', Icons.tv_outlined, AppColors.primary, AppColors.sage),
  office('office', 'Office', Icons.print_outlined, AppColors.forest, AppColors.sage),
  medical('medical', 'Medical', Icons.medical_services_outlined, AppColors.attention, AppColors.blush),
  kitchen('kitchen', 'Kitchen', Icons.soup_kitchen_outlined, AppColors.warning, AppColors.sand),
  security('security', 'Safety & security', Icons.videocam_outlined, AppColors.charcoal, AppColors.mist),
  other('other', 'Other', Icons.category_outlined, AppColors.textSecondary, AppColors.cream);

  const AssetCategory(this.db, this.label, this.icon, this.color, this.soft);

  final String db;
  final String label;
  final IconData icon;
  final Color color;
  final Color soft;

  static AssetCategory from(Object? v) =>
      values.firstWhere((c) => c.db == v, orElse: () => other);

  /// Common things, to fill the name with one tap.
  List<String> get examples => switch (this) {
        furniture => ['Cot', 'Mattress', 'Wardrobe', 'Chair', 'Table', 'Bench', 'Shelf'],
        appliance => ['Ceiling fan', 'Air conditioner', 'Water purifier', 'Washing machine', 'Fridge', 'Geyser', 'Inverter'],
        electronics => ['TV', 'Computer', 'Laptop', 'Tablet', 'Projector', 'Speaker'],
        office => ['Printer', 'Photocopier', 'Almirah', 'Desk', 'Phone'],
        medical => ['Wheelchair', 'Hospital bed', 'Oxygen concentrator', 'BP machine', 'Nebuliser', 'Walker'],
        kitchen => ['Grinder', 'Mixer', 'Gas stove', 'Steamer', 'Freezer'],
        security => ['CCTV camera', 'DVR', 'Fire extinguisher', 'Emergency light'],
        other => [],
      };
}

/// The state a thing is in.
enum AssetCondition {
  good('good', 'Working', AppColors.success, AppColors.successSoft, Icons.check_circle_outline_rounded),
  needsAttention('needs_attention', 'Needs a look', AppColors.warning, AppColors.warningSoft, Icons.build_circle_outlined),
  broken('broken', 'Not working', AppColors.attention, AppColors.attentionSoft, Icons.error_outline_rounded),
  disposed('disposed', 'Disposed', AppColors.muted, AppColors.neutralSoft, Icons.delete_outline_rounded);

  const AssetCondition(this.db, this.label, this.color, this.soft, this.icon);

  final String db;
  final String label;
  final Color color;
  final Color soft;
  final IconData icon;

  static AssetCondition from(Object? v) =>
      values.firstWhere((c) => c.db == v, orElse: () => good);
}

enum IssueUrgency {
  low('low', 'Can wait', AppColors.textSecondary, AppColors.cream),
  normal('normal', 'Soon', AppColors.warning, AppColors.warningSoft),
  urgent('urgent', 'Urgent', AppColors.attention, AppColors.attentionSoft);

  const IssueUrgency(this.db, this.label, this.color, this.soft);

  final String db;
  final String label;
  final Color color;
  final Color soft;

  static IssueUrgency from(Object? v) =>
      values.firstWhere((c) => c.db == v, orElse: () => normal);
}

enum IssueStatus {
  open('open', 'Reported', AppColors.attention, AppColors.attentionSoft, Icons.report_gmailerrorred_rounded),
  inProgress('in_progress', 'Being fixed', AppColors.warning, AppColors.warningSoft, Icons.handyman_outlined),
  fixed('fixed', 'Fixed', AppColors.success, AppColors.successSoft, Icons.task_alt_rounded),
  cantFix('cant_fix', 'Can’t be fixed', AppColors.muted, AppColors.neutralSoft, Icons.do_not_disturb_on_outlined);

  const IssueStatus(this.db, this.label, this.color, this.soft, this.icon);

  final String db;
  final String label;
  final Color color;
  final Color soft;
  final IconData icon;

  bool get isOpen => this == open || this == inProgress;

  static IssueStatus from(Object? v) =>
      values.firstWhere((c) => c.db == v, orElse: () => open);
}

enum ServiceKind {
  service('service', 'Service', Icons.miscellaneous_services_outlined),
  repair('repair', 'Repair', Icons.handyman_outlined),
  inspection('inspection', 'Check-up', Icons.fact_check_outlined),
  cleaning('cleaning', 'Cleaning', Icons.cleaning_services_outlined);

  const ServiceKind(this.db, this.label, this.icon);

  final String db;
  final String label;
  final IconData icon;

  static ServiceKind from(Object? v) =>
      values.firstWhere((c) => c.db == v, orElse: () => service);
}

/// A problem someone reported, and how it was dealt with.
class AssetIssue {
  const AssetIssue({
    required this.id,
    required this.assetId,
    required this.problem,
    required this.urgency,
    required this.status,
    required this.reportedAt,
    this.photoPath,
    this.photoUrl,
    this.reportedBy,
    this.reportedName = '',
    this.assignedTo = '',
    this.cost,
    this.resolvedNote = '',
    this.resolvedBy,
    this.resolvedAt,
  });

  final String id;
  final String assetId;
  final String problem;
  final IssueUrgency urgency;
  final IssueStatus status;
  final String? photoPath;
  final String? photoUrl;
  final String? reportedBy;
  final String reportedName;
  final DateTime reportedAt;
  final String assignedTo;
  final num? cost;
  final String resolvedNote;
  final String? resolvedBy;
  final DateTime? resolvedAt;

  bool get isOpen => status.isOpen;

  /// How long it took (or is taking) to deal with.
  Duration age([DateTime? now]) => (resolvedAt ?? now ?? DateTime.now()).difference(reportedAt);

  AssetIssue copyWith({String? photoUrl}) => AssetIssue(
        id: id,
        assetId: assetId,
        problem: problem,
        urgency: urgency,
        status: status,
        reportedAt: reportedAt,
        photoPath: photoPath,
        photoUrl: photoUrl ?? this.photoUrl,
        reportedBy: reportedBy,
        reportedName: reportedName,
        assignedTo: assignedTo,
        cost: cost,
        resolvedNote: resolvedNote,
        resolvedBy: resolvedBy,
        resolvedAt: resolvedAt,
      );
}

/// Servicing or maintenance that was done.
class AssetService {
  const AssetService({
    required this.id,
    required this.assetId,
    required this.doneOn,
    required this.kind,
    this.doneBy = '',
    this.cost,
    this.note = '',
    this.createdBy,
  });

  final String id;
  final String assetId;
  final DateTime doneOn;
  final ServiceKind kind;
  final String doneBy;
  final num? cost;
  final String note;
  final String? createdBy;
}

/// One thing the home owns (or a set of identical things — [quantity]).
class Asset {
  const Asset({
    required this.id,
    required this.tag,
    required this.name,
    required this.category,
    this.brand = '',
    this.model = '',
    this.serialNo = '',
    this.roomId,
    this.roomLabel = '',
    this.place = '',
    this.quantity = 1,
    this.condition = AssetCondition.good,
    this.purchasedOn,
    this.cost,
    this.vendor = '',
    this.vendorPhone = '',
    this.warrantyUntil,
    this.serviceEveryMonths,
    this.lastServiceOn,
    this.nextServiceOn,
    this.photoPath,
    this.photoUrl,
    this.notes = '',
    this.disposedOn,
    this.disposedReason = '',
    this.createdBy,
    this.createdAt,
    this.updatedBy,
    this.updatedAt,
    this.issues = const [],
    this.services = const [],
  });

  /// A blank one for the add form.
  factory Asset.blank({AssetCategory category = AssetCategory.furniture, String? roomId}) =>
      Asset(id: '', tag: '', name: '', category: category, roomId: roomId);

  final String id;

  /// GB-A-0001, given by the database.
  final String tag;
  final String name;
  final AssetCategory category;
  final String brand;
  final String model;
  final String serialNo;
  final String? roomId;

  /// "Block B · Room 12" — copied by the database so everyone can see it.
  final String roomLabel;

  /// Anywhere that isn't a room: "Kitchen", "Main office", "Terrace".
  final String place;
  final int quantity;
  final AssetCondition condition;
  final DateTime? purchasedOn;
  final num? cost;
  final String vendor;
  final String vendorPhone;
  final DateTime? warrantyUntil;
  final int? serviceEveryMonths;
  final DateTime? lastServiceOn;
  final DateTime? nextServiceOn;
  final String? photoPath;
  final String? photoUrl;
  final String notes;
  final DateTime? disposedOn;
  final String disposedReason;
  final String? createdBy;
  final DateTime? createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  /// Newest first.
  final List<AssetIssue> issues;

  /// Newest first.
  final List<AssetService> services;

  bool get isNew => id.isEmpty;
  bool get disposed => condition == AssetCondition.disposed;

  /// Where it is, for one line: room, else place.
  String get where => roomLabel.isNotEmpty
      ? (place.isNotEmpty ? '$roomLabel · $place' : roomLabel)
      : place;

  /// "Usha · 1.5 ton" style second line.
  String get makeLine => [brand, model].where((s) => s.trim().isNotEmpty).join(' ');

  List<AssetIssue> get openIssues => [for (final i in issues) if (i.isOpen) i];

  bool get hasUrgent => openIssues.any((i) => i.urgency == IssueUrgency.urgent);

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Days until the next service; negative when overdue.
  int? serviceInDays([DateTime? now]) {
    final n = nextServiceOn;
    if (n == null || disposed) return null;
    return _day(n).difference(_day(now ?? DateTime.now())).inDays;
  }

  /// Service due within two weeks, or overdue.
  bool serviceDue([DateTime? now]) {
    final d = serviceInDays(now);
    return d != null && d <= 14;
  }

  bool serviceOverdue([DateTime? now]) {
    final d = serviceInDays(now);
    return d != null && d < 0;
  }

  bool underWarranty([DateTime? now]) {
    final w = warrantyUntil;
    return w != null && !_day(w).isBefore(_day(now ?? DateTime.now()));
  }

  /// Warranty ends within 30 days.
  bool warrantyEndingSoon([DateTime? now]) {
    final w = warrantyUntil;
    if (w == null || disposed) return false;
    final d = _day(w).difference(_day(now ?? DateTime.now())).inDays;
    return d >= 0 && d <= 30;
  }

  /// Spent on repairs and servicing since it was bought.
  num get upkeep =>
      issues.fold<num>(0, (s, i) => s + (i.cost ?? 0)) +
      services.fold<num>(0, (s, v) => s + (v.cost ?? 0));

  /// How old it is, in words: "2 yrs 3 mo", "8 months".
  String? ageLabel([DateTime? now]) {
    final p = purchasedOn;
    if (p == null) return null;
    final n = now ?? DateTime.now();
    var months = (n.year - p.year) * 12 + n.month - p.month;
    if (n.day < p.day) months--;
    if (months < 1) return 'New';
    if (months < 12) return '$months month${months == 1 ? '' : 's'}';
    final y = months ~/ 12, m = months % 12;
    return m == 0 ? '$y yr${y == 1 ? '' : 's'}' : '$y yr${y == 1 ? '' : 's'} $m mo';
  }

  /// Search text.
  bool matches(String q) {
    if (q.isEmpty) return true;
    final s = q.toLowerCase();
    return [name, tag, brand, model, serialNo, roomLabel, place, vendor, category.label]
        .any((f) => f.toLowerCase().contains(s));
  }

  Asset copyWith({
    String? name,
    AssetCategory? category,
    String? brand,
    String? model,
    String? serialNo,
    String? Function()? roomId,
    String? roomLabel,
    String? place,
    int? quantity,
    AssetCondition? condition,
    DateTime? Function()? purchasedOn,
    num? Function()? cost,
    String? vendor,
    String? vendorPhone,
    DateTime? Function()? warrantyUntil,
    int? Function()? serviceEveryMonths,
    String? photoUrl,
    String? notes,
    String? disposedReason,
    List<AssetIssue>? issues,
    List<AssetService>? services,
  }) =>
      Asset(
        id: id,
        tag: tag,
        name: name ?? this.name,
        category: category ?? this.category,
        brand: brand ?? this.brand,
        model: model ?? this.model,
        serialNo: serialNo ?? this.serialNo,
        roomId: roomId != null ? roomId() : this.roomId,
        roomLabel: roomLabel ?? this.roomLabel,
        place: place ?? this.place,
        quantity: quantity ?? this.quantity,
        condition: condition ?? this.condition,
        purchasedOn: purchasedOn != null ? purchasedOn() : this.purchasedOn,
        cost: cost != null ? cost() : this.cost,
        vendor: vendor ?? this.vendor,
        vendorPhone: vendorPhone ?? this.vendorPhone,
        warrantyUntil: warrantyUntil != null ? warrantyUntil() : this.warrantyUntil,
        serviceEveryMonths:
            serviceEveryMonths != null ? serviceEveryMonths() : this.serviceEveryMonths,
        lastServiceOn: lastServiceOn,
        nextServiceOn: nextServiceOn,
        photoPath: photoPath,
        photoUrl: photoUrl ?? this.photoUrl,
        notes: notes ?? this.notes,
        disposedOn: disposedOn,
        disposedReason: disposedReason ?? this.disposedReason,
        createdBy: createdBy,
        createdAt: createdAt,
        updatedBy: updatedBy,
        updatedAt: updatedAt,
        issues: issues ?? this.issues,
        services: services ?? this.services,
      );
}

/// Numbers for the top of the Assets screen.
class AssetSummary {
  const AssetSummary({
    required this.things,
    required this.openIssues,
    required this.urgent,
    required this.serviceDue,
    required this.notWorking,
    required this.value,
  });

  /// Not counting disposed ones; a set of 20 chairs counts 20.
  final int things;
  final int openIssues;
  final int urgent;
  final int serviceDue;
  final int notWorking;

  /// What they cost when bought.
  final num value;
}
