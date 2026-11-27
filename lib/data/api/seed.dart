import 'package:flutter/material.dart';

import '../models.dart';

/// Dummy resident records for the prototype backend.
///
/// Every name, date, reading and visit here is fictional. Portraits are
/// illustrated avatars (DiceBear "notionists"), never photos of real
/// residents.
abstract final class Seed {
  static String avatar(String seed, CareType type) {
    final bg = switch (type) {
      CareType.children || CareType.women => 'f1e8d6',
      CareType.elders || CareType.recovery => 'dde7df',
      CareType.palliative => 'f2e3dc',
      CareType.specialNeeds => 'e1e8ea',
    };
    return 'https://api.dicebear.com/9.x/notionists/png'
        '?seed=${Uri.encodeComponent(seed)}&size=256&backgroundColor=$bg';
  }

  /// Daily morning readings, oldest first. Deterministic "noise" keeps the
  /// charts natural without randomness between runs.
  static List<Vitals> vitals(
    DateTime now, {
    required int seed,
    int days = 14,
    int lastDaysAgo = 0,
    int sys = 128,
    int sysRise = 0,
    int dia = 82,
    int? sugar,
    int sugarSpike = 0,
    int pulse = 76,
    int spo2 = 97,
    int? lastSpo2,
    double? weight,
    double weightDrop = 0,
  }) {
    final out = <Vitals>[];
    for (var i = 0; i < days; i++) {
      final daysAgo = days - 1 - i + lastDaysAgo;
      final n = ((i * 37 + seed * 11) % 7) - 3; // -3..3
      final recent = i - (days - 5); // 1..4 for the last four days
      final last = i == days - 1;
      out.add(Vitals(
        takenAt: DateTime(now.year, now.month, now.day - daysAgo, 7, 30),
        systolic: sys + n * 2 + (recent > 0 ? sysRise * recent : 0),
        diastolic: dia + n + (recent > 0 ? (sysRise * recent) ~/ 3 : 0),
        sugar: sugar == null
            ? null
            : sugar + n * 5 + (i >= days - 3 ? sugarSpike : 0),
        pulse: pulse + n,
        spo2: last && lastSpo2 != null ? lastSpo2 : spo2 + (n > 1 ? 1 : 0),
        weight: weight == null
            ? null
            : double.parse(
                (weight - weightDrop * i / (days - 1) + n * 0.05)
                    .toStringAsFixed(1)),
        takenBy: i.isEven ? 'Sr. Grace' : 'Nurse Anitha',
      ));
    }
    return out;
  }

  static List<Visit> visits(
    DateTime now,
    String residentId, {
    required String name,
    required String relation,
    required int everyDays,
    required int count,
    int firstDaysAgo = 3,
    int minutes = 60,
    VisitPurpose purpose = VisitPurpose.family,
  }) =>
      [
        for (var i = 0; i < count; i++)
          Visit(
            id: 'V-$residentId-$name-$i'.replaceAll(' ', ''),
            residentId: residentId,
            visitorName: name,
            relation: relation,
            purpose: purpose,
            // Deterministic spread across visiting hours (10 AM – 5 PM).
            checkIn: DateTime(now.year, now.month,
                now.day - firstDaysAgo - i * everyDays,
                10 + (name.length + i * 3) % 7, ((name.length * 7 + i * 13) % 4) * 15),
            checkOut: DateTime(now.year, now.month,
                    now.day - firstDaysAgo - i * everyDays,
                    10 + (name.length + i * 3) % 7,
                    ((name.length * 7 + i * 13) % 4) * 15)
                .add(Duration(minutes: minutes)),
            notes: i == 0 ? 'Brought fruits and spent time in the garden.' : '',
          ),
      ];

  static ApprovedVisitor visitor(DateTime now, String id, String name,
          String relation, String phone, IdProof proof,
          {String id4 = '', bool guardian = false, int approvedDaysAgo = 200}) =>
      ApprovedVisitor(
        id: id,
        name: name,
        relation: relation,
        phoneLast4: phone,
        idProof: proof,
        idLast4: id4,
        approvedOn: now.subtract(Duration(days: approvedDaysAgo)),
        isGuardian: guardian,
      );

