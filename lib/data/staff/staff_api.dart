import 'dart:math';

import '../api/residents_api.dart' show ApiException;
import 'staff.dart';

/// Dummy REST backend for staff (`/staff`): latency, validation and IDs.
/// Swap for real HTTP calls later — the store only uses these methods.
class StaffApi {
  StaffApi() {
    for (final s in _seed()) {
      _db[s.id] = s;
    }
  }

  final _db = <String, Staff>{};
  final _rand = Random(3);
  int _seq = 400;

  Future<void> _latency() =>
      Future.delayed(Duration(milliseconds: 250 + _rand.nextInt(300)));

  static String avatarFor(String name) =>
      'https://api.dicebear.com/9.x/notionists/png'
      '?seed=${Uri.encodeComponent('staff-$name')}&size=256'
      '&backgroundColor=efe9dd';

  /// GET /staff
  Future<List<Staff>> list() async {
    await _latency();
    return _db.values.toList();
  }

  void _validate(Staff s) {
    if (s.name.trim().length < 3) throw ApiException('Enter their full name.');
    if (s.role.trim().isEmpty) throw ApiException('Choose their job.');
    if (s.phone.length != 10) throw ApiException('Phone should be 10 digits.');
    final clash = _db.values
        .where((o) => o.phone == s.phone && o.id != s.id)
        .firstOrNull;
    if (clash != null) {
      throw ApiException('${clash.name} already uses this phone number.');
    }
  }

  Staff _withId(Staff s, String id) => Staff(
        id: id,
        name: s.name.trim(),
        role: s.role.trim(),
        department: s.department,
        phone: s.phone,
        responsibilities: s.responsibilities,
        isHead: s.isHead,
        workPlace: s.workPlace,
        qualification: s.qualification,
        joined: s.joined,
        emergencyName: s.emergencyName,
        emergencyPhone: s.emergencyPhone,
        photoUrl: s.photoUrl ?? avatarFor(s.name),
        notes: s.notes,
      );

  /// POST /staff
  Future<Staff> add(Staff s) async {
    await _latency();
    _validate(s);
    final id = 'ST-${_seq++}';
    return _db[id] = _withId(s, id);
  }

  /// PUT /staff/:id
  Future<Staff> update(Staff s) async {
    await _latency();
    if (!_db.containsKey(s.id)) throw ApiException('Staff member not found.');
    _validate(s);
    return _db[s.id] = _withId(s, s.id);
  }

  /// DELETE /staff/:id (left the house)
  Future<void> remove(String id) async {
    await _latency();
    _db.remove(id);
  }

  // ------------------------------------------------------------------ Seed

