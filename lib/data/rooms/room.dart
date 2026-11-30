import 'package:flutter/material.dart';

import '../models.dart';

/// What a space is used for. Dormitories, rooms and care rooms have beds;
/// the rest (doctor's room, nursing station, halls) are part of the
/// building but never count as beds.
enum RoomKind {
  dormitory('Dormitory', 'dormitory', Icons.bedroom_parent_outlined, true),
  room('Room', 'room', Icons.bed_outlined, true),
  careRoom('Care room', 'care_room', Icons.healing_outlined, true),
  consultation('Doctor’s room', 'consultation',
      Icons.medical_information_outlined, false),
  nursingStation('Nursing station', 'nursing_station',
      Icons.local_hospital_outlined, false),
  activityHall('Activity hall', 'activity_hall', Icons.diversity_1_outlined,
      false, seated: true),
  programHall('Program hall', 'program_hall', Icons.event_seat_outlined, false,
      seated: true),
  other('Other space', 'other', Icons.meeting_room_outlined, false);

  const RoomKind(this.label, this.key, this.icon, this.hasBeds,
      {this.seated = false});

  final String label;
  final String key;
  final IconData icon;

  /// People sleep here: it has beds and counts in the totals.
  final bool hasBeds;

  /// Counted in seats (halls).
  final bool seated;

  static RoomKind fromKey(String? k) =>
      values.firstWhere((v) => v.key == k, orElse: () => RoomKind.room);
}

/// Who a sleeping space is for. Men and women never share a room.
enum RoomFor {
  men('Men', 'men', Icons.man_outlined),
  women('Women', 'women', Icons.woman_outlined),
  any('Anyone', 'any', Icons.wc_outlined);

  const RoomFor(this.label, this.key, this.icon);
  final String label;
  final String key;
  final IconData icon;

  static RoomFor fromKey(String? k) =>
      values.firstWhere((v) => v.key == k, orElse: () => RoomFor.any);

  /// May someone of [gender] ('Male' / 'Female' / 'Other') sleep here?
  bool takes(String gender) => switch (this) {
        men => gender != 'Female',
        women => gender != 'Male',
        any => true,
      };
}

/// Things that matter when choosing a bed for someone.
const roomFeatures = <String>[
  'Wheelchair access',
  'Attached bathroom',
  'Near nursing station',
  'Oxygen point',
  'Air mattresses',
];

/// "Ground floor", "First floor"…
String floorLabel(int? floor) => switch (floor) {
      null => 'Floor not set',
      -1 => 'Basement',
      0 => 'Ground floor',
      1 => 'First floor',
      2 => 'Second floor',
      3 => 'Third floor',
      4 => 'Fourth floor',
      _ => 'Floor $floor',
    };

String _careKey(CareType t) =>
    t == CareType.specialNeeds ? 'special_needs' : t.name;

CareType? _care(String k) => CareType.values
    .where((t) => _careKey(t) == k)
    .firstOrNull;

/// A dormitory, room, ward or other space in the house.
@immutable
class Room {
  const Room({
    this.id = '',
    this.block = '',
    required this.name,
    this.floor,
    this.kind = RoomKind.dormitory,
    this.beds = 0,
    this.seats,
    this.forWho = RoomFor.any,
    this.careTypes = const {},
    this.features = const [],
    this.closed = false,
    this.closedReason = '',
    this.notes = '',
  });

  /// Empty until saved.
  final String id;

  /// Building or wing, optional ("Main building", "Block A").
  final String block;
  final String name;

  /// 0 = ground floor.
  final int? floor;
  final RoomKind kind;
  final int beds;
  final int? seats;
  final RoomFor forWho;

  /// Empty = any kind of resident.
  final Set<CareType> careTypes;
  final List<String> features;

  /// Not taking new people (repairs, kept free…). People there stay.
  final bool closed;
  final String closedReason;
  final String notes;

  bool get hasBeds => kind.hasBeds;

  /// "Main building · Dormitory 1" (or just the name).
  String get label => block.trim().isEmpty ? name : '${block.trim()} · $name';

  /// The resident-facing label, as the database writes it.
  String bedLabel(int? bed) =>
      beds > 1 && bed != null ? '$label · Bed $bed' : label;

  /// Elders · Palliative — or "Any care type".
  String get careLabel => careTypes.isEmpty
      ? 'Any care type'
      : [for (final t in CareType.values) if (careTypes.contains(t)) t.label]
          .join(' · ');

  bool suits(CareType? t) => careTypes.isEmpty || t == null || careTypes.contains(t);

  factory Room.fromRow(Map<String, dynamic> r) => Room(
        id: r['id'] as String,
        block: r['block'] as String? ?? '',
        name: r['name'] as String,
        floor: (r['floor'] as num?)?.toInt(),
        kind: RoomKind.fromKey(r['kind'] as String?),
        beds: (r['beds'] as num?)?.toInt() ?? 0,
        seats: (r['seats'] as num?)?.toInt(),
        forWho: RoomFor.fromKey(r['for_gender'] as String?),
        careTypes: {
          for (final k in (r['care_types'] as List? ?? const []))
            ?_care('$k'),
        },
        features: [for (final f in (r['features'] as List? ?? const [])) '$f'],
        closed: r['closed'] as bool? ?? false,
        closedReason: r['closed_reason'] as String? ?? '',
        notes: r['notes'] as String? ?? '',
      );

