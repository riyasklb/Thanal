/// The signed-in person's own details (`public.profiles`). Everything is
/// optional; the app nudges people to fill in what matters at work —
/// a photo colleagues recognise and someone to call in an emergency.
class MyProfile {
  const MyProfile({
    this.preferredName = '',
    this.photoPath,
    this.photoUrl,
    this.email = '',
    this.whatsapp = '',
    this.dateOfBirth,
    this.shareBirthday = true,
    this.bloodGroup = '',
    this.address = '',
    this.languages = const [],
    this.qualification = '',
    this.registrationNo = '',
    this.emergencyName = '',
    this.emergencyRelation = '',
    this.emergencyPhone = '',
    this.updatedAt,
  });

  static const empty = MyProfile();

  /// "What should we call you?" — used in greetings (Sr. Grace, Mini).
  final String preferredName;

  /// Path in the staff-photos bucket (`self/<user id>/…`).
  final String? photoPath;

  /// Signed link to show [photoPath] (not saved).
  final String? photoUrl;

  final String email;

  /// Only when it differs from the login number.
  final String whatsapp;
  final DateTime? dateOfBirth;

  /// Colleagues see the day and month (never the year) and get a reminder.
  final bool shareBirthday;
  final String bloodGroup;
  final String address;
  final List<String> languages;
  final String qualification;

  /// Nursing / medical council or other licence number.
  final String registrationNo;
  final String emergencyName;
  final String emergencyRelation;
  final String emergencyPhone;
  final DateTime? updatedAt;

  static const bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  static const commonLanguages = [
    'Malayalam',
    'English',
    'Hindi',
    'Tamil',
    'Kannada',
    'Telugu',
    'Arabic',
    'Bengali',
  ];

  static const relations = [
    'Spouse',
    'Mother',
    'Father',
    'Son',
    'Daughter',
    'Brother',
    'Sister',
    'Friend',
  ];

  bool get hasPhoto => photoPath != null;
  bool get hasEmergency =>
      emergencyName.trim().isNotEmpty && emergencyPhone.length == 10;

  /// The checklist shown on Profile, in the order worth doing.
  List<ProfileStep> get steps => [
        ProfileStep('photo', 'Your photo', 'So colleagues and families know you',
            hasPhoto),
        ProfileStep('emergency', 'Emergency contact',
            'Who we call if something happens at work', hasEmergency),
        ProfileStep('blood', 'Blood group', 'Useful in an emergency',
            bloodGroup.isNotEmpty),
        ProfileStep('languages', 'Languages you speak',
            'Helps match you with residents and visitors', languages.isNotEmpty),
        ProfileStep('birthday', 'Date of birth', 'For your records',
            dateOfBirth != null),
        ProfileStep('address', 'Home address', 'Kept with your records',
            address.isNotEmpty),
      ];

  int get doneCount => steps.where((s) => s.done).length;
  double get completeness => doneCount / steps.length;
  bool get complete => doneCount == steps.length;

  /// The essentials for working in the house.
  bool get essentialsDone => hasPhoto && hasEmergency;

  ProfileStep? get nextStep => steps.where((s) => !s.done).firstOrNull;

  int? ageOn(DateTime now) {
    final d = dateOfBirth;
    if (d == null) return null;
    var age = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) {
      age--;
    }
    return age;
  }

  // ------------------------------------------------------------ Mapping

  factory MyProfile.fromRow(Map<String, dynamic> r, {String? photoUrl}) =>
      MyProfile(
        preferredName: r['preferred_name'] as String? ?? '',
        photoPath: r['photo_path'] as String?,
        photoUrl: photoUrl,
        email: r['email'] as String? ?? '',
        whatsapp: r['whatsapp'] as String? ?? '',
        dateOfBirth: r['date_of_birth'] == null
            ? null
            : DateTime.parse(r['date_of_birth'] as String),
        shareBirthday: r['share_birthday'] as bool? ?? true,
        bloodGroup: r['blood_group'] as String? ?? '',
        address: r['address'] as String? ?? '',
        languages: [
          for (final l in (r['languages'] as List? ?? const [])) '$l'
        ],
        qualification: r['qualification'] as String? ?? '',
        registrationNo: r['registration_no'] as String? ?? '',
        emergencyName: r['emergency_name'] as String? ?? '',
        emergencyRelation: r['emergency_relation'] as String? ?? '',
        emergencyPhone: r['emergency_phone'] as String? ?? '',
        updatedAt: r['updated_at'] == null
            ? null
            : DateTime.parse(r['updated_at'] as String).toLocal(),
      );

  Map<String, dynamic> toRow() => {
        'preferred_name': preferredName.trim(),
        'photo_path': photoPath,
        'email': email.trim(),
        'whatsapp': whatsapp,
        'date_of_birth': dateOfBirth == null
            ? null
            : '${dateOfBirth!.year.toString().padLeft(4, '0')}-'
                '${dateOfBirth!.month.toString().padLeft(2, '0')}-'
                '${dateOfBirth!.day.toString().padLeft(2, '0')}',
        'share_birthday': shareBirthday,
        'blood_group': bloodGroup,
        'address': address.trim(),
        'languages': languages,
        'qualification': qualification.trim(),
        'registration_no': registrationNo.trim(),
        'emergency_name': emergencyName.trim(),
        'emergency_relation': emergencyRelation.trim(),
        'emergency_phone': emergencyPhone,
      };

  MyProfile copyWith({
    String? preferredName,
    String? Function()? photoPath,
    String? Function()? photoUrl,
    String? email,
    String? whatsapp,
    DateTime? Function()? dateOfBirth,
    bool? shareBirthday,
    String? bloodGroup,
    String? address,
    List<String>? languages,
    String? qualification,
    String? registrationNo,
    String? emergencyName,
    String? emergencyRelation,
    String? emergencyPhone,
  }) =>
      MyProfile(
        preferredName: preferredName ?? this.preferredName,
        photoPath: photoPath != null ? photoPath() : this.photoPath,
        photoUrl: photoUrl != null ? photoUrl() : this.photoUrl,
        email: email ?? this.email,
        whatsapp: whatsapp ?? this.whatsapp,
        dateOfBirth: dateOfBirth != null ? dateOfBirth() : this.dateOfBirth,
        shareBirthday: shareBirthday ?? this.shareBirthday,
        bloodGroup: bloodGroup ?? this.bloodGroup,
        address: address ?? this.address,
        languages: languages ?? this.languages,
        qualification: qualification ?? this.qualification,
        registrationNo: registrationNo ?? this.registrationNo,
        emergencyName: emergencyName ?? this.emergencyName,
        emergencyRelation: emergencyRelation ?? this.emergencyRelation,
        emergencyPhone: emergencyPhone ?? this.emergencyPhone,
        updatedAt: updatedAt,
      );
}

/// One line of the "finish your profile" checklist.
class ProfileStep {
  const ProfileStep(this.key, this.title, this.why, this.done);

  final String key;
  final String title;
  final String why;
  final bool done;
}
