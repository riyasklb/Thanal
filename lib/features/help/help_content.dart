import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/auth/app_role.dart';

/// Screens a guide can open with one tap ("Take me there").
enum HelpLink {
  search('Open Find anyone'),
  tour('Open my role guide'),
  myProfile('Open my profile'),
  admission('Start a new admission'),
  care('Open Care today'),
  rooms('Open Rooms & beds'),
  visitors('Open Visitors'),
  donors('Open Donations'),
  events('Open Events'),
  assets('Open Assets'),
  team('Open Team'),
  chats('Open Chats'),
  logins('Open Logins & roles'),
  activity('Open the activity log');

  const HelpLink(this.label);
  final String label;
}

/// Who a guide is for. Plain top-level functions so guides stay `const`.
typedef RoleCheck = bool Function(AppRole role);

bool _all(AppRole r) => true;
bool _residents(AppRole r) => r.seesResidents;
bool _health(AppRole r) => r.seesHealth;
bool _admit(AppRole r) => r.canAdmit;
bool _rooms(AppRole r) => r.seesRooms;
bool _moves(AppRole r) => r.movesResidents;
bool _manageRooms(AppRole r) => r.managesRooms;
bool _visitors(AppRole r) => r.seesVisitors;
bool _donations(AppRole r) => r.seesDonations;
bool _plans(AppRole r) => r != AppRole.staff;
bool _admin(AppRole r) => r.managesLogins;
bool _notAdmin(AppRole r) => !r.managesLogins;
bool _activity(AppRole r) => r.seesActivity;

class HelpTopic {
  const HelpTopic(this.id, this.title, this.blurb, this.icon, this.tint,
      this.accent,
      [this.show = _all]);

  final String id;
  final String title;
  final String blurb;
  final IconData icon;
  final Color tint;
  final Color accent;
  final RoleCheck show;
}

class HelpStep {
  const HelpStep(this.title, [this.detail]);
  final String title;
  final String? detail;
}

class HelpArticle {
  const HelpArticle({
    required this.id,
    required this.topic,
    required this.title,
    required this.summary,
    required this.steps,
    this.tips = const [],
    this.watchOut,
    this.keywords = '',
    this.link,
    this.show = _all,
  });

  final String id;
  final String topic;
  final String title;
  final String summary;
  final List<HelpStep> steps;

  /// "Good to know" — gold callouts.
  final List<String> tips;

  /// One red "Careful" callout.
  final String? watchOut;

  /// Other words people may search with.
  final String keywords;
  final HelpLink? link;
  final RoleCheck show;

  /// Rough reading time — a step is about 15 seconds.
  int get minutes => ((steps.length + tips.length) / 4).ceil().clamp(1, 5);

  String get haystack => [
        title,
        summary,
        keywords,
        watchOut ?? '',
        ...tips,
        for (final s in steps) '${s.title} ${s.detail ?? ''}',
      ].join(' ').toLowerCase();
}

class HelpFaq {
  const HelpFaq(this.question, this.answer,
      {this.topic, this.link, this.show = _all});

  final String question;
  final String answer;
  final String? topic;
  final HelpLink? link;
  final RoleCheck show;

  String get haystack => '$question $answer'.toLowerCase();
}

// --------------------------------------------------------------------------
// Topics
// --------------------------------------------------------------------------

const helpTopics = <HelpTopic>[
  HelpTopic('start', 'Getting started', 'Sign in, PIN, finding your way',
      Icons.waving_hand_rounded, AppColors.sand, AppColors.goldDeep),
  HelpTopic('residents', 'Residents', 'Find, read and update profiles',
      Icons.people_alt_rounded, AppColors.sage, AppColors.forest, _residents),
  HelpTopic('admission', 'New admissions', 'Welcoming someone to stay',
      Icons.person_add_alt_1_rounded, AppColors.blush, AppColors.attention,
      _admit),
  HelpTopic('care', 'Care & medicines', 'Rounds, charts, hospital, vitals',
      Icons.medication_rounded, AppColors.sage, AppColors.primary, _health),
  HelpTopic('rooms', 'Rooms & beds', 'Free beds, moves and care areas',
      Icons.bedroom_parent_rounded, AppColors.sand, AppColors.goldDeep, _rooms),
  HelpTopic('visitors', 'Visitors', 'Check in, passes, thank-yous',
      Icons.how_to_reg_rounded, AppColors.mist, AppColors.info, _visitors),
  HelpTopic('donations', 'Donations & donors', 'Gifts, profiles, special days',
      Icons.volunteer_activism_rounded, AppColors.sand, AppColors.goldDeep,
      _donations),
  HelpTopic('events', 'Events', 'Celebrations, camps and checklists',
      Icons.celebration_rounded, AppColors.blush, AppColors.attention),
  HelpTopic('team', 'Team & chat', 'Calls, WhatsApp and staff chat',
      Icons.forum_rounded, AppColors.sage, AppColors.forest),
  HelpTopic('alerts', 'Notifications', 'The bell and phone alerts',
      Icons.notifications_active_rounded, AppColors.blush, AppColors.attention),
  HelpTopic('assets', 'Assets & repairs', 'Things in the house, fixes',
      Icons.chair_rounded, AppColors.sand, AppColors.goldDeep),
  HelpTopic('admin', 'Logins & admin', 'Logins, PIN resets, activity',
      Icons.key_rounded, AppColors.mist, AppColors.info, _admin),
  HelpTopic('rules', 'Privacy & house rules', 'Keeping everyone safe',
      Icons.shield_rounded, AppColors.mist, AppColors.info),
];

