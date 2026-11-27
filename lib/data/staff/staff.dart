import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Departments of the house — named the way Gandhibhavan names them.
/// [roles] are the plain job names used in that department (first = usual
/// role of the head).
enum Department {
  medical('Medical & Palliative Care', 'Medical', Icons.local_hospital_outlined,
      AppColors.blush, AppColors.attention,
      roles: ['Doctor', 'Nurse', 'Pharmacist', 'Physiotherapist',
        'Lab technician']),
  elderCare('Vayosanthwanam Elder Care', 'Elder care', Icons.elderly_outlined,
      AppColors.sage, AppColors.forest,
      roles: ['Nurse', 'Caregiver']),
  psychosocial('Psycho-Social Rehabilitation', 'Psycho-social',
      Icons.psychology_outlined, AppColors.mist, AppColors.info,
      roles: ['Social worker', 'Counsellor']),
  deAddiction('IRCA De-Addiction Centre', 'De-addiction',
      Icons.healing_outlined, AppColors.sand, AppColors.goldDeep,
      roles: ['Psychologist', 'Counsellor', 'Warden']),
  childrensHome('Children’s Home', 'Children', Icons.child_care_outlined,
      AppColors.blush, AppColors.attention,
      roles: ['Warden', 'House mother', 'Tutor']),
  specialSchool('Gandhibhavan Special School', 'Special school',
      Icons.school_outlined, AppColors.mist, AppColors.info,
      roles: ['Special teacher', 'Therapist', 'Vocational trainer', 'Helper']),
  kitchen('Kitchen & Stores', 'Kitchen', Icons.restaurant_outlined,
      AppColors.sand, AppColors.goldDeep,
      roles: ['Cook', 'Kitchen helper', 'Store keeper']),
  housekeeping('Housekeeping & Laundry', 'Housekeeping',
      Icons.cleaning_services_outlined, AppColors.neutralSoft,
      AppColors.textSecondary,
      roles: ['Housekeeping staff', 'Laundry staff']),
  security('Security & Transport', 'Security & transport',
      Icons.security_outlined, AppColors.neutralSoft, AppColors.charcoal,
      roles: ['Security guard', 'Driver']),
  office('Office & Accounts', 'Office', Icons.business_center_outlined,
      AppColors.sage, AppColors.forest,
      roles: ['Administrator', 'Accountant', 'Office staff', 'PR officer']),
  maintenance('Maintenance', 'Maintenance', Icons.handyman_outlined,
      AppColors.sage, AppColors.primary,
      roles: ['Electrician', 'Plumber', 'Technician']);

  const Department(this.label, this.short, this.icon, this.tint, this.accent,
      {required this.roles});

  final String label;
  final String short;
  final IconData icon;
  final Color tint;
  final Color accent;
  final List<String> roles;
}

/// What a person in this role usually looks after. Used to pre-fill the
/// form — every person's list can be edited.
const Map<String, List<String>> defaultResponsibilities = {
  'Doctor': [
    'Morning round of the wards',
    'Prescribes and reviews medicines',
    'Decides hospital referrals',
    'On call for emergencies',
  ],
  'Nurse': [
    'Gives medicines on time',
    'Checks and records vitals',
    'Wound care and dressings',
    'Tells the doctor about any change',
  ],
  'Pharmacist': ['Keeps the medicine stock', 'Prepares daily medicine packs'],
  'Physiotherapist': ['Daily exercises for elders', 'Walking and mobility help'],
  'Lab technician': ['Blood and urine tests', 'Keeps test reports on file'],
  'Caregiver': [
    'Bathing, feeding and changing',
    'Turns bedridden residents every 2 hours',
    'Keeps residents company',
    'Tells the nurse about any change',
  ],
  'Social worker': [
    'Traces families of new residents',
    'Follows up with police, CWC and courts',
    'Admission and discharge papers',
  ],
  'Counsellor': ['Counselling sessions', 'Group therapy', 'Talks with families'],
  'Psychologist': ['Assessments', 'Therapy sessions', 'Relapse prevention plans'],
  'Warden': ['Daily routine and discipline', 'Night checks', 'Visitor approvals'],
  'House mother': [
    'Looks after the children day to day',
    'Meals, homework and bedtime',
    'Takes children to school and hospital',
  ],
  'Tutor': ['Evening study hour', 'Helps with homework'],
  'Special teacher': ['Daily classes', 'Individual education plans'],
  'Therapist': ['Speech and occupational therapy', 'Progress notes'],
  'Vocational trainer': ['Tailoring, crafts and work skills'],
  'Helper': ['Helps children move, eat and wash', 'Classroom help'],
  'Cook': [
    'Cooks breakfast, lunch and dinner',
    'Soft and diabetic diets',
    'Kitchen cleanliness',
  ],
  'Kitchen helper': ['Cutting and cleaning', 'Serving food', 'Washing vessels'],
  'Store keeper': [
    'Receives donated items',
    'Keeps the stock register',
    'Gives out daily kitchen stock',
  ],
  'Housekeeping staff': ['Cleans wards and toilets', 'Changes bed linen'],
  'Laundry staff': ['Washes and irons clothes and linen'],
  'Security guard': [
    'Gate register and visitor passes',
    'Night rounds',
    'Nobody leaves without permission',
  ],
  'Driver': [
    'Hospital trips and emergencies',
    'Keeps the vehicle ready',
    'Fills the vehicle logbook',
  ],
  'Administrator': ['Runs the office', 'Approves purchases', 'Staff matters'],
  'Accountant': ['Accounts and receipts', 'Salaries', 'Donation records'],
  'Office staff': ['Front desk and phone calls', 'Files and letters'],
  'PR officer': ['Website and social media', 'Visitor and media relations'],
  'Electrician': ['Wiring and lights', 'Generator and solar'],
  'Plumber': ['Water supply and pipes', 'Tanks and motors'],
  'Technician': ['Biogas plant', 'Repairs around the house'],
};

@immutable
class Staff {
  const Staff({
    required this.id,
    required this.name,
    required this.role,
    required this.department,
    required this.phone,
    this.responsibilities = const [],
    this.isHead = false,
    this.workPlace = '',
    this.qualification = '',
    this.joined,
    this.emergencyName = '',
    this.emergencyPhone = '',
    this.photoUrl,
    this.notes = '',
  });

  final String id;
  final String name;

  /// Plain job name — Doctor, Nurse, Driver, Cook…
  final String role;
  final Department department;
  final String phone;
  final List<String> responsibilities;
  final bool isHead;

  /// Where they usually work, e.g. "Ward B" or "Main gate".
  final String workPlace;
  final String qualification;
  final DateTime? joined;
  final String emergencyName;
  final String emergencyPhone;
  final String? photoUrl;
  final String notes;

  String get firstName =>
      name.replaceFirst(RegExp(r'^(Dr\.|Sr\.)\s*'), '').split(' ').first;
}
