import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../models.dart';

/// What kind of event — decides its colour, icon and picture.
enum EventType {
  celebration('Celebration', Icons.celebration_outlined, AppColors.sand,
      AppColors.goldDeep, 'assets/images/safe-shelter-home.webp'),
  festival('Festival', Icons.auto_awesome_outlined, AppColors.blush,
      AppColors.attention,
      'assets/images/928326556_4557276274532090_8273556112245056116_n.jpeg'),
  medicalCamp('Medical camp', Icons.medical_services_outlined, AppColors.mist,
      AppColors.info, 'assets/images/medical-care-home.webp'),
  visit('Group visit', Icons.groups_2_outlined, AppColors.sage,
      AppColors.forest,
      'assets/images/926217806_1164421312806028_5049947036552117997_n.jpeg'),
  meeting('Meeting', Icons.forum_outlined, AppColors.neutralSoft,
      AppColors.textSecondary,
      'assets/images/926531490_1537441658218585_7656567779330461659_n.jpeg'),
  outing('Outing', Icons.directions_bus_outlined, AppColors.sage,
      AppColors.primary, 'assets/images/fathers-home-desktop.webp'),
  other('Other', Icons.event_outlined, AppColors.cream, AppColors.charcoal,
      'assets/images/food-home.webp');

  const EventType(this.label, this.icon, this.tint, this.accent, this.image);
  final String label;
  final IconData icon;
  final Color tint;
  final Color accent;

  /// A photo from Gandhibhavan that suits this kind of event.
  final String image;

  String get db => switch (this) {
        EventType.medicalCamp => 'medical_camp',
        _ => name,
      };

  static EventType from(Object? v) =>
      EventType.values.where((k) => k.db == v).firstOrNull ?? EventType.other;
}

enum EventStatus {
  planned('Planned'),
  cancelled('Cancelled'),
  done('Held');

  const EventStatus(this.label);
  final String label;

  static EventStatus from(Object? v) =>
      EventStatus.values.where((s) => s.name == v).firstOrNull ??
      EventStatus.planned;
}

/// One thing to get ready ("Order the cake"), maybe given to someone.
@immutable
class EventTask {
  const EventTask({
    required this.id,
    required this.title,
    this.assignee,
    this.position = 0,
    this.doneAt,
    this.doneBy,
  });

  final String id;
  final String title;
  final String? assignee;
  final int position;
  final DateTime? doneAt;
  final String? doneBy;

  bool get done => doneAt != null;
}

/// A house event: celebration, festival, medical camp, visit, meeting or
/// outing — with what still needs doing.
@immutable
class HouseEvent {
  const HouseEvent({
    required this.id,
    required this.title,
    required this.kind,
    required this.startsAt,
    this.endsAt,
    this.allDay = false,
    this.place = '',
    this.forCareTypes = const {},
    this.inCharge,
    this.guests = '',
    this.expectedGuests = 0,
    this.sponsor = '',
    this.notes = '',
    this.status = EventStatus.planned,
    this.statusNote = '',
    this.tasks = const [],
    this.createdBy,
    this.createdAt,
    this.updatedBy,
    this.updatedAt,
  });

  final String id;
  final String title;
  final EventType kind;
  final DateTime startsAt;
  final DateTime? endsAt;
  final bool allDay;
  final String place;

  /// Who it's for. Empty = everyone in the house.
  final Set<CareType> forCareTypes;

  /// The staff member in charge (login id).
  final String? inCharge;

  /// Who is coming from outside: "St. Mary's school, 40 students".
  final String guests;
  final int expectedGuests;
  final String sponsor;
  final String notes;
  final EventStatus status;

  /// Why it was cancelled, or how it went.
  final String statusNote;
  final List<EventTask> tasks;

  final String? createdBy;
  final DateTime? createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  bool get isNew => id.isEmpty;

  /// The day it happens (local midnight).
  DateTime get day => DateTime(startsAt.year, startsAt.month, startsAt.day);

  /// When it is over (for "upcoming" vs "past").
  DateTime get finishesAt =>
      allDay ? day.add(const Duration(days: 1)) : (endsAt ?? startsAt.add(const Duration(hours: 2)));

  bool isPast(DateTime now) => finishesAt.isBefore(now);
  bool isOn(DateTime now) =>
      !isPast(now) && !startsAt.isAfter(now) && status == EventStatus.planned;

  int get tasksDone => tasks.where((t) => t.done).length;

  /// Days from today (0 = today, 1 = tomorrow).
  int daysFrom(DateTime now) =>
      day.difference(DateTime(now.year, now.month, now.day)).inDays;

  /// "6:00 PM – 8:00 PM", "From 10:00 AM", "All day".
  String get timeLabel {
    if (allDay) return 'All day';
    String t(DateTime d) {
      final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final m = d.minute.toString().padLeft(2, '0');
      return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
    }

    final e = endsAt;
    if (e == null) return 'From ${t(startsAt)}';
    return '${t(startsAt)} – ${t(e)}';
  }