HelpTopic? helpTopic(String id) =>
    helpTopics.where((t) => t.id == id).firstOrNull;

// --------------------------------------------------------------------------
// Guides
// --------------------------------------------------------------------------

const helpArticles = <HelpArticle>[
  // ------------------------------------------------------- Getting started
  HelpArticle(
    id: 'sign-in',
    topic: 'start',
    title: 'Sign in for the first time',
    summary:
        'Your mobile number, a one-time code, then a 6-digit PIN that is only yours.',
    keywords: 'login log in start new code otp first',
    link: HelpLink.tour,
    steps: [
      HelpStep('Type your mobile number',
          'Open Thanal, type your 10-digit number and tap Continue.'),
      HelpStep('Enter the one-time code',
          'A manager made your login and gives you a code. Type it in.'),
      HelpStep('Make your own PIN',
          '6 digits, typed twice. Don’t use your mobile number or 123456.'),
      HelpStep('Take the short tour',
          'It shows what your role can do. Open it again any time from Profile → My role & access.'),
    ],
    tips: [
      'Number not recognised? Your login hasn’t been made yet — ask a manager.',
    ],
  ),
  HelpArticle(
    id: 'find-your-way',
    topic: 'start',
    title: 'Find your way around',
    summary:
        'The menu shows only what your role needs — if something isn’t there, it isn’t broken.',
    keywords: 'menu navigation where tabs sidebar more home',
    link: HelpLink.search,
    steps: [
      HelpStep('Tablet: the menu is on the left',
          'Scroll it, or tap the gold “More ⌄” pill to see the rest.'),
      HelpStep('Phone: the tabs are at the bottom',
          'Home, Residents, Visitors, Team and Profile.'),
      HelpStep('Home is today at a glance',
          'Who is in, the next event, updates and what needs attention.'),
      HelpStep('Profile lists everything else',
          'Every section you can open, your PIN, sign-out and this Help Centre.'),
    ],
    tips: [
      'The search icon finds any resident, donor, visitor or colleague by name or phone.',
    ],
  ),
  HelpArticle(
    id: 'fingerprint',
    topic: 'start',
    title: 'Sign in with your fingerprint',
    summary: 'Skip typing the PIN on a phone that is yours.',
    keywords: 'biometric face id touch quick unlock phone lock',
    steps: [
      HelpStep('Open Profile',
          'Turn on “Sign in with fingerprint” (or “phone lock”).'),
      HelpStep('Confirm it’s you',
          'Touch the sensor, then type your Thanal PIN once.'),
      HelpStep('Next time',
          'Tap the fingerprint button on the PIN screen instead of typing.'),
    ],
    watchOut: 'Only turn this on for your own phone — never on a shared tablet.',
  ),
  HelpArticle(
    id: 'change-pin',
    topic: 'start',
    title: 'Change your PIN',
    summary: 'Pick a new 6-digit PIN whenever you like.',
    keywords: 'password new pin security',
    steps: [
      HelpStep('Profile → Change my PIN'),
      HelpStep('Type your current PIN, then the new one twice'),
      HelpStep('Tap Save new PIN',
          'Fingerprint sign-in, if on, updates by itself.'),
    ],
  ),
  HelpArticle(
    id: 'forgot-pin',
    topic: 'start',
    title: 'Forgot your PIN?',
    summary: 'A manager resets it in a minute — nothing is lost.',
    keywords: 'forgot password locked wait 5 minutes reset',
    steps: [
      HelpStep('Tap “Forgot your PIN?”',
          'It’s on the PIN screen and explains what to do.'),
      HelpStep('Ask a manager',
          'They reset it from Logins & roles and give you a new code.'),
      HelpStep('Sign in again',
          'Your number, the new code, then a fresh PIN of your own.'),
    ],
    tips: [
      'Five wrong tries pauses sign-in for 5 minutes. Wait, then try again.',
    ],
  ),
  HelpArticle(
    id: 'offline',
    topic: 'start',
    title: 'When the internet drops',
    summary: 'Thanal keeps showing what it last loaded and catches up by itself.',
    keywords: 'offline wifi network internet connection sync slow',
    steps: [
      HelpStep('A dark “You’re offline” pill appears',
          'It sits at the top of every screen.'),
      HelpStep('You can still look, but not save',
          'Changes need the internet. Wait, then try again.'),
      HelpStep('Back online',
          'The pill turns green and every list refreshes by itself.'),
    ],
    tips: [
      '“Can’t reach the server”? Move closer to the Wi-Fi and tap Try again.',
    ],
  ),
  HelpArticle(
    id: 'shared-tablet',
    topic: 'start',
    title: 'Using a shared tablet',
    summary: 'One login per person, and sign out when you finish.',
    keywords: 'sign out logout shared device',
    steps: [
      HelpStep('Profile → Sign out', 'Confirm, and the tablet is ready.'),
      HelpStep('The next person signs in as themselves',
          'With their own number and PIN.'),
      HelpStep('Never sign in for someone else',
          'Everything you save carries your name and time.'),
    ],
  ),

  // -------------------------------------------------------------- Residents
  HelpArticle(
    id: 'find-resident',
    topic: 'residents',
    title: 'Find a resident',
    summary: 'Type a few letters — the list narrows as you type.',
    keywords: 'search look up name room',
    link: HelpLink.search,
    show: _residents,
    steps: [
      HelpStep('Open Residents',
          'From the menu on a tablet, or the tab on a phone.'),
      HelpStep('Type a name, nickname or room'),
      HelpStep('Tap the person to open their profile'),
    ],
    tips: [
      'The search icon on Home finds residents, donors, visitors and staff together.',
    ],
  ),
  HelpArticle(
    id: 'resident-profile',
    topic: 'residents',
    title: 'Read a resident’s profile',
    summary: 'Everything about one person, in a few tabs.',
    keywords: 'profile tabs overview health journey timeline family',
    show: _residents,
    steps: [
      HelpStep('Overview',
          'Photo, care type, room & bed, family contacts and key facts.'),
      HelpStep('Health',
          'Allergies, medicines, vitals, appointments, records — care team only.'),
      HelpStep('Visitors',
          'Family and friends who may visit, and past visits.'),
      HelpStep('Journey',
          'Every change, signed with who made it and when.'),
    ],
    tips: [
      'The ⋯ button at the top opens care actions: hospital, appointments and more.',
    ],
  ),
  HelpArticle(
    id: 'edit-resident',
    topic: 'residents',
    title: 'Update a resident’s details',
    summary: 'Keep phone numbers, family and papers up to date.',
    keywords: 'edit change details contact family',
    show: _residents,
    steps: [
      HelpStep('Open their profile and tap Edit'),
      HelpStep('Change what’s new',
          'Phone numbers, family contact, ID papers, nickname.'),
      HelpStep('Save', 'The change appears in their Journey with your name.'),
    ],
    watchOut:
        'Room and bed changes go through “Move to another room”, so the bed map stays right.',
  ),
  HelpArticle(
    id: 'resident-leaves',
    topic: 'residents',
    title: 'When a resident leaves',
    summary: 'Record it properly — nothing is ever deleted.',
    keywords: 'discharge leave left transfer passed away former',
    show: _admin,
    steps: [
      HelpStep('Profile → ⋯ → Record leaving'),
      HelpStep('Choose why',
          'Family, transferred, discharged, passed away, or left without telling us.'),
      HelpStep('Work through the checklist',
          'Each reason has its own paperwork list.'),
      HelpStep('They move to Former residents',
          'Their bed is freed. “Welcome back” puts them on the lists again.'),
    ],
  ),

  // ------------------------------------------------------------- Admissions
  HelpArticle(
    id: 'admit',
    topic: 'admission',
    title: 'Admit a new resident',
    summary: 'Fill in what you know now — papers can come later.',
    keywords: 'new admission admit join intake register',
    link: HelpLink.admission,
    show: _admit,
    steps: [
      HelpStep('Residents → New admission'),
      HelpStep('Photo and name',
          'Type the date of birth, or just an approximate age.'),
      HelpStep('Care type and who brought them',
          'Senior citizen, child, differently-abled, palliative and so on.'),
      HelpStep('Health first',
          'Allergies, medicines they are taking, known conditions.'),
      HelpStep('Room and bed',
          'Pick a free bed, or tap “Decide the bed later”.'),
      HelpStep('Save', 'Missing papers can be added later from their profile.'),
    ],
    tips: [
      'Children: first name only, and never a photo of their face for sharing.',
    ],
  ),
  HelpArticle(
    id: 'admit-papers',
    topic: 'admission',
    title: 'Add papers after admission',
    summary: 'Photograph each paper — it’s kept privately on their profile.',
    keywords: 'documents aadhaar id papers upload scan photo records',
    show: _admit,
    steps: [
      HelpStep('Open the resident’s profile'),
      HelpStep('Go to Documents, or Health → Medical records'),
      HelpStep('Tap Add and take a clear photo',
          'Give it a name people will recognise.'),
    ],
  ),

  // ------------------------------------------------------- Care & medicines
  HelpArticle(
    id: 'med-round',
    topic: 'care',
    title: 'Do a medicine round',
    summary: 'Mark every dose at the time you give it.',
    keywords: 'medicine round dose tablet give refused held morning evening',
    link: HelpLink.care,
    show: _health,
    steps: [
      HelpStep('Care today → Start round'),
      HelpStep('Pick the round',
          'Morning (5–11), Afternoon (11–5) or Evening (5–12).'),
      HelpStep('Tap each dose', 'Given, Refused or Held — as you give it.'),
      HelpStep('Watch the ring fill',
          'Anything still due shows under “Not given today”.'),
    ],
    tips: [
      'A dose due while someone is in hospital is paused, not missed.',
    ],
  ),
  HelpArticle(
    id: 'add-medicine',
    topic: 'care',
    title: 'Add a medicine to the chart',
    summary: 'One row per medicine, with all its times.',
    keywords: 'medicine chart prescription new tablet syrup add',
    show: _health,
    steps: [
      HelpStep('Resident → Health → Medicines → Add'),
      HelpStep('Name, dose and form', 'Tablet, syrup, drops, injection…'),
      HelpStep('When it’s given',
          'Set times, or “Only when needed (SOS)”.'),
      HelpStep('How and how long',
          'After food, before food… ongoing, 5 days, until a date.'),
      HelpStep('What it’s for and who prescribed it',
          'Add a photo of the prescription — it’s filed in Medical records.'),
    ],
    watchOut:
        'If a medicine clashes with an allergy, Thanal won’t save until you tick “The doctor confirmed it is safe”.',
  ),
  HelpArticle(
    id: 'sos-dose',
    topic: 'care',
    title: 'Give a when-needed (SOS) dose',
    summary: 'For fever, pain and the like — recorded with a reason.',
    keywords: 'sos prn when needed fever pain give now',
    show: _health,
    steps: [
      HelpStep('Health → Medicines → Give now'),
      HelpStep('Pick why', 'Fever, pain, can’t sleep…'),
      HelpStep('Done', 'Saved with your name and the time.'),
    ],
    tips: ['Thanal warns when someone has had 3 or more SOS doses in a day.'],
  ),
  HelpArticle(
    id: 'stop-medicine',
    topic: 'care',
    title: 'Change or stop a medicine',
    summary: 'Stop, don’t delete — the history stays.',
    keywords: 'stop change dose edit discontinue',
    show: _health,
    steps: [
      HelpStep('Tap the medicine on the chart'),
      HelpStep('Change the dose or times, or tap Stop',
          'Stopping asks for a reason.'),
      HelpStep('It moves to “Stopped and finished”',
          'Crossed out, and it can be started again later.'),
    ],
  ),
  HelpArticle(
    id: 'hospital',
    topic: 'care',
    title: 'Send someone to hospital',
    summary: 'Their bed is kept and their doses pause.',
    keywords: 'hospital admitted emergency back from hospital',
    show: _health,
    steps: [
      HelpStep('Resident → ⋯ → Send to hospital',
          'Pick the hospital and the reason.'),
      HelpStep('While they’re away',
          'The bed shows blue on the bed map and doses are paused.'),
      HelpStep('When they return: ⋯ → Back from hospital',
          'Thanal can open a follow-up booking already filled in.'),
    ],
  ),
  HelpArticle(
    id: 'appointment',
    topic: 'care',
    title: 'Book a doctor’s appointment',
    summary: 'Booked, reminded, and noted in their Journey.',
    keywords: 'appointment doctor checkup clinic booking',
    link: HelpLink.care,
    show: _health,
    steps: [
      HelpStep('Care today → Book appointment',
          'Or ⋯ on the resident’s profile.'),
      HelpStep('Pick the day, time and doctor or hospital'),
      HelpStep('Afterwards, mark it Done or Missed',
          'A note is added to their Journey.'),
    ],
  ),
  HelpArticle(
    id: 'vitals',
    topic: 'care',
    title: 'Record vitals',
    summary: 'BP, sugar, pulse, temperature, weight — whatever you measured.',
    keywords: 'bp blood pressure sugar pulse temperature weight spo2 vitals',
    show: _health,
    steps: [
      HelpStep('Resident → Health → Vitals → Add'),
      HelpStep('Fill in what you measured', 'Leave the rest empty.'),
      HelpStep('Save straight away', 'So the next shift sees it.'),
    ],
  ),

  // ----------------------------------------------------------- Rooms & beds
  HelpArticle(
    id: 'free-bed',
    topic: 'rooms',
    title: 'Find a free bed',
    summary: 'The big number on Rooms is beds free right now.',
    keywords: 'bed free space vacancy room dormitory available',
    link: HelpLink.rooms,
    show: _rooms,
    steps: [
      HelpStep('Open Rooms'),
      HelpStep('Rooms are grouped by care area',
          'Senior Living, Children’s Home, Palliative Care and more.'),
      HelpStep('Tap “Free beds”', 'Only rooms with space are shown.'),
      HelpStep('Tap a room to see its bed map',
          'Green is free, sage is taken, blue is kept while someone is away.'),
    ],
  ),
  HelpArticle(
    id: 'give-bed',
    topic: 'rooms',
    title: 'Give a bed or move someone',
    summary: 'Every move is saved in the resident’s Journey.',
    keywords: 'move shift transfer room bed allot',
    link: HelpLink.rooms,
    show: _moves,
    steps: [
      HelpStep('Tap a green free bed',
          'Or: resident → Room & bed → Move to another room.'),
      HelpStep('Pick the person and a reason',
          'e.g. “needs ground floor” or “closer to the nurses”.'),
      HelpStep('Done', 'The bed map and their profile update together.'),
    ],
    watchOut:
        'Men’s rooms don’t take women (and the other way round), and closed rooms take nobody new — Thanal will tell you.',
  ),
  HelpArticle(
    id: 'add-room',
    topic: 'rooms',
    title: 'Add or change a room',
    summary: 'Clear names help everyone: “Men’s Hall A”, “Girls’ Room”.',
    keywords: 'add room new dormitory care area block hall edit close',
    link: HelpLink.rooms,
    show: _manageRooms,
    steps: [
      HelpStep('Rooms → Add'),
      HelpStep('Pick the care area',
          'Senior Living, Children’s Home, Palliative Care, Differently-Abled Care…'),
      HelpStep('Name, floor and number of beds'),
      HelpStep('Who it’s for', 'Men, women or anyone, and which care types.'),
    ],
    tips: [
      'Use “Add several” to create many dormitories at once.',
      'Under repair? Close the room instead of removing it — the people there stay.',
    ],
  ),

  // ------------------------------------------------------------------ Visitors
  HelpArticle(
    id: 'check-in',
    topic: 'visitors',
    title: 'Check in a visitor',
    summary: 'Every visitor gets a pass — returning ones take seconds.',
    keywords: 'check in guest gate pass visitor arrive family group',
    link: HelpLink.visitors,
    show: _visitors,
    steps: [
      HelpStep('Visitors → Check in'),
      HelpStep('Type their mobile number',
          'A returning visitor’s details fill in by themselves.'),
      HelpStep('Who they are and who they’re meeting',
          'Family, donor, group, official…'),
      HelpStep('Give the pass number', 'And note who is escorting them.'),
    ],
    tips: ['Every visit is saved to the visitor’s profile automatically.'],
  ),
  HelpArticle(
    id: 'check-out',
    topic: 'visitors',
    title: 'Check a visitor out',
    summary: 'Note what they gave and say thank you.',
    keywords: 'check out leave exit gift thank you whatsapp',
    link: HelpLink.visitors,
    show: _visitors,
    steps: [
      HelpStep('Visitors → In the house → tap the person'),
      HelpStep('Check out', 'Note what they gave, if anything.'),
      HelpStep('Send a thank-you on WhatsApp',
          'One tap opens a ready message.'),
    ],
  ),
  HelpArticle(
    id: 'auto-check-out',
    topic: 'visitors',
    title: 'Automatic check-out',
    summary: 'Visitors who forget to check out are checked out for you.',
    keywords: 'auto automatic checkout check out forgot 4 hours time limit',
    link: HelpLink.visitors,
    show: _visitors,
    steps: [
      HelpStep('Each visitor shows when it will happen',
          '“Auto check-out at 3:15 PM” under their card — amber in the last 30 minutes.'),
      HelpStep('After 4 hours, the house checks them out',
          'Guests and family visits alike, even when no tablet is open.'),
      HelpStep('History says so',
          '“Checked out automatically after 4 hrs”, with the time it happened.'),
      HelpStep('Managers can change the hours',
          'Visitors → the green bar under the numbers → 2 to 8 hours, or Off.'),
    ],
    tips: [
      'Leaving earlier? Check them out as usual, so you can note what they gave and thank them.',
    ],
  ),
  HelpArticle(
    id: 'children-visits',
    topic: 'visitors',
    title: 'Visits to children',
    summary: 'Children meet approved visitors only.',
    keywords: 'child children kids balabhavan approved visitor safety',
    show: _visitors,
    steps: [
      HelpStep('Check the approved list',
          'It’s on the child’s profile under Visitors.'),
      HelpStep('Not on the list?', 'Call the nurse on duty or a manager first.'),
      HelpStep('Always escorted', 'Note who is with them for the whole visit.'),
    ],
    watchOut: 'Never share a child’s photo or full name outside Gandhibhavan.',
  ),

  // -------------------------------------------------------------- Donations
  HelpArticle(
    id: 'record-donation',
    topic: 'donations',
    title: 'Record a donation',
    summary: 'Money, meals or things — with a receipt and a thank-you.',
    keywords: 'donation gift money receipt meal sponsor give',
    link: HelpLink.donors,
    show: _donations,
    steps: [
      HelpStep('Donations → Record donation'),
      HelpStep('Type the donor’s number or name',
          'An existing profile is picked up; a new one is made for you.'),
      HelpStep('What they gave', 'Money, a meal, or things — and how much.'),
      HelpStep('Save', 'Then give the receipt and send a thank-you.'),
    ],
  ),
  HelpArticle(
    id: 'donor-profile',
    topic: 'donations',
    title: 'Donor profiles',
    summary: 'Every gift and visit lands on the donor’s profile — automatically.',
    keywords: 'donor profile photo birthday history sponsor',
    link: HelpLink.donors,
    show: _donations,
    steps: [
      HelpStep('New donor? Add the extras',
          'A photo, their birthday and their place — right on the form.'),
      HelpStep('Donations → Find a donor',
          'See all their gifts, visits and special days.'),
      HelpStep('Call or WhatsApp from the profile'),
    ],
    tips: ['There’s no “save profile” switch — everything is tracked.'],
  ),
  HelpArticle(
    id: 'special-days',
    topic: 'donations',
    title: 'Donor special-day alerts',
    summary:
        'When a donor visits on their birthday or a special day, every staff member is told.',
    keywords: 'birthday anniversary remembrance special day notification donor',
    show: _visitors,
    steps: [
      HelpStep('Add their special days',
          'Birthday, anniversary or a day of remembrance, on the donor profile.'),
      HelpStep('They check in on that day',
          'Everyone gets a notification — 🎂 for a birthday.'),
      HelpStep('It’s first in the bell on Home',
          'With a button to their profile, so you can greet them by name.'),
    ],
    tips: [
      'For a day of remembrance the message is gentle — never “Happy”.',
    ],
  ),

  // ----------------------------------------------------------------- Events
  HelpArticle(
    id: 'plan-event',
    topic: 'events',
    title: 'Plan an event',
    summary: 'Onam, Christmas, a medical camp — with a checklist.',
    keywords: 'event plan celebration onam christmas camp meeting outing',
    link: HelpLink.events,
    show: _plans,
    steps: [
      HelpStep('Profile → Events → Plan',
          'Or start from a template like Onam or Medical camp.'),
      HelpStep('Name, day, time and place'),
      HelpStep('Open “More details”',
          'Add a checklist and give tasks to people.'),
      HelpStep('Share it', '“Copy for WhatsApp” makes a ready message.'),
    ],
  ),
  HelpArticle(
    id: 'event-tasks',
    topic: 'events',
    title: 'Tick off your event tasks',
    summary: 'Your tasks show at the top of Events.',
    keywords: 'task checklist todo tick assigned',
    link: HelpLink.events,
    steps: [
      HelpStep('Open Events', 'Look for “things for you to do”.'),
      HelpStep('Tap a task to tick it', 'It shows your name and the time.'),
      HelpStep('After the day', 'The person in charge marks it as held.'),
    ],
  ),

  // ------------------------------------------------------------ Team & chat
  HelpArticle(
    id: 'find-colleague',
    topic: 'team',
    title: 'Call or WhatsApp a colleague',
    summary: 'Everyone in the house, one tap away.',
    keywords: 'staff colleague phone call whatsapp contact department',
    link: HelpLink.team,
    steps: [
      HelpStep('Open Team'),
      HelpStep('Search by name, job or department'),
      HelpStep('Tap Call, WhatsApp or Message'),
    ],
  ),
  HelpArticle(
    id: 'chat',
    topic: 'team',
    title: 'Chat with colleagues',
    summary: 'One-to-one or in groups — like WhatsApp, but private to the house.',
    keywords: 'chat message group photo whatsapp talk send',
    link: HelpLink.chats,
    steps: [
      HelpStep('Open Chats',
          'From the tablet menu, or the bubble on Home.'),
      HelpStep('Start a chat', 'With one person, or make a group.'),
      HelpStep('Send text or a photo',
          'Swipe a message right to reply to it.'),
      HelpStep('Read the ticks',
          '✓ sent, blue ✓✓ read. A red ! didn’t send — tap to try again.'),
    ],
    tips: [
      'Notifications show who wrote, never the message — residents’ details stay off the lock screen.',
    ],
  ),

  // ---------------------------------------------------------- Notifications
  HelpArticle(
    id: 'bell',
    topic: 'alerts',
    title: 'The bell on Home',
    summary: 'Everything that needs you now, most urgent first.',
    keywords: 'bell notice alert attention urgent today',
    steps: [
      HelpStep('The number on the bell',
          'Things that need someone now.'),
      HelpStep('Open it',
          'Today’s notices first, then what’s coming up.'),
      HelpStep('Tap a notice’s button', 'It takes you straight there.'),
    ],
  ),
  HelpArticle(
    id: 'push',
    topic: 'alerts',
    title: 'Turn on phone notifications',
    summary: 'So you hear about chats, urgent repairs and special visitors.',
    keywords: 'notification push sound allow settings not getting',
    steps: [
      HelpStep('When Thanal asks, tap Allow'),
      HelpStep('Said no by mistake?',
          'Phone Settings → Apps → Thanal → Notifications → allow.'),
      HelpStep('Tap a notification', 'Thanal opens the right screen.'),
    ],
  ),

  // ------------------------------------------------------------------ Assets
  HelpArticle(
    id: 'add-asset',
    topic: 'assets',
    title: 'Add something to the list',
    summary: 'Beds, fans, fridges, wheelchairs — and where they are.',
    keywords: 'asset item furniture appliance add inventory',
    link: HelpLink.assets,
    steps: [
      HelpStep('Assets → Add'),
      HelpStep('Name it and pick the kind'),
      HelpStep('Choose the room it’s in',
          'Add a photo and service dates if you know them.'),
    ],
  ),
  HelpArticle(
    id: 'report-problem',
    topic: 'assets',
    title: 'Report something broken',
    summary: 'Say what’s wrong — the right people hear about it.',
    keywords: 'broken repair problem fix not working fault issue complaint',
    link: HelpLink.assets,
    steps: [
      HelpStep('Assets → Report a problem',
          'Find the thing by name, room or tag.'),
      HelpStep('Say what’s wrong and how urgent'),
      HelpStep('Follow it', 'You’ll see when it’s being fixed and when it’s done.'),
    ],
    tips: ['Urgent problems alert the managers straight away.'],
  ),

  // ------------------------------------------------------------------- Admin
  HelpArticle(
    id: 'create-login',
    topic: 'admin',
    title: 'Give someone a login',
    summary: 'One login per person — never share one.',
    keywords: 'login account new staff user create role access',
    link: HelpLink.logins,
    show: _admin,
    steps: [
      HelpStep('Profile → Logins & roles → Add login'),
      HelpStep('Pick the person',
          'Find them in the staff list, or type name and mobile number.'),
      HelpStep('Choose what they can do',
          'Nurse or front office. The Super Admin can also make managers.'),
      HelpStep('Create login',
          'They sign in with their number and make their own PIN.'),
    ],
  ),
  HelpArticle(
    id: 'reset-pin',
    topic: 'admin',
    title: 'Reset someone’s PIN',
    summary: 'They’ll be back in within a minute.',
    keywords: 'reset pin forgot locked help colleague',
    link: HelpLink.logins,
    show: _admin,
    steps: [
      HelpStep('Logins & roles → tap the person'),
      HelpStep('Reset PIN', 'Give them the new code in person.'),
      HelpStep('They sign in and make a fresh PIN'),
    ],
  ),
  HelpArticle(
    id: 'turn-off-login',
    topic: 'admin',
    title: 'When someone leaves the job',
    summary: 'Turn off their login the same day.',
    keywords: 'left job resign remove disable turn off login',
    link: HelpLink.logins,
    show: _admin,
    steps: [
      HelpStep('Logins & roles → tap the person'),
      HelpStep('Turn off the login', 'They can’t sign in any more.'),
      HelpStep('Their history stays', 'Everything they did is still signed.'),
    ],
  ),
  HelpArticle(
    id: 'activity',
    topic: 'admin',
    title: 'The activity log',
    summary: 'Who did what, and when — for every change.',
    keywords: 'audit log history who changed activity',
    link: HelpLink.activity,
    show: _activity,
    steps: [
      HelpStep('Profile → Activity log'),
      HelpStep('Read it like a diary', 'Newest first, with names and times.'),
      HelpStep('Look through it now and then',
          'It keeps the records honest.'),
    ],
  ),

  // ------------------------------------------------------------- House rules
  HelpArticle(
    id: 'house-rules',
    topic: 'rules',
    title: 'House rules for everyone',
    summary: 'Five promises that keep residents and staff safe.',
    keywords: 'rules privacy policy screenshot pin children',
    steps: [
      HelpStep('Your PIN is yours',
          'Never share it, and never sign in for someone else.'),
      HelpStep('Sign out on shared devices', 'From Profile, when you finish.'),
      HelpStep('Protect the children',
          'First name only, approved visitors only, no photos of faces.'),
      HelpStep('Residents’ privacy',
          'What you see in Thanal stays in Gandhibhavan. No screenshots.'),
      HelpStep('Everything is signed',
          'What you add is saved with your name and time — be accurate.'),
    ],
  ),
];

