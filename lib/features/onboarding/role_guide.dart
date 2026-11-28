import 'package:flutter/material.dart';

import '../../data/auth/app_role.dart';

/// One line in the welcome guide.
class GuideItem {
  const GuideItem(this.icon, this.title, this.detail);

  final IconData icon;
  final String title;
  final String detail;
}

/// Plain-language guide to a role: what this person can do, what other
/// people look after (so nothing feels "missing"), their everyday
/// responsibilities, the house rules everyone keeps, and where things are.
///
/// "Can" and "handled by others" come straight from [AppRole]'s
/// permission getters, so the guide never promises more than the app (and
/// the database) allows.
class RoleGuide {
  const RoleGuide._(this.role);

  factory RoleGuide.of(AppRole role) => RoleGuide._(role);

  final AppRole role;

  /// One sentence under the role name.
  String get promise => switch (role) {
        AppRole.superAdmin =>
          'You can see and change everything in Thanal, and you decide who else gets a login.',
        AppRole.manager =>
          'You run the house day to day: residents, visitors, donations, staff and logins.',
        AppRole.nurse =>
          'You look after the residents’ care: health, medicines, admissions and family visits.',
        AppRole.frontOffice =>
          'You are the face of Gandhibhavan at the gate: guests, visits and donations.',
        AppRole.staff =>
          'You can find your colleagues and see your own details. More is coming soon.',
      };

  /// Who changes this person's role (null: nobody above them).
  String? get askForAccess => switch (role) {
        AppRole.superAdmin => null,
        AppRole.manager => 'the Super Admin',
        _ => 'your manager',
      };

  // --------------------------------------------------------------- Can do

  List<GuideItem> get canDo {
    final r = role;
    return [
      if (r.seesResidents)
        GuideItem(
          Icons.people_alt_rounded,
          'Residents',
          r.seesHealth
              ? 'Every resident’s profile, health, visitors and timeline.'
              : 'Who lives here, their room and their visitors.',
        ),
      if (r.canAdmit)
        const GuideItem(Icons.person_add_alt_1_rounded, 'New admissions',
            'Admit someone at the gate. Missing papers can come later.'),
      if (r.seesHealth)
        const GuideItem(Icons.medication_rounded, 'Health & medicines',
            'Vitals, conditions, care notes, medicine rounds and AI alerts.'),
      if (r.seesVisitors)
        GuideItem(
          Icons.how_to_reg_rounded,
          'Visitors at the gate',
          r.seesDonations
              ? 'Check in families and guests, give passes, book visits.'
              : 'Check in family visits for residents.',
        ),
      if (r.seesDonations)
        const GuideItem(Icons.volunteer_activism_rounded, 'Donations',
            'Record money, meals and things; give receipts; keep donor profiles.'),
      GuideItem(
        Icons.diversity_3_rounded,
        'Staff',
        r.canEditStaff
            ? 'Add and update the team — departments, jobs and phone numbers.'
            : 'Find anyone in the team and call or WhatsApp them.',
      ),
      if (r.managesLogins)
        GuideItem(
          Icons.key_rounded,
          'Logins & roles',
          r == AppRole.superAdmin
              ? 'Give anyone a login (managers too), reset PINs, turn logins off.'
              : 'Give nurses and front office a login, reset PINs.',
        ),
      if (r.seesActivity)
        const GuideItem(Icons.history_rounded, 'Activity log',
            'See who did what, and when — for every change in the app.'),
    ];
  }

  // ------------------------------------------------- Handled by others

  /// Things this role won't see, and who to ask instead.
  List<GuideItem> get handledByOthers {
    final r = role;
    return [
      if (!r.seesResidents)
        const GuideItem(Icons.people_alt_outlined, 'Residents',
            'Looked after by the care team. Ask a nurse or a manager.'),
      if (r.seesResidents && !r.seesHealth)
        const GuideItem(Icons.medication_outlined, 'Health records & medicines',
            'Private to the care team. For anything medical, call the nurse on duty.'),
      if (!r.canAdmit)
        const GuideItem(Icons.person_add_alt_outlined, 'New admissions',
            'Done by nurses and managers. Call them when someone arrives to stay.'),
      if (!r.seesDonations)
        const GuideItem(Icons.volunteer_activism_outlined, 'Donations & donors',
            'Handled by the front office and managers. Send donors to the office.'),
      if (!r.canEditStaff)
        const GuideItem(Icons.edit_note_rounded, 'Changing the staff list',
            'Only managers add or update people. Tell a manager what changed.'),
      if (!r.managesLogins)
        const GuideItem(Icons.key_off_rounded, 'Logins & PINs',
            'Forgot your PIN, or a colleague needs a login? A manager sets it up in a minute.'),
      if (r.managesLogins && r != AppRole.superAdmin)
        const GuideItem(Icons.shield_outlined, 'Manager logins',
            'Only the Super Admin can make someone a manager.'),
      if (!r.seesActivity)
        const GuideItem(Icons.history_toggle_off_rounded, 'Activity log',
            'Seen by the Super Admin only. Everything you save is recorded there.'),
    ];
  }