  String get forLabel => forCareTypes.isEmpty
      ? 'Everyone'
      : forCareTypes.map((c) => c.label).join(', ');

  HouseEvent copyWith({
    String? title,
    EventType? kind,
    DateTime? startsAt,
    DateTime? Function()? endsAt,
    bool? allDay,
    String? place,
    Set<CareType>? forCareTypes,
    String? Function()? inCharge,
    String? guests,
    int? expectedGuests,
    String? sponsor,
    String? notes,
    EventStatus? status,
    String? statusNote,
    List<EventTask>? tasks,
  }) =>
      HouseEvent(
        id: id,
        title: title ?? this.title,
        kind: kind ?? this.kind,
        startsAt: startsAt ?? this.startsAt,
        endsAt: endsAt != null ? endsAt() : this.endsAt,
        allDay: allDay ?? this.allDay,
        place: place ?? this.place,
        forCareTypes: forCareTypes ?? this.forCareTypes,
        inCharge: inCharge != null ? inCharge() : this.inCharge,
        guests: guests ?? this.guests,
        expectedGuests: expectedGuests ?? this.expectedGuests,
        sponsor: sponsor ?? this.sponsor,
        notes: notes ?? this.notes,
        status: status ?? this.status,
        statusNote: statusNote ?? this.statusNote,
        tasks: tasks ?? this.tasks,
        createdBy: createdBy,
        createdAt: createdAt,
        updatedBy: updatedBy,
        updatedAt: updatedAt,
      );
}

/// A way to start planning quickly: the usual title, kind, time, place and
/// checklist for events Gandhibhavan holds every year.
@immutable
class EventTemplate {
  const EventTemplate(this.name, this.kind, this.icon,
      {this.title, this.startHour = 10, this.hours = 3, this.place = '', this.tasks = const [], this.allDay = false});

  final String name;
  final EventType kind;
  final IconData icon;
  final String? title;
  final int startHour;
  final int hours;
  final bool allDay;
  final String place;
  final List<String> tasks;
}

const eventTemplates = <EventTemplate>[
  EventTemplate('Onam', EventType.festival, Icons.local_florist_outlined,
      title: 'Onam celebration',
      startHour: 10,
      hours: 5,
      place: 'Snehamandir Auditorium',
      tasks: [
        'Pookalam (flower carpet)',
        'Onasadya — order and serving plan',
        'New clothes for residents',
        'Cultural programme and songs',
        'Invite families and well-wishers',
        'Photos for the gallery',
      ]),
  EventTemplate('Christmas', EventType.celebration, Icons.park_outlined,
      title: 'Christmas celebration',
      startHour: 18,
      hours: 2,
      place: 'Snehamandir Auditorium',
      tasks: [
        'Star and crib',
        'Carols practice',
        'Cake and snacks',
        'Gifts for residents',
        'Invite guests',
      ]),
  EventTemplate('Medical camp', EventType.medicalCamp,
      Icons.medical_services_outlined,
      title: 'Free health check-up camp',
      startHour: 9,
      hours: 5,
      place: 'Medical block',
      tasks: [
        'Confirm doctors and hospital team',
        'List residents due for check-ups',
        'Prepare case sheets and old reports',
        'Wheelchairs and helpers for bedridden residents',
        'Tea and water for the medical team',
      ]),
  EventTemplate('Group visit', EventType.visit, Icons.groups_2_outlined,
      title: 'Visit by ',
      startHour: 10,
      hours: 2,
      place: 'Prayer hall',
      tasks: [
        'Confirm number of visitors',
        'Brief the group on house rules',
        'Staff to escort the group',
        'Short programme with residents',
      ]),
  EventTemplate('Birthday party', EventType.celebration, Icons.cake_outlined,
      title: 'Birthday celebration',
      startHour: 16,
      hours: 1,
      place: 'Dining hall',
      tasks: ['Cake', 'Card signed by the staff', 'Photos']),
  EventTemplate('Sponsored meal', EventType.celebration,
      Icons.restaurant_outlined,
      title: 'Special lunch sponsored by ',
      startHour: 12,
      hours: 2,
      place: 'Dining hall',
      tasks: [
        'Confirm menu with the kitchen',
        'Count of meals',
        'Thank-you message and photo for the sponsor',
      ]),
  EventTemplate('Staff meeting', EventType.meeting, Icons.forum_outlined,
      title: 'Monthly staff meeting',
      startHour: 15,
      hours: 1,
      place: 'Office',
      tasks: ['Agenda', 'Minutes']),
  EventTemplate('Outing', EventType.outing, Icons.directions_bus_outlined,
      title: 'Outing to ',
      startHour: 8,
      hours: 8,
      tasks: [
        'Book the vehicle',
        'List of residents going',
        'Medicines and first-aid kit',
        'Food and water',
        'Staff going along',
      ]),
];

/// Places events usually happen — offered as quick picks.
const eventPlaces = [
  'Snehamandir Auditorium',
  'Prayer hall',
  'Dining hall',
  'Medical block',
  'Garden',
  'Office',
];
