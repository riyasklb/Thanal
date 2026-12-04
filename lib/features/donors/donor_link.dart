import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/guests/donor.dart';
import '../../data/guests/guest_visit.dart';
import '../../state/app_scope.dart';
import '../../state/guests_store.dart';
import 'donor_parts.dart';

/// Short line of what this donor has done with us.
String donorStatsLine(BuildContext context, Donor d) {
  final s = AppScope.of(context).guests.statsFor(d.id);
  return [
    '${s.visits} visit${s.visits == 1 ? '' : 's'}',
    if (s.sent > 0) '${s.sent} sent',
    if (s.totalGiven > 0) inRupees(s.totalGiven),
    lastSeen(s.lastVisit, DateTime.now()).toLowerCase(),
  ].join(' · ');
}

/// A new profile made from what was typed at the gate.
Donor donorFromVisit(GuestVisit g) => Donor(
      id: '',
      name: g.name.isEmpty ? g.organisation : g.name,
      kind: g.organisation.isNotEmpty
          ? DonorKind.organisation
          : DonorKind.person,
      since: DateTime.now(),
      phone: g.phone,
      organisation: g.organisation,
      tags: [
        if (g.purpose == GuestPurpose.sponsorMeal) 'Meal sponsor',
        if (g.purpose == GuestPurpose.volunteer) 'Volunteers',
        if (g.purpose == GuestPurpose.donateItems) 'Groceries',
      ],
    );

/// "Been here before?" — find a saved donor and use their profile.
class DonorFinder extends StatefulWidget {
  const DonorFinder(
      {super.key,
      required this.onPick,
      this.label = 'Been here before? Find their profile'});
  final ValueChanged<Donor> onPick;
  final String label;

  @override
  State<DonorFinder> createState() => _DonorFinderState();
}

class _DonorFinderState extends State<DonorFinder> {
  bool _open = false;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const ValueKey('find-donor'),
          onPressed: () => setState(() => _open = true),
          icon: const Icon(Icons.person_search_outlined, size: 19),
          label: Text(widget.label),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.hairline),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      );
    }
    final found = _q.trim().length < 2
        ? const <Donor>[]
        : AppScope.of(context).guests.searchDonors(_q).take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Find a returning donor',
                hint: 'Name, phone, group or place',
                prefixIcon: Icons.search_rounded,
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            IconButton(
              tooltip: 'Close search',
              onPressed: () => setState(() {
                _open = false;
                _q = '';
              }),
              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
            ),
          ],
        ),
        if (found.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              children: [
                for (final (i, d) in found.indexed) ...[
                  if (i > 0) const Divider(height: 1, indent: 60),
                  ListTile(
                    key: ValueKey('donor-hit-${d.id}'),
                    onTap: () => widget.onPick(d),
                    leading: DonorAvatar(donor: d, size: 38),
                    title: Text(d.who,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text(donorStatsLine(context, d),
                        style: text.bodySmall?.copyWith(fontSize: 12)),
                    trailing: const Text('Use',
                        style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
          ),
        ] else if (_q.trim().length >= 2)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'No saved profile matches. Fill in below — a new profile is made when you save.',
                style: text.bodySmall),
          ),
      ],
    );
  }
}

/// The donor this visit is being added to.
class DonorLinkCard extends StatelessWidget {
  const DonorLinkCard(
      {super.key,
      required this.donor,
      this.title,
      this.actionLabel = 'Remove',
      required this.onAction});
  final Donor donor;
  final String? title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppColors.sage.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          DonorAvatar(donor: donor, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title!,
                      style: text.labelSmall?.copyWith(color: AppColors.forest)),
                Text(donor.who,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(donorStatsLine(context, donor),
                    style: text.bodySmall?.copyWith(fontSize: 12)),
              ],
            ),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: AppColors.primary),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

/// Name used for gifts from someone who didn't give a name.
const anonymousDonor = 'Anonymous';

/// The profile a gift or visit will be kept on — every one is tracked:
/// the profile chosen, else the one with this phone number, else one with
/// exactly this name (when neither has a phone), else null (a new one).
Donor? profileFor(GuestsStore guests, {Donor? picked, required String name, required String phone}) {
  if (picked != null) return picked;
  final byPhone = guests.donorByPhone(phone.trim());
  if (byPhone != null) return byPhone;
  final n = name.trim().isEmpty ? anonymousDonor : name.trim();
  if (phone.trim().isNotEmpty) return null;
  return guests.donors
      .where((d) => d.phone.isEmpty && d.who.toLowerCase() == n.toLowerCase())
      .firstOrNull;
}

