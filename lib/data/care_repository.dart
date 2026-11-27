import 'package:flutter/material.dart';

import 'models.dart';

/// Prototype data source for Gandhibhavan International Trust.
///
/// Home names follow the Trust's public facilities; every resident,
/// staff name and figure below is fictional sample data. Replace with a
/// Supabase-backed implementation later — screens only use this API.
class CareRepository {
  CareRepository({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  static const organization = 'Gandhibhavan';
  static const organizationLine = 'International Trust · Pathanapuram';

  /// Simulated latency so loading skeletons are visible.
  Future<void> warmUp() =>
      Future<void>.delayed(const Duration(milliseconds: 1000));

  // ---------------------------------------------------------------- Homes

  static const homes = <CareHome>[
    CareHome(
      id: 'children',
      name: 'Children’s Home',
      shortName: 'Children’s Home',
      careType: CareType.children,
      residents: 96,
      capacity: 120,
      staffOnDuty: 14,
      onLeave: 2,
    ),
    CareHome(
      id: 'gurukarunya',
      name: 'Gurukarunya Mandiram',
      shortName: 'Gurukarunya',
      careType: CareType.elders,
      residents: 312,
      capacity: 340,
      staffOnDuty: 28,
      inHospital: 4,
      onLeave: 1,
    ),
    CareHome(
      id: 'vayosanthwanam',
      name: 'Vayosanthwanam Palliative Shelter',
      shortName: 'Vayosanthwanam',
      careType: CareType.palliative,
      residents: 148,
      capacity: 160,
      staffOnDuty: 32,
      inHospital: 5,
    ),
    CareHome(
      id: 'special-school',
      name: 'Special School & Hostel',
      shortName: 'Special School',
      careType: CareType.specialNeeds,
      residents: 184,
      capacity: 200,
      staffOnDuty: 22,
      onLeave: 3,
    ),
    CareHome(
      id: 'irca',
      name: 'IRCA De-Addiction Centre',
      shortName: 'IRCA Centre',
      careType: CareType.recovery,
      residents: 46,
      capacity: 60,
      staffOnDuty: 9,
    ),
    CareHome(
      id: 'women',
      name: 'Women’s Care Home',
      shortName: 'Women’s Home',
      careType: CareType.women,
      residents: 236,
      capacity: 260,
      staffOnDuty: 18,
      inHospital: 1,
    ),
    CareHome(
      id: 'men',
      name: 'Men’s Care Home',
      shortName: 'Men’s Home',
      careType: CareType.elders,
      residents: 224,
      capacity: 250,
      staffOnDuty: 16,
      inHospital: 1,
    ),
  ];

  static CareHome homeById(String id) => homes.firstWhere((h) => h.id == id);

  // ------------------------------------------------------------ Residents

  List<Resident> residents() {
    DateTime ago(int days) => _now.subtract(Duration(days: days));
    DateTime at(int dayOffset, int h, int m) =>
        DateTime(_now.year, _now.month, _now.day + dayOffset, h, m);

    return [
      Resident(
        id: 'GB-C-0142',
        fullName: 'Ananya Ramesh',
        age: 9,
        gender: 'Female',
        careType: CareType.children,
        homeId: 'children',
        room: 'Lotus dorm · Bed 4',
        admittedOn: ago(390),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'O+',
        diet: 'Regular',
        caseWorker: 'Bindu Thomas',
        allergies: const ['Peanuts'],
        goals: const [
          CareGoal(title: 'Reading at class level', progress: 0.7),
          CareGoal(title: 'Weekly counselling', progress: 0.85),
          CareGoal(title: 'Family restoration assessment', progress: 0.4),
        ],
        contacts: const [
          Contact(name: 'Sathi R.', relation: 'Aunt', phoneLast4: '4521'),
        ],
        legal: LegalInfo(
          authority: 'Child Welfare Committee, Kollam',
          caseNumber: 'CWC/KLM/2025/0456',
          status: 'Under review',
          nextHearing: at(3, 11, 0),
          guardian: 'Sathi R. (Aunt)',
        ),
        timeline: [
          ActivityItem(
            kind: ActivityKind.note,
            title: 'Progress note',
            detail: 'Won the drawing competition at school.',
            at: at(-1, 17, 10),
          ),
          ActivityItem(
            kind: ActivityKind.visit,
            title: 'Family visit',
            detail: 'Aunt visited for 1 hr.',
            at: at(-6, 11, 0),
          ),
        ],
      ),
      Resident(
        id: 'GB-C-0129',
        fullName: 'Arjun Suresh',
        age: 12,
        gender: 'Male',
        careType: CareType.children,
        homeId: 'children',
        room: 'Banyan dorm · Bed 11',
        admittedOn: ago(820),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'B+',
        diet: 'Regular',
        caseWorker: 'Bindu Thomas',
        conditions: const ['Mild asthma'],
        medications: const [
          Medication(
              name: 'Salbutamol inhaler',
              dose: 'As needed',
              time: TimeOfDay(hour: 8, minute: 0),
              given: true),
        ],
        goals: const [
          CareGoal(title: 'Class 7 exams', progress: 0.55),
          CareGoal(title: 'Football coaching', progress: 0.9),
        ],
        legal: LegalInfo(
          authority: 'Child Welfare Committee, Kollam',
          caseNumber: 'CWC/KLM/2024/0213',
          status: 'Adoption eligibility assessment',
          nextHearing: at(12, 14, 0),
        ),
      ),
      Resident(
        id: 'GB-E-1104',
        fullName: 'Kamalakshi Amma',
        age: 82,
        gender: 'Female',
        careType: CareType.elders,
        homeId: 'gurukarunya',
        room: 'Block B · Room 12',
        admittedOn: ago(1460),
        status: ResidentStatus.present,
        mobility: Mobility.assisted,
        bloodGroup: 'A+',
        diet: 'Diabetic, soft',
        caseWorker: 'Rajesh Pillai',
        conditions: const ['Type 2 diabetes', 'Hypertension', 'Osteoarthritis'],
        medications: const [
          Medication(
              name: 'Metformin',
              dose: '500 mg',
              time: TimeOfDay(hour: 8, minute: 0),
              given: true),
          Medication(
              name: 'Amlodipine',
              dose: '5 mg',
              time: TimeOfDay(hour: 9, minute: 0),
              given: true),
          Medication(
              name: 'Metformin',
              dose: '500 mg',
              time: TimeOfDay(hour: 20, minute: 0)),
        ],
        goals: const [
          CareGoal(title: 'Walk 15 minutes daily with support', progress: 0.6),
          CareGoal(title: 'Sugar within range', progress: 0.75),
        ],
        contacts: const [
          Contact(name: 'Prakash K.', relation: 'Nephew', phoneLast4: '7710'),
        ],
        vitals: Vitals(
          bloodPressure: '138/86',
          sugar: '142 mg/dL',
          pulse: 78,
          spo2: 97,
          takenAt: at(0, 7, 30),
        ),
        timeline: [
          ActivityItem(
            kind: ActivityKind.health,
            title: 'Vitals recorded',
            detail: 'BP 138/86 · Sugar 142',
            at: at(0, 7, 30),
          ),
        ],
      ),
      Resident(
        id: 'GB-E-1187',
        fullName: 'Gopinathan Nair',
        age: 76,
        gender: 'Male',
        careType: CareType.elders,
        homeId: 'gurukarunya',
        room: 'Block A · Room 3',
        admittedOn: ago(610),
        status: ResidentStatus.hospital,
        mobility: Mobility.wheelchair,
        bloodGroup: 'O−',
        diet: 'Low salt',
        caseWorker: 'Rajesh Pillai',
        conditions: const ['Post-stroke recovery'],
        medications: const [
          Medication(name: 'Aspirin', dose: '75 mg', time: TimeOfDay(hour: 9, minute: 0)),
          Medication(name: 'Atorvastatin', dose: '20 mg', time: TimeOfDay(hour: 21, minute: 0)),
        ],
        vitals: Vitals(
          bloodPressure: '150/92',
          sugar: '118 mg/dL',
          pulse: 84,
          spo2: 95,
          takenAt: at(-1, 18, 0),
        ),
      ),
      Resident(
        id: 'GB-E-1211',
        fullName: 'Mariamma Joseph',
        age: 79,
        gender: 'Female',
        careType: CareType.elders,
        homeId: 'gurukarunya',
        room: 'Block C · Room 7',
        admittedOn: ago(300),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'B+',
        diet: 'Vegetarian',
        caseWorker: 'Asha Mathew',
        contacts: const [
          Contact(name: 'Liji J.', relation: 'Daughter', phoneLast4: '3398'),
        ],
      ),
      Resident(
        id: 'GB-P-0318',
        fullName: 'Thankamma Pillai',
        age: 91,
        gender: 'Female',
        careType: CareType.palliative,
        homeId: 'vayosanthwanam',
        room: 'Ward 2 · Bed 9',
        admittedOn: ago(220),
        status: ResidentStatus.present,
        mobility: Mobility.bedridden,
        bloodGroup: 'A−',
        diet: 'Liquid, 2-hourly',
        caseWorker: 'Sr. Grace',
        allergies: const ['Sulfa drugs'],
        conditions: const ['Advanced dementia', 'Pressure-care plan'],
        medications: const [
          Medication(
              name: 'Paracetamol',
              dose: '500 mg',
              time: TimeOfDay(hour: 8, minute: 0),
              given: true),
          Medication(
              name: 'Lactulose',
              dose: '10 ml',
              time: TimeOfDay(hour: 14, minute: 0)),
          Medication(
              name: 'Paracetamol',
              dose: '500 mg',
              time: TimeOfDay(hour: 20, minute: 0)),
        ],
        goals: const [
          CareGoal(title: 'Turn every 2 hours', progress: 0.9),
          CareGoal(title: 'Comfort & pain score ≤ 2', progress: 0.8),
        ],
        vitals: Vitals(
          bloodPressure: '110/70',
          sugar: '104 mg/dL',
          pulse: 72,
          spo2: 94,
          takenAt: at(0, 6, 45),
        ),
      ),
      Resident(
        id: 'GB-P-0342',
        fullName: 'Sarojini Kumari',
        age: 88,
        gender: 'Female',
        careType: CareType.palliative,
        homeId: 'vayosanthwanam',
        room: 'Ward 1 · Bed 3',
        admittedOn: ago(95),
        status: ResidentStatus.present,
        mobility: Mobility.bedridden,
        bloodGroup: 'O+',
        diet: 'Soft',
        caseWorker: 'Sr. Grace',
        conditions: const ['Parkinson’s disease'],
        medications: const [
          Medication(name: 'Levodopa/Carbidopa', dose: '110 mg', time: TimeOfDay(hour: 8, minute: 0), given: true),
          Medication(name: 'Levodopa/Carbidopa', dose: '110 mg', time: TimeOfDay(hour: 14, minute: 0)),
          Medication(name: 'Levodopa/Carbidopa', dose: '110 mg', time: TimeOfDay(hour: 20, minute: 0)),
        ],
      ),
      Resident(
        id: 'GB-S-0731',
        fullName: 'Rahul Mohan',
        age: 15,
        gender: 'Male',
        careType: CareType.specialNeeds,
        homeId: 'special-school',
        room: 'Hostel 2 · Room 5',
        admittedOn: ago(1300),
        status: ResidentStatus.present,
        mobility: Mobility.wheelchair,
        bloodGroup: 'AB+',
        diet: 'Regular',
        caseWorker: 'Divya Nair',
        conditions: const ['Cerebral palsy'],
        medications: const [
          Medication(name: 'Baclofen', dose: '10 mg', time: TimeOfDay(hour: 8, minute: 30), given: true),
          Medication(name: 'Baclofen', dose: '10 mg', time: TimeOfDay(hour: 20, minute: 30)),
        ],
        goals: const [
          CareGoal(title: 'Physiotherapy 3× weekly', progress: 0.65),
          CareGoal(title: 'Computer skills course', progress: 0.5),
        ],
      ),
      Resident(
        id: 'GB-S-0755',
        fullName: 'Devika Sasi',
        age: 13,
        gender: 'Female',
        careType: CareType.specialNeeds,
        homeId: 'special-school',
        room: 'Hostel 1 · Room 2',
        admittedOn: ago(700),
        status: ResidentStatus.leave,
        mobility: Mobility.independent,
        bloodGroup: 'B−',
        diet: 'Regular',
        caseWorker: 'Divya Nair',
        conditions: const ['Hearing impairment'],
      ),
      Resident(
        id: 'GB-R-0088',
        fullName: 'Suresh Babu',
        age: 42,
        gender: 'Male',
        careType: CareType.recovery,
        homeId: 'irca',
        room: 'Unit 1 · Bed 6',
        admittedOn: ago(24),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'O+',
        diet: 'Regular',
        caseWorker: 'Dr. Meera (Psychologist)',
        goals: const [
          CareGoal(title: 'Detox phase', progress: 1.0),
          CareGoal(title: 'Group therapy (12 sessions)', progress: 0.42),
          CareGoal(title: 'Vocational training', progress: 0.1),
        ],
      ),
      Resident(
        id: 'GB-W-0412',
        fullName: 'Lakshmi Vasudevan',
        age: 54,
        gender: 'Female',
        careType: CareType.women,
        homeId: 'women',
        room: 'Wing A · Room 14',
        admittedOn: ago(510),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'A+',
        diet: 'Vegetarian',
        caseWorker: 'Asha Mathew',
        goals: const [
          CareGoal(title: 'Tailoring certification', progress: 0.8),
        ],
      ),
      Resident(
        id: 'GB-M-0907',
        fullName: 'Varghese Kurian',
        age: 71,
        gender: 'Male',
        careType: CareType.elders,
        homeId: 'men',
        room: 'Block D · Room 2',
        admittedOn: ago(150),
        status: ResidentStatus.present,
        mobility: Mobility.assisted,
        bloodGroup: 'B+',
        diet: 'Diabetic',
        caseWorker: 'Rajesh Pillai',
        conditions: const ['Type 2 diabetes'],
        medications: const [
          Medication(name: 'Glimepiride', dose: '1 mg', time: TimeOfDay(hour: 7, minute: 30), given: true),
          Medication(name: 'Metformin', dose: '500 mg', time: TimeOfDay(hour: 20, minute: 0)),
        ],
      ),
    ];
  }

  Resident residentById(String id) =>
      residents().firstWhere((r) => r.id == id);

  // ---------------------------------------------------------------- Today

  List<AttentionItem> attention() => const [
        AttentionItem(
          title: 'Doctor review overdue',
          detail: 'Thankamma P. · Vayosanthwanam',
          urgency: Urgency.overdue,
          icon: Icons.medical_services_outlined,
          when: '2 days',
          homeId: 'vayosanthwanam',
          residentId: 'GB-P-0318',
        ),
        AttentionItem(
          title: 'Evening medication round',
          detail: '143 residents · Vayosanthwanam',
          urgency: Urgency.today,
          icon: Icons.medication_outlined,
          when: '8:00 PM',
          homeId: 'vayosanthwanam',
          action: AttentionAction.medicationRound,
        ),
        AttentionItem(
          title: 'Sugar check before dinner',
          detail: '38 diabetic residents · Gurukarunya',
          urgency: Urgency.today,
          icon: Icons.bloodtype_outlined,
          when: '6:30 PM',
          homeId: 'gurukarunya',
        ),
        AttentionItem(
          title: 'CWC review hearing',
          detail: 'Ananya R. · Children’s Home',
          urgency: Urgency.upcoming,
          icon: Icons.gavel_rounded,
          when: 'In 3 days',
          homeId: 'children',
          residentId: 'GB-C-0142',
        ),
        AttentionItem(
          title: 'Low stock: adult diapers',
          detail: 'Central stores · ~4 days left',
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
        detail: 'Dr. Anil Kumar · Vayosanthwanam',
        kind: EventKind.medical,
        homeId: 'vayosanthwanam',
      ),
      ScheduleEvent(
        start: t(10, 30),
        minutes: 60,
        title: 'Physiotherapy group',
        detail: 'Special School · 18 students',
        kind: EventKind.therapy,
        homeId: 'special-school',
      ),
      ScheduleEvent(
        start: t(11, 0),
        minutes: 60,
        title: 'Family visit',
        detail: 'Mariamma J. · Gurukarunya',
        kind: EventKind.visit,
        homeId: 'gurukarunya',
      ),
      ScheduleEvent(
        start: t(16, 0),
        minutes: 45,
        title: 'Evening prayer & bhajan',
        detail: 'Snehamandir Auditorium · All homes',
        kind: EventKind.community,
      ),
      ScheduleEvent(
        start: t(18, 0),
        minutes: 60,
        title: 'Group counselling',
        detail: 'IRCA Centre · Dr. Meera',
        kind: EventKind.counselling,
        homeId: 'irca',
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
        homeId: 'men',
      ),
      ActivityItem(
        kind: ActivityKind.medication,
        title: 'Morning medication round done',
        detail: 'Vayosanthwanam · 143 of 143 given',
        at: t(0, 9, 5),
        homeId: 'vayosanthwanam',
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
        homeId: 'gurukarunya',
      ),
    ];
  }
}