HelpArticle? helpArticle(String id) =>
    helpArticles.where((a) => a.id == id).firstOrNull;

// --------------------------------------------------------------------------
// Common questions
// --------------------------------------------------------------------------

const helpFaqs = <HelpFaq>[
  HelpFaq('A colleague sees a section I don’t. Is my app broken?',
      'No. Thanal shows each role only what it needs. If your work needs more, ask your manager to change your role.',
      topic: 'start', link: HelpLink.tour),
  HelpFaq('Does Thanal work without internet?',
      'You can keep looking at what was last loaded. Saving waits until the internet is back — the pill at the top tells you.',
      topic: 'start'),
  HelpFaq('I made a mistake. Can I undo it?',
      'Edit it and save the right value. Every change is kept with your name, so correcting is better than deleting.',
      topic: 'start'),
  HelpFaq('It says to wait 5 minutes before signing in.',
      'Five wrong PINs pause sign-in for 5 minutes. Wait, then try again — or ask a manager to reset your PIN.',
      topic: 'start'),
  HelpFaq('Who can see residents’ health records?',
      'Only the care team: nurses, managers and the Super Admin. Front office sees basic details only.',
      topic: 'residents', show: _residents),
  HelpFaq('Why does a dose say “paused”?',
      'The resident was out at hospital when it was due. Paused doses don’t count as missed.',
      topic: 'care', show: _health),
  HelpFaq('Why won’t Thanal put this person in that room?',
      'The room is full, closed, or for men or women only. Pick another room, or ask a manager to change it.',
      topic: 'rooms', show: _moves, link: HelpLink.rooms),
  HelpFaq('Do I need to switch on “save donor profile”?',
      'No — every gift and visit is saved to a donor profile automatically. Anonymous gifts go to “Anonymous”.',
      topic: 'donations', show: _donations),
  HelpFaq('How did everyone know a donor had a birthday today?',
      'When a donor checks in on a special day, Thanal tells all staff and puts it first in the bell on Home.',
      topic: 'donations', show: _visitors),
  HelpFaq('Why does a visit say “Checked out automatically”?',
      'Nobody checked them out, so Thanal did it when the time limit ran out (4 hours unless a manager changed it).',
      topic: 'visitors', show: _visitors),
  HelpFaq('Can anyone read my chats?',
      'Only the people in the chat. Notifications show who wrote — never the message itself.',
      topic: 'team', link: HelpLink.chats),
  HelpFaq('A new colleague needs a login.',
      'Ask a manager — it takes a minute in Logins & roles.',
      topic: 'admin', show: _notAdmin),
  HelpFaq('A new colleague needs a login.',
      'Profile → Logins & roles → Add login. They make their own PIN when they first sign in.',
      topic: 'admin', show: _admin, link: HelpLink.logins),
];