  static List<Staff> _seed() {
    final r = Random(42);
    final now = DateTime.now();
    String phone() =>
        '${[9, 9, 8, 7][r.nextInt(4)]}${List.generate(9, (_) => r.nextInt(10)).join()}';
    T pick<T>(List<T> l) => l[r.nextInt(l.length)];

    const women = [
      'Anju', 'Asha', 'Beena', 'Deepa', 'Divya', 'Jincy', 'Jisha', 'Lekha',
      'Manju', 'Neethu', 'Nisha', 'Reshma', 'Remya', 'Saritha', 'Sheeja',
      'Simi', 'Soumya', 'Sreeja', 'Suja', 'Sunitha', 'Swapna', 'Usha',
      'Vidya', 'Ambily', 'Athira', 'Aswathy', 'Shamna', 'Rasheeda', 'Ancy',
      'Merin', 'Tintu', 'Jismy', 'Lincy', 'Shiny', 'Gopika', 'Revathy',
      'Salini', 'Bincy', 'Sajitha', 'Princy', 'Smitha', 'Lathika', 'Omana',
      'Rejani', 'Sobha', 'Mercy', 'Jaya',
    ];
    const men = [
      'Ajith', 'Anil', 'Arjun', 'Biju', 'Binu', 'Dileep', 'Gireesh', 'Hari',
      'Jayan', 'Jijo', 'Jithin', 'Manoj', 'Midhun', 'Nikhil', 'Praveen',
      'Rahul', 'Rajeev', 'Renjith', 'Sabu', 'Saji', 'Santhosh', 'Shaji',
      'Sreejith', 'Sunil', 'Vinod', 'Vishnu', 'Shafeek', 'Anas', 'Nizar',
      'Tony', 'Jobin', 'Lijo', 'Sibin', 'Akhil', 'Bibin', 'Deepu',
    ];
    const surnames = [
      'Nair', 'Pillai', 'Kurup', 'Thomas', 'Varghese', 'Joseph', 'George',
      'Kumar', 'Das', 'Babu', 'Rajan', 'Chacko', 'Yohannan', 'Abraham',
      'Rahim', 'Basheer', 'Salim', 'Sasidharan', 'Raghavan', 'Philip',
    ];
    final used = <String>{};
    String nameFor(String role) {
      final female = switch (role) {
        'House mother' || 'Helper' || 'Laundry staff' => true,
        'Security guard' || 'Driver' || 'Electrician' || 'Plumber' ||
        'Technician' =>
          false,
        'Nurse' || 'Caregiver' => r.nextInt(10) < 8,
        _ => r.nextBool(),
      };
      while (true) {
        final n = '${pick(female ? women : men)} ${pick(surnames)}';
        if (used.add(n)) return n;
      }
    }

    String qualificationFor(String role) => switch (role) {
          'Doctor' => 'MBBS',
          'Nurse' => pick(['GNM', 'B.Sc Nursing']),
          'Pharmacist' => 'D.Pharm',
          'Physiotherapist' => 'BPT',
          'Lab technician' => 'DMLT',
          'Caregiver' => pick(['Geriatric care certificate', 'Trained here']),
          'Social worker' => 'MSW',
          'Counsellor' => pick(['M.Sc Psychology', 'MSW']),
          'Psychologist' => 'M.Phil Clinical Psychology',
          'Special teacher' => 'B.Ed Special Education',
          'Therapist' => pick(['BASLP', 'BOT']),
          'Tutor' => 'B.Ed',
          'Accountant' => 'B.Com',
          'Driver' => 'Heavy licence',
          'Electrician' => 'ITI Electrician',
          'Plumber' => 'ITI Plumber',
          _ => '',
        };

    List<String> placesFor(String role, Department d) => switch (role) {
          'Nurse' || 'Caregiver' => d == Department.medical
              ? ['Clinic', 'Palliative ward']
              : ['Ward A', 'Ward B · Bedridden', 'Ward C', 'Ward D'],
          'Doctor' => ['Clinic'],
          'Pharmacist' => ['Pharmacy'],
          'House mother' || 'Warden' || 'Tutor' =>
            d == Department.deAddiction
                ? ['IRCA ward']
                : ['Snehaveedu · Girls', 'Balabhavan · Boys'],
          'Security guard' => ['Main gate', 'Night watch'],
          'Driver' => ['Ambulance', 'Van'],
          'Cook' || 'Kitchen helper' => ['Main kitchen'],
          'Store keeper' => ['Store'],
          'Laundry staff' => ['Laundry'],
          'Housekeeping staff' => ['Blocks A–C', 'Blocks D–F'],
          'Special teacher' || 'Helper' || 'Therapist' ||
          'Vocational trainer' =>
            ['Special school'],
          _ => [''],
        };

    // How many of each job, department by department — 172 in all.
    const teams = <Department, List<(String, int)>>{
      Department.medical: [
        ('Doctor', 3), ('Nurse', 14), ('Pharmacist', 2),
        ('Physiotherapist', 2), ('Lab technician', 1),
      ],
      Department.elderCare: [('Nurse', 6), ('Caregiver', 32)],
      Department.psychosocial: [('Social worker', 4), ('Counsellor', 4)],
      Department.deAddiction: [
        ('Psychologist', 1), ('Counsellor', 4), ('Warden', 4),
      ],
      Department.childrensHome: [
        ('Warden', 4), ('House mother', 10), ('Tutor', 2),
      ],
      Department.specialSchool: [
        ('Special teacher', 9), ('Therapist', 2), ('Vocational trainer', 3),
        ('Helper', 4),
      ],
      Department.kitchen: [
        ('Cook', 9), ('Kitchen helper', 10), ('Store keeper', 1),
      ],
      Department.housekeeping: [
        ('Housekeeping staff', 12), ('Laundry staff', 6),
      ],
      Department.security: [('Security guard', 7), ('Driver', 3)],
      Department.office: [
        ('Administrator', 1), ('Accountant', 2), ('Office staff', 4),
        ('PR officer', 1),
      ],
      Department.maintenance: [
        ('Electrician', 2), ('Plumber', 1), ('Technician', 2),
      ],
    };

    // People everyone in the house knows: (department, role) → (name,
    // their own responsibilities, head of department?).
    const known = <(Department, String), (String, List<String>, bool)>{
      (Department.medical, 'Doctor'): ('Dr. Anitha Varghese', [
        'Leads the medical team',
        'Morning round at 9',
        'Signs every medicine change',
        'Decides hospital referrals',
      ], true),
      (Department.medical, 'Nurse'): ('Sr. Grace Mathew', [
        'Nursing in-charge for all wards',
        'Nurses’ duty list',
        'Medicine round checks',
      ], false),
      (Department.elderCare, 'Nurse'): ('Mini Joseph', [
        'Leads elder care',
        'Plans bedside care and turning charts',
        'Talks with families about elders',
      ], true),
      (Department.psychosocial, 'Social worker'): ('Arun Prakash', [
        'Leads the social work team',
        'Family tracing',
        'Police, CWC and court follow-ups',
      ], true),
      (Department.deAddiction, 'Psychologist'): ('Rajesh Pillai', [
        'Runs the 30-day IRCA programme',
        'Assessments and therapy',
        'Family meetings',
      ], true),
      (Department.childrensHome, 'Warden'): ('Sheeba Rani', [
        'In charge of the Children’s Home',
        'Child protection officer',
        'CWC reports',
      ], true),
      (Department.specialSchool, 'Special teacher'): ('Jessy Antony', [
        'Principal of the special school',
        'Education plans for each child',
        'Parent meetings',
      ], true),
      (Department.kitchen, 'Cook'): ('Sudhakaran Nair', [
        'Kitchen in-charge',
        'Plans the weekly menu with the doctor',
        'Soft and diabetic diets',
      ], true),
      (Department.kitchen, 'Store keeper'): ('Raju K.', [
        'Receives donated items',
        'Keeps the stock register',
        'Gives out daily kitchen stock',
      ], false),
      (Department.housekeeping, 'Housekeeping staff'): ('Leela Bhaskaran', [
        'Housekeeping in-charge',
        'Linen change every Monday and Thursday',
      ], true),
      (Department.security, 'Security guard'): ('Babu Kuttan', [
        'Security in-charge',
        'Gate register and visitor passes',
        'Guards’ duty list',
      ], true),
      (Department.office, 'Administrator'): ('Anoop Chandran', [
        'Runs the office',
        'Approves purchases',
        'Staff matters',
      ], true),
      (Department.maintenance, 'Electrician'): ('Shibu George', [
        'Maintenance in-charge',
        'Generator, solar and biogas plant',
      ], true),
    };

    final out = <Staff>[];
    var seq = 101;
    var binduDone = false;
    for (final d in Department.values) {
      for (final (role, count) in teams[d]!) {
        for (var k = 0; k < count; k++) {
          final fixed = k == 0 ? known[(d, role)] : null;
          var name = fixed?.$1 ?? nameFor(role);
          if (!binduDone &&
              d == Department.childrensHome &&
              role == 'Warden' &&
              k == 1) {
            name = 'Bindu Ramesh';
            binduDone = true;
          }
          used.add(name);
          out.add(Staff(
            id: 'ST-${seq++}',
            name: name,
            role: role,
            department: d,
            phone: phone(),
            responsibilities:
                fixed?.$2 ?? defaultResponsibilities[role] ?? const [],
            isHead: fixed?.$3 ?? false,
            workPlace: pick(placesFor(role, d)),
            qualification: qualificationFor(role),
            joined: now.subtract(Duration(days: 60 + r.nextInt(5000))),
            emergencyName: '${pick(r.nextBool() ? women : men)} (family)',
            emergencyPhone: phone(),
            photoUrl: avatarFor(name),
          ));
        }
      }
    }
    return out;
  }
}
