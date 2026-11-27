import 'package:flutter/material.dart';

import 'models.dart';

/// Prototype data source for Gandhibhavan International Trust.
///
/// Every resident, staff name and figure below is fictional sample data. Replace with a
/// Supabase-backed implementation later — screens only use this API.
class CareRepository {
  CareRepository({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;


  /// Simulated latency so loading skeletons are visible.
  Future<void> warmUp() =>
      Future<void>.delayed(const Duration(milliseconds: 1000));

  /// Signed-in user's profile photo (illustration, Pixabay).
  static const userPhotoUrl =
      'https://images.squarespace-cdn.com/content/v1/638f52162f1c55090dc1a9fc/46e1d1c1-4c4f-42e8-bb73-d803e9745475/David+Person%2C+M.D.+Orthopedic+Hand+Surgeon+in+San+Antonio+at+the+the+Hand+and+Upper+Extremity+Center+of+San+Antonio';

  /// Keeps the child and the star inside a round crop of this tall image.
  static const userPhotoAlignment = Alignment(0, 0.24);

  // House photos (bundled in assets/images).
  static const _img = 'assets/images';
  static const heroImageUrl = '$_img/fathers-home-desktop.webp';
  static const _meal = '$_img/food-home.webp';
  static const _courtyard = '$_img/medical-care-home.webp';
  static const _gathering = '$_img/safe-shelter-home.webp';
  static const _lamps = '$_img/928326556_4557276274532090_8273556112245056116_n.jpeg';
  static const _team = '$_img/926217806_1164421312806028_5049947036552117997_n.jpeg';
  static const _ward = '$_img/926531490_1537441658218585_7656567779330461659_n.jpeg';
  static const _careRoom = '$_img/925489309_977346291774209_6570145764664105641_n.jpeg';

  static const _landscape = 2048 / 1365;
  static const _portrait = 1365 / 2048;

  /// Photo gallery (bundled). Featured photos lead the carousel.
  static const gallery = <GalleryPhoto>[
    GalleryPhoto(
      path: _meal,
      title: 'Sadya, together',
      caption: 'Lunch on banana leaves — every meal is shared at one long table.',
      category: GalleryCategory.dailyLife,
      aspectRatio: 1.5,
    ),
    GalleryPhoto(
      path: '$_img/927123597_1455090409461702_1649231354897239625_n.jpeg',
      title: 'Festival of lights',
      caption: 'Lamps lit on the steps of the children’s home.',
      category: GalleryCategory.celebrations,
      aspectRatio: _portrait,
    ),
    GalleryPhoto(
      path: heroImageUrl,
      title: 'Our home',
      caption: 'Gandhibhavan, Pathanapuram — home to more than a thousand lives.',
      category: GalleryCategory.campus,
      aspectRatio: 1280 / 852,
    ),
    GalleryPhoto(
      path: _gathering,
      title: 'One big family',
      caption: 'Residents, staff and volunteers gather in the courtyard.',
      category: GalleryCategory.dailyLife,
      aspectRatio: 1.5,
    ),
    GalleryPhoto(
      path: _team,
      title: 'Our care team',
      caption: 'Nurses, caregivers and volunteers who keep the house running.',
      category: GalleryCategory.team,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/926563239_1445583413869030_4721976593848758497_n.jpeg',
      title: 'Lamps in hand',
      caption: 'An evening of light, music and prayer.',
      category: GalleryCategory.celebrations,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: _careRoom,
      title: 'Morning rounds',
      caption: 'Caregivers check in with every resident in the women’s wing.',
      category: GalleryCategory.care,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/927852992_2228680718523382_6106201929778282606_n.jpeg',
      title: 'Little lights',
      caption: 'Two friends and their lamps.',
      category: GalleryCategory.celebrations,
      aspectRatio: _portrait,
    ),
    GalleryPhoto(
      path: _courtyard,
      title: 'In the courtyard',
      caption: 'Fresh air and company for residents who use wheelchairs.',
      category: GalleryCategory.dailyLife,
      aspectRatio: 1.5,
    ),
    GalleryPhoto(
      path: _ward,
      title: 'Together in the ward',
      caption: 'Staff spend time with residents after morning care.',
      category: GalleryCategory.care,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/924512060_1416198450305741_6952080022036307231_n.jpeg',
      title: 'Evening glow',
      caption: 'Lighting the lamps along the veranda.',
      category: GalleryCategory.celebrations,
      aspectRatio: _portrait,
    ),
    GalleryPhoto(
      path: _lamps,
      title: 'A row of lamps',
      caption: 'Hundreds of diyas, one quiet evening.',
      category: GalleryCategory.celebrations,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/929595712_1468773154606387_6749584059325328212_n.jpeg',
      title: 'Daily care',
      caption: 'Medicines, meals and a kind word — every day.',
      category: GalleryCategory.care,
      aspectRatio: _landscape,
    ),
  ];

  /// "Our Home" film on Gandhi Bhavan's Facebook page.
  static const ourHomeVideoUrl =
      'https://www.facebook.com/reel/2322846828256826';

  static const moments = <Moment>[
    Moment(kind: MomentKind.photos, label: 'Photos', imageUrl: _meal),
    Moment(
      kind: MomentKind.videos,
      label: 'Videos',
      imageUrl: _courtyard,
      imageAlignment: Alignment(-0.2, 0),
    ),
    Moment(kind: MomentKind.brand, label: 'Gandhibhavan'),
    Moment(kind: MomentKind.events, label: 'Events', imageUrl: _lamps),
    Moment(kind: MomentKind.homes, label: 'Our team', imageUrl: _team),
  ];

  /// Next house-wide celebration.
  HouseEvent nextEvent() {
    var date = DateTime(_now.year, 12, 24);
    if (date.isBefore(DateTime(_now.year, _now.month, _now.day))) {
      date = DateTime(_now.year + 1, 12, 24);
    }
    return HouseEvent(
      date: date,
      title: 'Christmas Celebration',
      time: '6:00 PM – 8:00 PM',
      place: 'Snehamandir Auditorium',
      imageUrl: _gathering,
    );
  }

  List<HouseUpdate> updates() => [
        HouseUpdate(
          title: 'Health Camp Announcement',
          body: 'Free health check-up camp on 30th November for all residents.',
          at: _now.subtract(const Duration(hours: 2)),
          icon: Icons.campaign_outlined,
          imageUrl: _ward,
        ),
        HouseUpdate(
          title: 'Donation received',
          body: '₹42,350 raised this week through the 1 Rupee Revolution.',
          at: _now.subtract(const Duration(hours: 26)),
          icon: Icons.volunteer_activism_outlined,
          imageUrl: _careRoom,
        ),
      ];

  static const house = HouseInfo(
    name: 'Gandhibhavan',
    place: 'Pathanapuram, Kollam',
    residents: 1246,
    capacity: 1390,
    staffOnDuty: 139,
    inHospital: 11,
    onLeave: 6,
  );

  // ---------------------------------------------------------------- Today

  List<AttentionItem> attention() => const [
        AttentionItem(
          title: 'Doctor review overdue',
          detail: 'Thankamma P. · Palliative ward',
          urgency: Urgency.overdue,
          icon: Icons.medical_services_outlined,
          when: '2 days',
          residentId: 'GB-P-0318',
        ),
        AttentionItem(
          title: 'Evening medication round',
          detail: 'Palliative ward · 143 residents',
          urgency: Urgency.today,
          icon: Icons.medication_outlined,
          when: '8:00 PM',
          action: AttentionAction.medicationRound,
        ),
        AttentionItem(
          title: 'Sugar check before dinner',
          detail: 'Elders’ block · 38 residents',
          urgency: Urgency.today,
          icon: Icons.bloodtype_outlined,
          when: '6:30 PM',
        ),
        AttentionItem(
          title: 'CWC review hearing',
          detail: 'Ananya R. · Child Welfare Committee',
          urgency: Urgency.upcoming,
          icon: Icons.gavel_rounded,
          when: 'In 3 days',
          residentId: 'GB-C-0142',
        ),
        AttentionItem(
          title: 'Low stock: adult diapers',
          detail: 'Stores · about 4 days left',
          urgency: Urgency.upcoming,
          icon: Icons.inventory_2_outlined,
          when: 'This week',
        ),
      ];

  List<ScheduleEvent> todaySchedule() {
    DateTime t(int h, int m) =>
        DateTime(_now.year, _now.month, _now.day, h, m);
    return [
      ScheduleEvent(
        start: t(9, 0),
        minutes: 90,
        title: 'Doctor’s ward round',
        detail: 'Dr. Anil Kumar · Palliative ward',
        kind: EventKind.medical,
      ),
      ScheduleEvent(
        start: t(10, 30),
        minutes: 60,
        title: 'Physiotherapy group',
        detail: 'Special school · 18 students',
        kind: EventKind.therapy,
      ),
      ScheduleEvent(
        start: t(11, 0),
        minutes: 60,
        title: 'Family visit',
        detail: 'Mariamma J. · Elders’ block',
        kind: EventKind.visit,
      ),
      ScheduleEvent(
        start: t(16, 0),
        minutes: 45,
        title: 'Evening prayer & bhajan',
        detail: 'Snehamandir Auditorium',
        kind: EventKind.community,
      ),
      ScheduleEvent(
        start: t(18, 0),
        minutes: 60,
        title: 'Group counselling',
        detail: 'Recovery unit · Dr. Meera',
        kind: EventKind.counselling,
      ),
    ];
  }

  List<ActivityItem> recentActivity() {
    DateTime t(int d, int h, int m) =>
        DateTime(_now.year, _now.month, _now.day - d, h, m);
    return [
      ActivityItem(
        kind: ActivityKind.admission,
        title: 'New admission',
        detail: 'Elderly man referred by Kollam police',
        at: t(0, 9, 42),
      ),
      ActivityItem(
        kind: ActivityKind.medication,
        title: 'Morning medication round done',
        detail: 'Palliative ward · 143 of 143 given',
        at: t(0, 9, 5),
      ),
      ActivityItem(
        kind: ActivityKind.donation,
        title: 'Donation received',
        detail: '₹42,350 · 1 Rupee Revolution',
        at: t(1, 17, 30),
      ),
      ActivityItem(
        kind: ActivityKind.visit,
        title: 'Visitor checked out',
        detail: 'Liji J. visited Mariamma J.',
        at: t(1, 12, 15),
      ),
    ];
  }
}