  static MedicalCondition cond(DateTime now, String id, String name,
          ConditionSeverity sev, int sinceDaysAgo, [String notes = '']) =>
      MedicalCondition(
          id: id,
          name: name,
          severity: sev,
          since: now.subtract(Duration(days: sinceDaysAgo)),
          notes: notes);

  static List<Resident> residents(DateTime now) => [
        ..._children(now),
        ..._elders(now),
        ..._others(now),
      ];

  static List<Resident> _children(DateTime now) {
    DateTime ago(int d) => now.subtract(Duration(days: d));
    const t8 = TimeOfDay(hour: 8, minute: 0);
    return [
      Resident(
        id: 'GB-C-0151',
        fullName: 'Fathima Nazar',
        dateOfBirth: DateTime(now.year - 7, now.month, now.day),
        gender: 'Female',
        careType: CareType.children,
        room: 'Lotus dorm · Bed 2',
        admittedOn: ago(64),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'B+',
        diet: 'Regular',
        caseWorker: 'Bindu Thomas',
        photoUrl: avatar('Fathima Nazar', CareType.children),
        nativePlace: 'Punalur',
        goals: const [
          CareGoal(title: 'Settle into school (Class 2)', progress: 0.55),
          CareGoal(title: 'Weekly counselling', progress: 0.7),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0151-1', 'Ayisha Beevi', 'Grandmother', '2290',
              IdProof.aadhaar, id4: '6612', guardian: true, approvedDaysAgo: 60),
        ],
        visits: visits(now, 'GB-C-0151',
            name: 'Ayisha Beevi', relation: 'Grandmother', everyDays: 14,
            count: 4, firstDaysAgo: 6),
        legal: LegalInfo(
          authority: 'Child Welfare Committee, Kollam',
          caseNumber: 'CWC/KLM/2026/0811',
          status: 'Interim care order',
          nextHearing: DateTime(now.year, now.month, now.day + 18, 11),
          guardian: 'Ayisha Beevi (Grandmother)',
        ),
      ),
      Resident(
        id: 'GB-C-0142',
        fullName: 'Ananya Ramesh',
        dateOfBirth: DateTime(2017, 11, 29),
        gender: 'Female',
        careType: CareType.children,
        room: 'Lotus dorm · Bed 4',
        admittedOn: ago(390),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'O+',
        diet: 'Regular',
        caseWorker: 'Bindu Thomas',
        photoUrl: avatar('Ananya Ramesh', CareType.children),
        nativePlace: 'Adoor',
        allergies: const ['Peanuts'],
        goals: const [
          CareGoal(title: 'Reading at class level', progress: 0.7),
          CareGoal(title: 'Weekly counselling', progress: 0.85),
          CareGoal(title: 'Family restoration assessment', progress: 0.4),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0142-1', 'Sathi R.', 'Aunt', '4521', IdProof.aadhaar,
              id4: '1234', guardian: true),
        ],
        visits: visits(now, 'GB-C-0142',
            name: 'Sathi R.', relation: 'Aunt', everyDays: 14, count: 6,
            firstDaysAgo: 5),
        legal: LegalInfo(
          authority: 'Child Welfare Committee, Kollam',
          caseNumber: 'CWC/KLM/2025/0456',
          status: 'Under review',
          nextHearing: DateTime(now.year, now.month, now.day + 3, 11),
          guardian: 'Sathi R. (Aunt)',
        ),
      ),
      Resident(
        id: 'GB-C-0129',
        fullName: 'Arjun Suresh',
        dateOfBirth: DateTime(2014, 12, 8),
        gender: 'Male',
        careType: CareType.children,
        room: 'Banyan dorm · Bed 11',
        admittedOn: ago(820),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'B+',
        diet: 'Regular',
        caseWorker: 'Bindu Thomas',
        photoUrl: avatar('Arjun Suresh', CareType.children),
        conditions: [
          cond(now, 'MC-0129-1', 'Mild asthma', ConditionSeverity.mild, 700,
              'Inhaler before football practice.'),
        ],
        medications: const [
          Medication(
              name: 'Salbutamol inhaler',
              dose: '2 puffs as needed',
              time: t8,
              given: true,
              purpose: 'Asthma'),
        ],
        goals: const [
          CareGoal(title: 'Class 7 exams', progress: 0.55),
          CareGoal(title: 'Football coaching', progress: 0.9),
        ],
        legal: LegalInfo(
          authority: 'Child Welfare Committee, Kollam',
          caseNumber: 'CWC/KLM/2024/0213',
          status: 'Adoption eligibility assessment',
          nextHearing: DateTime(now.year, now.month, now.day + 12, 14),
        ),
      ),
    ];
  }

  static List<Resident> _elders(DateTime now) {
    DateTime ago(int d) => now.subtract(Duration(days: d));
    TimeOfDay t(int h, [int m = 0]) => TimeOfDay(hour: h, minute: m);
    return [
      Resident(
        id: 'GB-E-1104',
        fullName: 'Kamalakshi Amma',
        dateOfBirth: DateTime(1944, 12, 2),
        gender: 'Female',
        careType: CareType.elders,
        room: 'Block B · Room 12',
        admittedOn: ago(1460),
        status: ResidentStatus.present,
        mobility: Mobility.assisted,
        bloodGroup: 'A+',
        diet: 'Diabetic, soft',
        caseWorker: 'Rajesh Pillai',
        photoUrl: avatar('Kamalakshi Amma', CareType.elders),
        nativePlace: 'Kottarakkara',
        conditions: [
          cond(now, 'MC-1104-1', 'Type 2 diabetes', ConditionSeverity.moderate, 3200),
          cond(now, 'MC-1104-2', 'Hypertension', ConditionSeverity.moderate, 2900),
          cond(now, 'MC-1104-3', 'Osteoarthritis (knees)', ConditionSeverity.mild,
              1800, 'Warm compress in the evening helps.'),
        ],
        medications: [
          Medication(name: 'Metformin', dose: '500 mg', time: t(8), given: true, purpose: 'Diabetes'),
          Medication(name: 'Amlodipine', dose: '5 mg', time: t(9), given: true, purpose: 'Blood pressure'),
          Medication(name: 'Metformin', dose: '500 mg', time: t(20), purpose: 'Diabetes'),
        ],
        goals: const [
          CareGoal(title: 'Walk 15 minutes daily with support', progress: 0.6),
          CareGoal(title: 'Sugar within range', progress: 0.75),
        ],
        approvedVisitors: [
          visitor(now, 'AV-1104-1', 'Prakash K.', 'Nephew', '7710', IdProof.voterId, id4: '4410'),
        ],
        visits: visits(now, 'GB-E-1104',
            name: 'Prakash K.', relation: 'Nephew', everyDays: 30, count: 5, firstDaysAgo: 12),
        vitalsHistory: vitals(now, seed: 4, sys: 134, sysRise: 6, dia: 84, sugar: 138, pulse: 78, spo2: 97, weight: 58.4),
      ),
      Resident(
        id: 'GB-E-1211',
        fullName: 'Mariamma Joseph',
        dateOfBirth: DateTime(1947, 1, 5),
        gender: 'Female',
        careType: CareType.elders,
        room: 'Block C · Room 7',
        admittedOn: ago(300),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'B+',
        diet: 'Vegetarian',
        caseWorker: 'Asha Mathew',
        photoUrl: avatar('Mariamma Joseph', CareType.elders),
        nativePlace: 'Thiruvalla',
        conditions: [
          cond(now, 'MC-1211-1', 'Hypothyroidism', ConditionSeverity.mild, 2400),
        ],
        medications: [
          Medication(name: 'Levothyroxine', dose: '50 mcg', time: t(6, 30), given: true, purpose: 'Thyroid'),
        ],
        approvedVisitors: [
          visitor(now, 'AV-1211-1', 'Liji J.', 'Daughter', '3398', IdProof.aadhaar, id4: '9087'),
          visitor(now, 'AV-1211-2', 'Fr. Thomas', 'Parish priest', '1150', IdProof.none),
        ],
        visits: [
          Visit(
            id: 'V-1211-live',
            residentId: 'GB-E-1211',
            visitorName: 'Liji J.',
            relation: 'Daughter',
            purpose: VisitPurpose.family,
            checkIn: now.subtract(const Duration(minutes: 40)),
          ),
          ...visits(now, 'GB-E-1211',
              name: 'Liji J.', relation: 'Daughter', everyDays: 7, count: 6, firstDaysAgo: 7, minutes: 90),
        ],
        vitalsHistory: vitals(now, seed: 6, days: 30, sys: 124, dia: 78, pulse: 72, spo2: 98, weight: 52.0, weightDrop: 2.8),
      ),
      Resident(
        id: 'GB-E-1187',
        fullName: 'Gopinathan Nair',
        dateOfBirth: DateTime(1950, 3, 14),
        gender: 'Male',
        careType: CareType.elders,
        room: 'Block A · Room 3',
        admittedOn: ago(610),
        status: ResidentStatus.hospital,
        mobility: Mobility.wheelchair,
        bloodGroup: 'O−',
        diet: 'Low salt',
        caseWorker: 'Rajesh Pillai',
        photoUrl: avatar('Gopinathan Nair', CareType.elders),
        nativePlace: 'Pathanapuram',
        conditions: [
          cond(now, 'MC-1187-1', 'Post-stroke recovery', ConditionSeverity.severe, 610,
              'Admitted to Taluk Hospital for review on Monday.'),
          cond(now, 'MC-1187-2', 'Hypertension', ConditionSeverity.moderate, 2000),
        ],
        medications: [
          Medication(name: 'Aspirin', dose: '75 mg', time: t(9), purpose: 'Stroke prevention'),
          Medication(name: 'Atorvastatin', dose: '20 mg', time: t(21), purpose: 'Cholesterol'),
        ],
        approvedVisitors: [
          visitor(now, 'AV-1187-1', 'Sreeja G.', 'Daughter', '8814', IdProof.aadhaar, id4: '3321'),
        ],
        visits: visits(now, 'GB-E-1187',
            name: 'Sreeja G.', relation: 'Daughter', everyDays: 10, count: 5, firstDaysAgo: 4),
        vitalsHistory: vitals(now, seed: 3, lastDaysAgo: 4, sys: 148, dia: 92, pulse: 84, spo2: 95, weight: 66.0),
      ),
      Resident(
        id: 'GB-M-0907',
        fullName: 'Varghese Kurian',
        dateOfBirth: DateTime(1955, 6, 21),
        gender: 'Male',
        careType: CareType.elders,
        room: 'Block D · Room 2',
        admittedOn: ago(150),
        status: ResidentStatus.present,
        mobility: Mobility.assisted,
        bloodGroup: 'B+',
        diet: 'Diabetic',
        caseWorker: 'Rajesh Pillai',
        photoUrl: avatar('Varghese Kurian', CareType.elders),
        nativePlace: 'Ranni',
        conditions: [
          cond(now, 'MC-0907-1', 'Type 2 diabetes', ConditionSeverity.moderate, 4000),
          cond(now, 'MC-0907-2', 'Diabetic foot care', ConditionSeverity.mild, 200,
              'Daily foot check; soft footwear only.'),
        ],
        medications: [
          Medication(name: 'Glimepiride', dose: '1 mg', time: t(7, 30), given: true, purpose: 'Diabetes'),
          Medication(name: 'Metformin', dose: '500 mg', time: t(20), purpose: 'Diabetes'),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0907-1', 'Biju Varghese', 'Son (abroad)', '5521', IdProof.drivingLicence),
          visitor(now, 'AV-0907-2', 'Annie Biju', 'Daughter-in-law', '0098', IdProof.aadhaar, id4: '7781'),
        ],
        visits: visits(now, 'GB-M-0907',
            name: 'Annie Biju', relation: 'Daughter-in-law', everyDays: 30, count: 3, firstDaysAgo: 74),
        vitalsHistory: vitals(now, seed: 7, sys: 130, dia: 82, sugar: 150, sugarSpike: 62, pulse: 80, spo2: 97, weight: 71.2),
      ),
      Resident(
        id: 'GB-E-1230',
        fullName: 'Bhaskaran Pillai',
        dateOfBirth: DateTime(1942, 8, 9),
        dobApproximate: true,
        gender: 'Male',
        careType: CareType.elders,
        room: 'Block A · Room 8',
        admittedOn: ago(900),
        status: ResidentStatus.present,
        mobility: Mobility.assisted,
        bloodGroup: 'A−',
        diet: 'Soft',
        caseWorker: 'Asha Mathew',
        photoUrl: avatar('Bhaskaran Pillai', CareType.elders),
        nativePlace: 'Not known — found at Kollam station',
        conditions: [
          cond(now, 'MC-1230-1', 'Dementia (early)', ConditionSeverity.moderate, 900),
          cond(now, 'MC-1230-2', 'Hearing loss', ConditionSeverity.mild, 900,
              'Speak on his left side, slowly.'),
        ],
        medications: [
          Medication(name: 'Donepezil', dose: '5 mg', time: t(21), purpose: 'Dementia'),
        ],
        vitalsHistory: vitals(now, seed: 2, lastDaysAgo: 5, sys: 126, dia: 80, pulse: 74, spo2: 96, weight: 55.0),
      ),
    ];
  }

  static List<Resident> _others(DateTime now) {
    DateTime ago(int d) => now.subtract(Duration(days: d));
    TimeOfDay t(int h, [int m = 0]) => TimeOfDay(hour: h, minute: m);
    return [
      Resident(
        id: 'GB-P-0318',
        fullName: 'Thankamma Pillai',
        dateOfBirth: DateTime(1935, 4, 2),
        gender: 'Female',
        careType: CareType.palliative,
        room: 'Ward 2 · Bed 9',
        admittedOn: ago(220),
        status: ResidentStatus.present,
        mobility: Mobility.bedridden,
        bloodGroup: 'A−',
        diet: 'Liquid, 2-hourly',
        caseWorker: 'Sr. Grace',
        photoUrl: avatar('Thankamma Pillai', CareType.palliative),
        nativePlace: 'Punalur',
        allergies: const ['Sulfa drugs'],
        conditions: [
          cond(now, 'MC-0318-1', 'Advanced dementia', ConditionSeverity.severe, 1500),
          cond(now, 'MC-0318-2', 'Pressure-sore risk', ConditionSeverity.moderate, 220,
              'Turn every 2 hours; air mattress in use.'),
        ],
        medications: [
          Medication(name: 'Paracetamol', dose: '500 mg', time: t(8), given: true, purpose: 'Pain'),
          Medication(name: 'Lactulose', dose: '10 ml', time: t(14), purpose: 'Constipation'),
          Medication(name: 'Paracetamol', dose: '500 mg', time: t(20), purpose: 'Pain'),
        ],
        goals: const [
          CareGoal(title: 'Turn every 2 hours', progress: 0.9),
          CareGoal(title: 'Comfort & pain score ≤ 2', progress: 0.8),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0318-1', 'Radha Mohan', 'Niece', '6620', IdProof.aadhaar, id4: '1002'),
        ],
        visits: visits(now, 'GB-P-0318',
            name: 'Radha Mohan', relation: 'Niece', everyDays: 12, count: 4, firstDaysAgo: 9, minutes: 30),
        vitalsHistory: vitals(now, seed: 9, sys: 112, dia: 70, sugar: 104, pulse: 74, spo2: 95, lastSpo2: 91, weight: 41.5),
      ),
      Resident(
        id: 'GB-P-0342',
        fullName: 'Sarojini Kumari',
        dateOfBirth: DateTime(1938, 9, 19),
        gender: 'Female',
        careType: CareType.palliative,
        room: 'Ward 1 · Bed 3',
        admittedOn: ago(95),
        status: ResidentStatus.present,
        mobility: Mobility.bedridden,
        bloodGroup: 'O+',
        diet: 'Soft',
        caseWorker: 'Sr. Grace',
        photoUrl: avatar('Sarojini Kumari', CareType.palliative),
        nativePlace: 'Anchal',
        allergies: const ['Penicillin'],
        conditions: [
          cond(now, 'MC-0342-1', 'Parkinson’s disease', ConditionSeverity.severe, 2200),
          cond(now, 'MC-0342-2', 'Chest infection', ConditionSeverity.moderate, 3,
              'Started on antibiotic by visiting doctor.'),
        ],
        medications: [
          Medication(name: 'Levodopa/Carbidopa', dose: '110 mg', time: t(8), given: true, purpose: 'Parkinson’s'),
          Medication(name: 'Amoxicillin', dose: '500 mg', time: t(14), purpose: 'Chest infection'),
          Medication(name: 'Levodopa/Carbidopa', dose: '110 mg', time: t(20), purpose: 'Parkinson’s'),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0342-1', 'Mohanan K.', 'Son', '4040', IdProof.aadhaar, id4: '5512'),
        ],
        visits: visits(now, 'GB-P-0342',
            name: 'Mohanan K.', relation: 'Son', everyDays: 7, count: 8, firstDaysAgo: 2, minutes: 45),
        vitalsHistory: vitals(now, seed: 1, sys: 118, dia: 74, pulse: 82, spo2: 96, weight: 44.0),
      ),
      Resident(
        id: 'GB-S-0731',
        fullName: 'Rahul Mohan',
        dateOfBirth: DateTime(2011, 5, 30),
        gender: 'Male',
        careType: CareType.specialNeeds,
        room: 'Hostel 2 · Room 5',
        admittedOn: ago(1300),
        status: ResidentStatus.present,
        mobility: Mobility.wheelchair,
        bloodGroup: 'AB+',
        diet: 'Regular',
        caseWorker: 'Divya Nair',
        photoUrl: avatar('Rahul Mohan', CareType.specialNeeds),
        conditions: [
          cond(now, 'MC-0731-1', 'Cerebral palsy', ConditionSeverity.moderate, 5000),
        ],
        medications: [
          Medication(name: 'Baclofen', dose: '10 mg', time: t(8, 30), given: true, purpose: 'Muscle stiffness'),
          Medication(name: 'Baclofen', dose: '10 mg', time: t(20, 30), purpose: 'Muscle stiffness'),
        ],
        goals: const [
          CareGoal(title: 'Physiotherapy 3× weekly', progress: 0.65),
          CareGoal(title: 'Computer skills course', progress: 0.5),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0731-1', 'Mohan R.', 'Father', '7788', IdProof.aadhaar, id4: '2210', guardian: true),
        ],
        visits: visits(now, 'GB-S-0731',
            name: 'Mohan R.', relation: 'Father', everyDays: 14, count: 5, firstDaysAgo: 10),
        vitalsHistory: vitals(now, seed: 5, sys: 112, dia: 72, pulse: 82, spo2: 98, weight: 38.5),
      ),
      Resident(
        id: 'GB-S-0755',
        fullName: 'Devika Sasi',
        dateOfBirth: DateTime(2013, 2, 11),
        gender: 'Female',
        careType: CareType.specialNeeds,
        room: 'Hostel 1 · Room 2',
        admittedOn: ago(700),
        status: ResidentStatus.leave,
        mobility: Mobility.independent,
        bloodGroup: 'B−',
        diet: 'Regular',
        caseWorker: 'Divya Nair',
        photoUrl: avatar('Devika Sasi', CareType.specialNeeds),
        conditions: [
          cond(now, 'MC-0755-1', 'Hearing impairment', ConditionSeverity.moderate, 4000,
              'Uses hearing aids; prefers sign language.'),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0755-1', 'Sasi K.', 'Father', '1199', IdProof.voterId, guardian: true),
        ],
        visits: visits(now, 'GB-S-0755',
            name: 'Sasi K.', relation: 'Father', everyDays: 21, count: 3, firstDaysAgo: 2),
      ),
      Resident(
        id: 'GB-R-0088',
        fullName: 'Suresh Babu',
        dateOfBirth: DateTime(1984, 12, 20),
        gender: 'Male',
        careType: CareType.recovery,
        room: 'Unit 1 · Bed 6',
        admittedOn: ago(24),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'O+',
        diet: 'Regular',
        caseWorker: 'Dr. Meera (Psychologist)',
        photoUrl: avatar('Suresh Babu', CareType.recovery),
        nativePlace: 'Kundara',
        conditions: [
          cond(now, 'MC-0088-1', 'Alcohol use disorder', ConditionSeverity.moderate, 24,
              'Day 24 of programme.'),
        ],
        medications: [
          Medication(name: 'Thiamine', dose: '100 mg', time: t(9), given: true, purpose: 'Vitamin support'),
        ],
        goals: const [
          CareGoal(title: 'Detox phase', progress: 1.0),
          CareGoal(title: 'Group therapy (12 sessions)', progress: 0.42),
          CareGoal(title: 'Vocational training', progress: 0.1),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0088-1', 'Jaya Suresh', 'Wife', '3001', IdProof.aadhaar, id4: '7700', approvedDaysAgo: 24),
        ],
        visits: visits(now, 'GB-R-0088',
            name: 'Jaya Suresh', relation: 'Wife', everyDays: 7, count: 3, firstDaysAgo: 4, minutes: 45),
        vitalsHistory: vitals(now, seed: 8, sys: 136, dia: 88, pulse: 84, spo2: 98, weight: 64.0),
      ),
      Resident(
        id: 'GB-W-0412',
        fullName: 'Lakshmi Vasudevan',
        dateOfBirth: DateTime(1972, 7, 16),
        gender: 'Female',
        careType: CareType.women,
        room: 'Wing A · Room 14',
        admittedOn: ago(510),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'A+',
        diet: 'Vegetarian',
        caseWorker: 'Asha Mathew',
        photoUrl: avatar('Lakshmi Vasudevan', CareType.women),
        nativePlace: 'Kayamkulam',
        goals: const [
          CareGoal(title: 'Tailoring certification', progress: 0.8),
        ],
        vitalsHistory: vitals(now, seed: 10, sys: 120, dia: 78, pulse: 74, spo2: 98, weight: 60.0),
      ),
      Resident(
        id: 'GB-W-0420',
        fullName: 'Shobha Rani',
        dateOfBirth: DateTime(1965, 12, 1),
        gender: 'Female',
        careType: CareType.women,
        room: 'Wing B · Room 3',
        admittedOn: ago(330),
        status: ResidentStatus.present,
        mobility: Mobility.independent,
        bloodGroup: 'O+',
        diet: 'Low salt',
        caseWorker: 'Asha Mathew',
        photoUrl: avatar('Shobha Rani', CareType.women),
        nativePlace: 'Kollam',
        conditions: [
          cond(now, 'MC-0420-1', 'Hypertension', ConditionSeverity.mild, 1200),
        ],
        medications: [
          Medication(name: 'Telmisartan', dose: '40 mg', time: t(9), given: true, purpose: 'Blood pressure'),
        ],
        approvedVisitors: [
          visitor(now, 'AV-0420-1', 'Remya S.', 'Sister', '2255', IdProof.aadhaar, id4: '3434'),
        ],
        visits: visits(now, 'GB-W-0420',
            name: 'Remya S.', relation: 'Sister', everyDays: 20, count: 3, firstDaysAgo: 15),
        vitalsHistory: vitals(now, seed: 11, sys: 132, dia: 84, pulse: 76, spo2: 98, weight: 63.0),
      ),
    ];
  }
}
