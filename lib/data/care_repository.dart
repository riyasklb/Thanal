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

  /// Photo gallery (bundled). The first [featuredCount] lead the carousel.
  static const featuredCount = 6;
  static const gallery = <GalleryPhoto>[
    // ---- featured
    GalleryPhoto(
      path: _meal,
      title: 'Sadya, together',
      caption: 'Lunch on banana leaves — every meal is shared at one long table.',
      category: GalleryCategory.dailyLife,
      aspectRatio: 1.5,
    ),
    GalleryPhoto(
      path: '$_img/906736066_1725034725638939_8466935730966993842_n.jpeg',
      title: 'Cake for the mothers',
      caption: 'The new Mother’s Home opens — cake, sweets and blessings, '
          'shared on the steps.',
      category: GalleryCategory.celebrations,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/896741951_1473908438170780_1512415615489583963_n.jpeg',
      title: 'Lamps at dusk',
      caption: 'Girls of the children’s home light diyas along the garden path.',
      category: GalleryCategory.celebrations,
      aspectRatio: _landscape,
      alignment: Alignment(0.3, 0),
    ),
    GalleryPhoto(
      path: '$_img/873215059_1640354534215932_6678780117349374263_n.jpeg',
      title: 'A dance of welcome',
      caption: 'Girls from the home dance in Kerala sarees for our guests.',
      category: GalleryCategory.celebrations,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/928326464_1019756250444580_2048790909122116697_n.jpeg',
      title: 'The people behind the care',
      caption: 'Staff and volunteers of Gandhibhavan, together in the main hall.',
      category: GalleryCategory.team,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: heroImageUrl,
      title: 'Our home',
      caption: 'Gandhibhavan, Pathanapuram — home to more than a thousand lives.',
      category: GalleryCategory.campus,
      aspectRatio: 1280 / 852,
    ),

    // ---- celebrations
    GalleryPhoto(
      path: '$_img/911422663_1698775508509406_2538926903324470682_n.jpeg',
      title: 'Cutting the cake',
      caption: 'Mothers, staff and guests share the cake at the Mother’s Home '
          'opening.',
      category: GalleryCategory.celebrations,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/927123597_1455090409461702_1649231354897239625_n.jpeg',
      title: 'Festival of lights',
      caption: 'Lamps lit on the steps of the children’s home.',
      category: GalleryCategory.celebrations,
      aspectRatio: _portrait,
    ),
    GalleryPhoto(
      path: '$_img/926563239_1445583413869030_4721976593848758497_n.jpeg',
      title: 'Lamps in hand',
      caption: 'An evening of light, music and prayer.',
      category: GalleryCategory.celebrations,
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

    // ---- events & guests
    GalleryPhoto(
      path: '$_img/906076982_1874075757080206_4233802710198622164_n.jpeg',
      title: 'A warm embrace',
      caption: 'Old friends meet again at the gate on inauguration day.',
      category: GalleryCategory.events,
      aspectRatio: 1432 / 1600,
      alignment: Alignment(0, -0.4),
    ),
    GalleryPhoto(
      path: '$_img/920640393_1185986760631126_8745726173901038589_n.jpeg',
      title: 'Honoured with a ponnada',
      caption: 'One of our mothers is wrapped in a ponnada — a shawl of honour.',
      category: GalleryCategory.events,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/921189092_1483646327045246_5232907579738265090_n.jpeg',
      title: 'A moment of honour',
      caption: 'Applause in the main hall as the ponnada is presented.',
      category: GalleryCategory.events,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/924056648_2424604098277656_7969863544195121489_n.jpeg',
      title: 'A portrait, with love',
      caption: 'A hand-drawn portrait, given as a gift of thanks.',
      category: GalleryCategory.events,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/913914301_1136554589258042_2696275047208440296_n.jpeg',
      title: 'A special release',
      caption: 'Guests and the Gandhibhavan family mark a new release together.',
      category: GalleryCategory.events,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/903908675_2875710276130350_9021254328338451374_n.jpeg',
      title: 'Students around the lamp',
      caption: 'A visiting school group gathers by the nilavilakku in the main '
          'hall.',
      category: GalleryCategory.events,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/933449402_1220424757075337_5888073184935459141_n.jpeg',
      title: 'Old age, in the shade of care',
      caption: '“Karuthal Thanalil Vardhakyam” — a talk on caring for the '
          'elderly at Agora ’26.',
      category: GalleryCategory.events,
      aspectRatio: 1280 / 696,
    ),
    GalleryPhoto(
      path: '$_img/936183836_2103675670337670_7985547526971591454_n.jpeg',
      title: 'Recognised at Agora ’26',
      caption: 'Receiving a memento on stage after the talk.',
      category: GalleryCategory.events,
      aspectRatio: 1078 / 1280,
    ),

    // ---- daily life
    GalleryPhoto(
      path: _gathering,
      title: 'One big family',
      caption: 'Residents, staff and volunteers gather in the courtyard.',
      category: GalleryCategory.dailyLife,
      aspectRatio: 1.5,
    ),
    GalleryPhoto(
      path: '$_img/915716994_1835588774441318_80826994280698923_n.jpeg',
      title: 'A busy morning',
      caption: 'Staff, students and visitors along the main walkway.',
      category: GalleryCategory.dailyLife,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: _courtyard,
      title: 'In the courtyard',
      caption: 'Fresh air and company for residents who use wheelchairs.',
      category: GalleryCategory.dailyLife,
      aspectRatio: 1.5,
    ),

    // ---- care & team
    GalleryPhoto(
      path: _careRoom,
      title: 'Morning rounds',
      caption: 'Caregivers check in with every resident in the women’s wing.',
      category: GalleryCategory.care,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: _ward,
      title: 'Together in the ward',
      caption: 'Staff spend time with residents after morning care.',
      category: GalleryCategory.care,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: '$_img/929595712_1468773154606387_6749584059325328212_n.jpeg',
      title: 'Daily care',
      caption: 'Medicines, meals and a kind word — every day.',
      category: GalleryCategory.care,
      aspectRatio: _landscape,
    ),
    GalleryPhoto(
      path: _team,
      title: 'Our care team',
      caption: 'Nurses, caregivers and volunteers who keep the house running.',
      category: GalleryCategory.team,
      aspectRatio: _landscape,
    ),

    // ---- in the news
    GalleryPhoto(
      path: '$_img/924625605_1172304551801431_1266517986343675494_n.jpeg',
      title: '“Kerala can show the way in caring”',
      caption: 'Report on the inauguration of the new building at Gandhibhavan.',
      category: GalleryCategory.news,
      aspectRatio: 1406 / 1600,
      credit: 'Mathrubhumi',
    ),
    GalleryPhoto(
      path: '$_img/923788718_2159096608056687_2198826160123498112_n.jpeg',
      title: 'A light moment at the opening',
      caption: 'Front-row smiles at the inauguration of the new building.',
      category: GalleryCategory.news,
      aspectRatio: 1406 / 1107,
      credit: 'Mathrubhumi',
    ),
    GalleryPhoto(
      path: '$_img/929646755_1455393369410496_5022205953477816967_n.jpeg',
      title: 'A full page on the new building',
      caption: 'And a promised school building for children with disabilities.',
      category: GalleryCategory.news,
      aspectRatio: 828 / 1281,
      credit: 'Kalapremi',
    ),
    GalleryPhoto(
      path: '$_img/933241363_1705481434485902_7524283458508354378_n.jpeg',
      title: 'On the cover of Snehrajyam',
      caption: 'Our own monthly magazine, on the opening of the new home.',
      category: GalleryCategory.news,
      aspectRatio: 1152 / 1653,
      credit: 'Gandhibhavan Snehrajyam',
    ),
    GalleryPhoto(
      path: '$_img/903973470_1680248776781725_4445988233308926625_n.jpeg',
      title: 'Birthday wishes',
      caption: 'A greeting from the Gandhibhavan family, shared on our pages '
          '(15 November 2026).',
      category: GalleryCategory.news,
      aspectRatio: 1667 / 2048,
      credit: 'Gandhibhavan',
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

  static const house = HouseInfo(
    name: 'Gandhibhavan',
    place: 'Pathanapuram, Kollam',
    residents: 1246,
    capacity: 1390,
    staffOnDuty: 139,
    inHospital: 11,
    onLeave: 6,
  );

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