  // -------------------------------------------------- Responsibilities

  List<GuideItem> get duties => switch (role) {
        AppRole.superAdmin => const [
            GuideItem(Icons.manage_accounts_rounded, 'Choose the managers',
                'Give managers their login. They create logins for everyone else.'),
            GuideItem(Icons.history_rounded, 'Check the activity log',
                'Look through it now and then — it shows every change and who made it.'),
            GuideItem(Icons.person_off_rounded, 'Close accounts of people who left',
                'Turn off their login and remove them from the staff list the same day.'),
            GuideItem(Icons.fact_check_rounded, 'Keep the records true',
                'Residents, staff and donations should match the registers in the office.'),
          ],
        AppRole.manager => const [
            GuideItem(Icons.key_rounded, 'Set up logins',
                'Give each nurse and front-office person their own login. Never share one.'),
            GuideItem(Icons.diversity_3_rounded, 'Keep the staff list current',
                'Add new people, update jobs and phone numbers, mark department heads.'),
            GuideItem(Icons.notifications_active_rounded, 'Look at “Needs attention”',
                'Check it every day and make sure someone follows up each item.'),
            GuideItem(Icons.lock_reset_rounded, 'Help with PINs',
                'When someone forgets their PIN, reset it and give them the new code.'),
          ],
        AppRole.nurse => const [
            GuideItem(Icons.medication_rounded, 'Medicine rounds',
                'Mark every dose — given, refused or held — at the time you give it.'),
            GuideItem(Icons.monitor_heart_rounded, 'Vitals and changes',
                'Record vitals and anything new in a resident’s condition straight away.'),
            GuideItem(Icons.person_add_alt_1_rounded, 'Admissions',
                'Admit new residents. Fill what you know now; add papers later.'),
            GuideItem(Icons.family_restroom_rounded, 'Family visits',
                'Check visits in and out. Children meet approved visitors only.'),
          ],
        AppRole.frontOffice => const [
            GuideItem(Icons.badge_rounded, 'Check in every guest',
                'Give each guest a pass number and note who is escorting them.'),
            GuideItem(Icons.receipt_long_rounded, 'Record every donation',
                'Money, meals or things — give the receipt and send a thank-you.'),
            GuideItem(Icons.event_available_rounded, 'Book visits and meals',
                'When a sponsor or group calls ahead, book them so the house is ready.'),
            GuideItem(Icons.logout_rounded, 'Check guests out',
                'When they leave, check them out and note what they gave.'),
          ],
        AppRole.staff => const [
            GuideItem(Icons.contact_phone_rounded, 'Keep your details right',
                'Tell a manager if your phone number or job changes.'),
            GuideItem(Icons.support_agent_rounded, 'Reach the right person',
                'Use the staff list to call or WhatsApp a colleague or department head.'),
          ],
      };

  // ------------------------------------------------------- House rules

  /// Kept by everyone, whatever their role.
  List<GuideItem> get houseRules => [
        const GuideItem(Icons.password_rounded, 'Your PIN is yours',
            'Never share it, and never sign in for someone else.'),
        const GuideItem(Icons.phonelink_lock_rounded, 'Sign out on shared devices',
            'On a tablet or phone used by others, sign out from Profile when you finish.'),
        if (role.seesResidents)
          const GuideItem(Icons.child_care_rounded, 'Protect the children',
              'First name only, approved visitors only, and never a photo of their face.'),
        const GuideItem(Icons.visibility_off_rounded, 'Residents’ privacy',
            'What you see in Thanal stays in Gandhibhavan. Don’t share screenshots.'),
        const GuideItem(Icons.edit_note_rounded, 'Everything is signed',
            'What you add is saved with your name and time, so be accurate.'),
      ];

  // ------------------------------------------------------ Where things are

  /// The menu sections this role sees, in order.
  List<GuideItem> get places {
    final r = role;
    return [
      const GuideItem(Icons.home_rounded, 'Home',
          'Today at a glance — numbers, events and updates.'),
      if (r.seesResidents)
        GuideItem(
            Icons.people_alt_rounded,
            'Residents',
            r.seesHealth
                ? 'Find a resident; open their care, visitors and timeline.'
                : 'Find a resident and their visitors.'),
      if (r.seesVisitors)
        const GuideItem(Icons.how_to_reg_rounded, 'Visitors',
            'Who is in the house now, who is expected, and history.'),
      if (r.seesDonations)
        const GuideItem(Icons.volunteer_activism_rounded, 'Donations',
            'This month’s gifts, donor profiles, record a donation.'),
      const GuideItem(Icons.diversity_3_rounded, 'Staff',
          'Departments, jobs and one-tap call or WhatsApp.'),
      const GuideItem(Icons.person_rounded, 'Profile',
          'Your role, this guide, PIN, fingerprint sign-in and sign out.'),
    ];
  }
}