// --------------------------------------------------------------------------
// Start here — five guides per role
// --------------------------------------------------------------------------

List<String> quickStartFor(AppRole role) => switch (role) {
      AppRole.superAdmin => const [
          'find-your-way', 'create-login', 'activity', 'add-room', 'bell'],
      AppRole.manager => const [
          'find-your-way', 'create-login', 'reset-pin', 'bell', 'plan-event'],
      AppRole.nurse => const [
          'find-your-way', 'med-round', 'add-medicine', 'admit', 'give-bed'],
      AppRole.frontOffice => const [
          'find-your-way', 'check-in', 'record-donation', 'special-days',
          'check-out'],
      AppRole.staff => const [
          'sign-in', 'find-your-way', 'find-colleague', 'chat', 'house-rules'],
    };

/// Shown as chips under the search box.
List<String> popularFor(AppRole role) => switch (role) {
      AppRole.nurse => const ['med-round', 'admit', 'hospital', 'forgot-pin'],
      AppRole.frontOffice =>
        const ['check-in', 'record-donation', 'free-bed', 'forgot-pin'],
      AppRole.staff => const ['chat', 'report-problem', 'forgot-pin'],
      _ => const ['create-login', 'free-bed', 'reset-pin', 'offline'],
    };

// --------------------------------------------------------------------------
// Search
// --------------------------------------------------------------------------

class HelpResults {
  const HelpResults(this.articles, this.faqs);
  final List<HelpArticle> articles;
  final List<HelpFaq> faqs;
  bool get isEmpty => articles.isEmpty && faqs.isEmpty;
}

/// Every word must appear somewhere; titles rank highest.
HelpResults searchHelp(String query, AppRole role) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.length > 1)
      .toList();
  if (words.isEmpty) return const HelpResults([], []);
  final scored = <(HelpArticle, int)>[];
  for (final a in helpArticles) {
    if (!a.show(role)) continue;
    final hay = a.haystack;
    if (!words.every(hay.contains)) continue;
    final t = a.title.toLowerCase();
    var score = 0;
    for (final w in words) {
      if (t.contains(w)) score += 5;
      if (a.keywords.contains(w)) score += 3;
      if (a.summary.toLowerCase().contains(w)) score += 2;
      score += 1;
    }
    scored.add((a, score));
  }
  scored.sort((x, y) => y.$2.compareTo(x.$2));
  final faqs = [
    for (final f in helpFaqs)
      if (f.show(role) && words.every(f.haystack.contains)) f
  ];
  return HelpResults([for (final s in scored) s.$1], faqs);
}