  Map<String, dynamic> toRow() => {
        'block': block.trim(),
        'name': name.trim(),
        'floor': floor,
        'kind': kind.key,
        'beds': kind.hasBeds ? beds : 0,
        'seats': kind.seated ? seats : null,
        'for_gender': kind.hasBeds ? forWho.key : 'any',
        'care_types': kind.hasBeds
            ? [for (final t in careTypes) _careKey(t)]
            : const <String>[],
        'features': features,
        'closed': closed,
        'closed_reason': closed ? closedReason.trim() : '',
        'notes': notes.trim(),
      };

  Room copyWith({
    String? block,
    String? name,
    int? floor,
    bool clearFloor = false,
    RoomKind? kind,
    int? beds,
    int? seats,
    RoomFor? forWho,
    Set<CareType>? careTypes,
    List<String>? features,
    bool? closed,
    String? closedReason,
    String? notes,
  }) =>
      Room(
        id: id,
        block: block ?? this.block,
        name: name ?? this.name,
        floor: clearFloor ? null : floor ?? this.floor,
        kind: kind ?? this.kind,
        beds: beds ?? this.beds,
        seats: seats ?? this.seats,
        forWho: forWho ?? this.forWho,
        careTypes: careTypes ?? this.careTypes,
        features: features ?? this.features,
        closed: closed ?? this.closed,
        closedReason: closedReason ?? this.closedReason,
        notes: notes ?? this.notes,
      );
}

/// One room and who sleeps in it right now.
@immutable
class RoomUse {
  const RoomUse(this.room, this.people);

  final Room room;

  /// Everyone holding a bed here (including those away), by bed number.
  final List<Resident> people;

  int get beds => room.beds;
  int get inUse => people.length;

  /// Bed held for someone in hospital or on leave.
  int get away => people.where((r) => r.status != ResidentStatus.present).length;

  /// Beds that can take someone new now (none while closed).
  int get free => room.closed ? 0 : (beds - inUse).clamp(0, beds);

  /// Empty beds, whether or not the room is open.
  int get empty => (beds - inUse).clamp(0, beds);

  bool get full => room.hasBeds && inUse >= beds;

  double get fill => beds == 0 ? 0 : inUse / beds;

  Resident? at(int bed) =>
      people.where((r) => r.bedNo == bed).firstOrNull;

  /// The lowest empty bed number.
  int? get firstFreeBed {
    for (var b = 1; b <= beds; b++) {
      if (at(b) == null) return b;
    }
    return null;
  }
}

/// The whole house: every room with its people, and the totals that
/// answer "do we have space?".
class BedBoard {
  BedBoard(List<Room> rooms, List<Resident> residents) {
    final byRoom = <String, List<Resident>>{};
    for (final r in residents) {
      if (r.hasLeft || r.roomId == null) continue;
      (byRoom[r.roomId!] ??= []).add(r);
    }
    for (final list in byRoom.values) {
      list.sort((a, b) => (a.bedNo ?? 999).compareTo(b.bedNo ?? 999));
    }
    uses = [for (final room in rooms) RoomUse(room, byRoom[room.id] ?? const [])];
    _byId = {for (final u in uses) u.room.id: u};
    needsBed = [for (final r in residents) if (r.needsBed) r]
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
  }

  late final List<RoomUse> uses;
  late final Map<String, RoomUse> _byId;

  /// Living here (or away) without a bed in a room.
  late final List<Resident> needsBed;

  RoomUse? use(String? roomId) => roomId == null ? null : _byId[roomId];

  Iterable<RoomUse> get sleeping => uses.where((u) => u.room.hasBeds);
  Iterable<RoomUse> get open => sleeping.where((u) => !u.room.closed);

  /// Beds in rooms that are open.
  int get beds => open.fold(0, (s, u) => s + u.beds);
  int get inUse => sleeping.fold(0, (s, u) => s + u.inUse);
  int get away => sleeping.fold(0, (s, u) => s + u.away);
  int get free => open.fold(0, (s, u) => s + u.free);

  /// Beds in closed rooms (not offered).
  int get closedBeds =>
      sleeping.where((u) => u.room.closed).fold(0, (s, u) => s + u.beds);

  bool get isEmpty => uses.isEmpty;

  /// Free beds for someone, best match first: right gender, right care
  /// type, then the floor and name. Full and closed rooms are left out.
  List<RoomUse> choicesFor({String? gender, CareType? careType}) {
    final list = [
      for (final u in open)
        if (u.free > 0 && (gender == null || u.room.forWho.takes(gender))) u
    ];
    int score(RoomUse u) =>
        (u.room.careTypes.contains(careType) ? 2 : 0) +
        (u.room.careTypes.isEmpty ? 1 : 0) +
        (u.room.forWho != RoomFor.any ? 1 : 0);
    list.sort((a, b) {
      final s = score(b).compareTo(score(a));
      if (s != 0) return s;
      final f = (a.room.floor ?? 99).compareTo(b.room.floor ?? 99);
      if (f != 0) return f;
      return a.room.label.compareTo(b.room.label);
    });
    return list;
  }

  /// Is this room a good match (gender and care type)?
  static bool goodMatch(Room r, {String? gender, CareType? careType}) =>
      (gender == null || r.forWho.takes(gender)) && r.suits(careType);
}