/// What can be added to a new profile right at the gate or the desk.
class ProfileExtras {
  XFile? photo;
  VisitorGender gender = VisitorGender.none;
  YearlyDay? birthday;
  String place = '';
  String email = '';

  bool get isEmpty =>
      photo == null && gender == VisitorGender.none && birthday == null &&
      place.trim().isEmpty && email.trim().isEmpty;

  Donor applyTo(Donor d) => d.copyWith(
        gender: gender == VisitorGender.none ? null : gender,
        birthday: birthday,
        place: place.trim().isEmpty ? null : place.trim(),
        email: email.trim().isEmpty ? null : email.trim(),
      );
}

/// Finds or makes the profile for [g] and returns its id. Nothing goes
/// unrecorded: no name means the shared "Anonymous" profile. A new
/// profile gets [extras] (photo, birthday…); an existing one without a
/// photo gets the photo taken now.
Future<String> ensureDonorFor(GuestsStore guests, GuestVisit g,
    {Donor? picked, ProfileExtras? extras}) async {
  final found = profileFor(guests, picked: picked, name: g.who, phone: g.phone);
  if (found != null) {
    if (extras?.photo != null && found.photoPath == null) {
      await guests.saveDonor(found, photo: extras!.photo);
    }
    return found.id;
  }
  if (g.who.trim().isEmpty) {
    return (await guests.saveDonor(Donor(
            id: '', name: anonymousDonor, kind: DonorKind.person, since: DateTime.now())))
        .id;
  }
  var fresh = donorFromVisit(g);
  if (extras != null) fresh = extras.applyTo(fresh);
  return (await guests.saveDonor(fresh, photo: extras?.photo)).id;
}

/// Photo, birthday, place… for the profile being made. Shown while the
/// person isn't on a profile yet (or theirs has no photo).
class ProfileExtrasEditor extends StatefulWidget {
  const ProfileExtrasEditor({
    super.key,
    required this.extras,
    required this.name,
    this.existing,
    this.onChanged,
  });

  final ProfileExtras extras;
  final String name;

  /// The profile it will join, if there is one: then only a missing
  /// photo can be added here.
  final Donor? existing;
  final VoidCallback? onChanged;

  @override
  State<ProfileExtrasEditor> createState() => _ProfileExtrasEditorState();
}

class _ProfileExtrasEditorState extends State<ProfileExtrasEditor> {
  late final _place = TextEditingController(text: widget.extras.place);
  bool _more = false;
  bool _bday = false;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    widget.onChanged?.call();
  }

  Future<void> _photo() async {
    final e = widget.extras;
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: AppColors.forest),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(s, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.forest),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(s, 'gallery'),
            ),
            if (e.photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.attention),
                title: const Text('Remove photo', style: TextStyle(color: AppColors.attention)),
                onTap: () => Navigator.pop(s, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (pick == null) return;
    if (pick == 'remove') {
      e.photo = null;
      _changed();
      return;
    }
    try {
      final f = await ImagePicker().pickImage(
        source: pick == 'camera' ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 85,
        maxWidth: 900,
      );
      if (f != null && mounted) {
        e.photo = f;
        _changed();
      }
    } catch (_) {
      // Camera or photos not available: nothing changes.
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = widget.extras;
    final existing = widget.existing;
    final onlyPhoto = existing != null;
    if (onlyPhoto && existing.photoPath != null) return const SizedBox.shrink();
    final n = widget.name.trim();

    final avatar = GestureDetector(
      onTap: _photo,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(color: AppColors.sand, shape: BoxShape.circle),
            child: e.photo != null
                ? FutureBuilder(
                    future: e.photo!.readAsBytes(),
                    builder: (c, s) => s.hasData
                        ? Image.memory(s.data!, fit: BoxFit.cover)
                        : const SizedBox.shrink(),
                  )
                : Icon(Icons.person_outline_rounded, size: 30, color: AppColors.goldDeep.withValues(alpha: 0.8)),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.forest,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 2),
              ),
              child: const Icon(Icons.photo_camera_rounded, size: 13, color: Colors.white),
            ),
          ),
        ],
      ),
    );

    Widget chip(IconData icon, String label, bool done, VoidCallback onTap) => ActionChip(
          avatar: Icon(done ? Icons.check_circle_rounded : icon,
              size: 17, color: done ? AppColors.success : AppColors.forest),
          label: Text(label),
          onPressed: onTap,
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              avatar,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        onlyPhoto
                            ? 'ADD A PHOTO TO ${existing.who.toUpperCase()}’S PROFILE'
                            : 'NEW DONOR PROFILE',
                        style: text.labelSmall?.copyWith(color: AppColors.forest, letterSpacing: 0.5)),
                    const SizedBox(height: 2),
                    Text(
                      onlyPhoto
                          ? 'Tap the circle to take one.'
                          : (n.isEmpty ? 'Their name goes above' : n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                          fontSize: 16, color: n.isEmpty && !onlyPhoto ? AppColors.muted : null),
                    ),
                    if (!onlyPhoto)
                      Text(e.photo == null ? 'Tap the circle to add a photo' : 'Photo added',
                          style: text.bodySmall?.copyWith(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          if (!onlyPhoto) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                chip(Icons.cake_outlined,
                    e.birthday == null ? 'Birthday' : 'Birthday · ${e.birthday!.label(withYear: false)}',
                    e.birthday != null, () => setState(() => _bday = !_bday)),
                chip(Icons.place_outlined,
                    e.place.trim().isEmpty ? 'Place' : 'Place · ${e.place.trim()}',
                    e.place.trim().isNotEmpty, () => setState(() => _more = !_more)),
              ],
            ),
            if (_bday) ...[
              const SizedBox(height: 12),
              _BirthdayRow(
                value: e.birthday,
                onChanged: (d) {
                  e.birthday = d;
                  _changed();
                },
              ),
            ],
            if (_more) ...[
              const SizedBox(height: 12),
              AppTextField(
                label: 'Place',
                hint: 'Town or area — e.g. Pathanapuram',
                controller: _place,
                textCapitalization: TextCapitalization.words,
                onChanged: (v) {
                  e.place = v;
                  setState(() {});
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Says where this will be recorded — replaces the old "save a profile"
/// switch: every gift and visit now lands on a donor profile.
class TrackedOnProfile extends StatelessWidget {
  const TrackedOnProfile({super.key, required this.existing, required this.name});

  /// The profile it will be added to, or null for a new one.
  final Donor? existing;
  final String name;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final n = name.trim();
    final line = existing != null
        ? 'Will be added to ${existing!.who}’s profile.'
        : n.isEmpty
            ? 'No name given — kept under “$anonymousDonor”.'
            : 'A donor profile for $n will be made, so everything they give stays together.';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.verified_outlined, size: 18, color: AppColors.forest),
        const SizedBox(width: 8),
        Expanded(
          child: Text(line,
              style: text.bodySmall?.copyWith(color: AppColors.forest, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}


/// Day and month side by side — no pop-up, no typing.
class _BirthdayRow extends StatelessWidget {
  const _BirthdayRow({required this.value, required this.onChanged});

  final YearlyDay? value;
  final ValueChanged<YearlyDay?> onChanged;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];
  static int _daysIn(int m) => const [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1];

  @override
  Widget build(BuildContext context) {
    final v = value;
    InputDecoration box(String label) => InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.ivory,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.hairline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.hairline),
          ),
        );
    final month = v?.month;
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: DropdownButtonFormField<int>(
            key: ValueKey('bday-day-${v?.day}-$month'),
            initialValue: v?.day,
            isExpanded: true,
            decoration: box('Day'),
            items: [
              for (var d = 1; d <= (month == null ? 31 : _daysIn(month)); d++)
                DropdownMenuItem(value: d, child: Text('$d')),
            ],
            onChanged: (d) {
              if (d == null) return;
              onChanged(YearlyDay(day: d, month: month ?? DateTime.now().month));
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DropdownButtonFormField<int>(
            key: ValueKey('bday-month-$month'),
            initialValue: month,
            isExpanded: true,
            decoration: box('Month'),
            items: [
              for (var m = 1; m <= 12; m++)
                DropdownMenuItem(value: m, child: Text(_months[m - 1])),
            ],
            onChanged: (m) {
              if (m == null) return;
              final d = v?.day ?? 1;
              onChanged(YearlyDay(day: d > _daysIn(m) ? _daysIn(m) : d, month: m));
            },
          ),
        ),
        if (v != null)
          IconButton(
            tooltip: 'Clear birthday',
            onPressed: () => onChanged(null),
            icon: const Icon(Icons.close_rounded, color: AppColors.muted),
          ),
      ],
    );
  }
}
