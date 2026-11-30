import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../data/auth/account.dart';
import '../../data/profile/my_profile.dart';
import '../../data/staff/staff.dart';
import '../../state/app_scope.dart';
import '../admin/account_parts.dart';

/// "My profile" — each person keeps their own details up to date: photo,
/// the name to call them, contacts, emergency contact and a few facts the
/// house may need. Login number, full name, job and role are set by a
/// manager and shown read-only.
///
/// [setup]: shown once after the welcome guide ("Set up your profile",
/// with "Skip for now").
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key, this.setup = false, this.onDone, this.focus});

  final bool setup;

  /// Setup mode: called after save or skip.
  final VoidCallback? onDone;

  /// Checklist step to bring into view first (e.g. 'emergency').
  final String? focus;

  static Future<void> open(BuildContext context, {String? focus}) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => MyProfileScreen(focus: focus)));

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  late MyProfile _start;
  final _preferred = TextEditingController();
  final _email = TextEditingController();
  final _whatsapp = TextEditingController();
  final _address = TextEditingController();
  final _qualification = TextEditingController();
  final _registration = TextEditingController();
  final _emName = TextEditingController();
  final _emPhone = TextEditingController();

  DateTime? _dob;
  bool _shareBirthday = true;
  String _blood = '';
  List<String> _languages = [];
  String _relation = '';
  bool _whatsappSame = true;

  /// A photo picked on this phone, waiting to be saved.
  String? _newPhoto;
  bool _removePhoto = false;
  bool _showErrors = false;

  final _keys = {
    for (final k in ['photo', 'emergency', 'blood', 'languages', 'birthday', 'address'])
      k: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    _start = AppScope.read(context).profile.profile;
    _fill(_start);
    for (final c in _controllers) {
      c.addListener(_changed);
    }
    if (widget.focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(widget.focus!));
    }
  }

  List<TextEditingController> get _controllers => [
        _preferred, _email, _whatsapp, _address, _qualification,
        _registration, _emName, _emPhone,
      ];

  void _fill(MyProfile p) {
    _preferred.text = p.preferredName;
    _email.text = p.email;
    _whatsapp.text = p.whatsapp;
    _whatsappSame = p.whatsapp.isEmpty;
    _address.text = p.address;
    _qualification.text = p.qualification;
    _registration.text = p.registrationNo;
    _emName.text = p.emergencyName;
    _emPhone.text = p.emergencyPhone;
    _dob = p.dateOfBirth;
    _shareBirthday = p.shareBirthday;
    _blood = p.bloodGroup;
    _languages = [...p.languages];
    _relation = p.emergencyRelation;
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _scrollTo(String key) {
    final ctx = _keys[key]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          alignment: 0.1);
    }
  }

  // ---------------------------------------------------------------- Draft

  MyProfile get _draft => _start.copyWith(
        preferredName: _preferred.text.trim(),
        email: _email.text.trim(),
        whatsapp: _whatsappSame ? '' : _whatsapp.text.trim(),
        dateOfBirth: () => _dob,
        shareBirthday: _shareBirthday,
        bloodGroup: _blood,
        address: _address.text.trim(),
        languages: _languages,
        qualification: _qualification.text.trim(),
        registrationNo: _registration.text.trim(),
        emergencyName: _emName.text.trim(),
        emergencyRelation: _relation,
        emergencyPhone: _emPhone.text.trim(),
        photoPath: _removePhoto
            ? () => null
            : _newPhoto != null
                ? () => 'pending'
                : null,
      );

  bool get _dirty {
    if (_newPhoto != null || _removePhoto) return true;
    final a = _draft.toRow();
    final b = _start.toRow();
    for (final k in a.keys) {
      final x = a[k], y = b[k];
      if (x is List && y is List) {
        if (x.join('|') != y.join('|')) return true;
      } else if (x != y) {
        return true;
      }
    }
    return false;
  }

  // ------------------------------------------------------------ Checking

  String? get _emPhoneError {
    final v = _emPhone.text.trim();
    if (v.isNotEmpty && v.length != 10) return 'Should be 10 digits';
    if (v.isEmpty && _emName.text.trim().isNotEmpty) return 'Add their phone number';
    final me = AppScope.read(context).auth.current;
    if (v.isNotEmpty && v == me?.phone) return 'This is your own number';
    return null;
  }

  String? get _emNameError =>
      _emName.text.trim().isEmpty && _emPhone.text.trim().isNotEmpty
          ? 'Who is this?'
          : null;

  String? get _whatsappError {
    if (_whatsappSame) return null;
    final v = _whatsapp.text.trim();
    return v.isNotEmpty && v.length != 10 ? 'Should be 10 digits' : null;
  }

  String? get _emailError {
    final v = _email.text.trim();
    if (v.isEmpty) return null;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
        ? null
        : 'Check the email address';
  }

  List<String> get _problems => [
        ?_emNameError,
        ?_emPhoneError,
        ?_whatsappError,
        ?_emailError,
      ];

  Future<void> _save() async {
    if (_problems.isNotEmpty) {
      setState(() => _showErrors = true);
      _scrollTo('emergency');
      throw 'Please fix: ${_problems.join(' · ')}';
    }
    final store = AppScope.read(context).profile;
    final draft = _draft.copyWith(
        photoPath: _removePhoto || _newPhoto != null
            ? () => _start.photoPath
            : null);
    await store.save(draft,
        newPhotoFile: _newPhoto, removePhoto: _removePhoto);
    if (!mounted) return;
    _start = store.profile;
    setState(() {
      _newPhoto = null;
      _removePhoto = false;
      _showErrors = false;
    });
    HapticFeedback.mediumImpact();
    if (widget.setup) {
      widget.onDone?.call();
    } else {
      showToast('Your details are up to date.', title: 'Profile saved');
      Navigator.of(context).maybePop();
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text('The changes you made to your profile will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Keep editing')),
          TextButton(
              key: const ValueKey('profile-discard'),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Leave',
                  style: TextStyle(color: AppColors.attention))),
        ],
      ),
    );
    return ok ?? false;
  }

  // --------------------------------------------------------------- Photo

  Future<void> _pickPhoto() async {
    final hasPhoto = !_removePhoto && (_newPhoto != null || _start.hasPhoto);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.ivory,
      builder: (s) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Text('Your photo', style: AppTypography.serif(24)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                    'A clear photo of your face, like on an ID card. '
                    'Colleagues and families will see it.',
                    style: Theme.of(s).textTheme.bodyMedium),
              ),
              _SheetOption(
                  icon: Icons.photo_camera_front_rounded,
                  label: 'Take a selfie',
                  onTap: () => Navigator.pop(s, 'camera')),
              _SheetOption(
                  icon: Icons.photo_library_outlined,
                  label: 'Choose from gallery',
                  onTap: () => Navigator.pop(s, 'gallery')),
              if (hasPhoto)
                _SheetOption(
                    icon: Icons.delete_outline_rounded,
                    label: 'Remove photo',
                    danger: true,
                    onTap: () => Navigator.pop(s, 'remove')),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      setState(() {
        _newPhoto = null;
        _removePhoto = _start.hasPhoto;
      });
      return;
    }
    try {
      final f = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1000,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (f == null || !mounted) return;
      setState(() {
        _newPhoto = f.path;
        _removePhoto = false;
      });
    } catch (_) {
      if (!mounted) return;
      showToast(
          choice == 'camera'
              ? 'Check Thanal is allowed to use the camera in the phone’s settings.'
              : 'Check Thanal is allowed to see photos in the phone’s settings.',
          title: choice == 'camera'
              ? 'Couldn’t open the camera'
              : 'Couldn’t open your photos',
          tone: ToastTone.error);
    }
  }

  ImageProvider? get _photoImage {
    if (_newPhoto != null) return FileImage(File(_newPhoto!));
    if (_removePhoto) return null;
    final url = _start.photoUrl;
    return url == null ? null : ThrottledNetworkImage(url);
  }

  // -------------------------------------------------------------- Pickers

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(1930),
      lastDate: DateTime(now.year - 16, now.month, now.day),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'YOUR DATE OF BIRTH',
    );
    if (d != null) setState(() => _dob = d);
  }

  Future<String?> _ask(String title, String label) async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: label),
          onSubmitted: (v) => Navigator.pop(d, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, c.text),
              child: const Text('Add')),
        ],
      ),
    );
    c.dispose();
    final t = v?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  // -------------------------------------------------------------- Layout

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final me = app.auth.current;
    if (me == null) return const SizedBox.shrink();
    final staff = app.staff.all.where((s) => s.phone == me.phone).firstOrNull;
    final draft = _draft;
    final wide = Breakpoints.useSidebar(context) &&
        MediaQuery.sizeOf(context).width >= 900;

    final sections = <Widget>[
      _aboutSection(me),
      _emergencySection(),
      _contactSection(me),
      _workSection(me, staff),
      const SizedBox(height: 4),
      const _PrivacyNote(),
    ];

    final Widget body;
    if (wide) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 360,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(32, 8, 12, 32),
              children: [
                _photoCard(me, large: true),
                const SizedBox(height: 18),
                _Checklist(profile: draft, onTap: _scrollTo),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 32, 40),
              children: [
                Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _spaced(sections),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter, 4, AppSpacing.gutter, 32),
        children: [
          _photoCard(me, large: false),
          const SizedBox(height: 14),
          _ProgressStrip(profile: draft, onTap: _scrollTo),
          const SizedBox(height: 18),
          ..._spaced(sections),
        ],
      );
    }

    return PopScope(
      canPop: !_dirty || widget.setup,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          backgroundColor: AppColors.ivory,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          titleSpacing: wide ? 32 : AppSpacing.md,
          toolbarHeight: 72,
          title: Row(
            children: [
              if (!widget.setup) ...[
                IconButton(
                  key: const ValueKey('profile-close'),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: IconButton.styleFrom(
                      backgroundColor: AppColors.cream,
                      minimumSize: const Size(44, 44)),
                  icon: const Icon(Icons.close_rounded,
                      color: AppColors.charcoal),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.setup ? 'Set up your profile' : 'My profile',
                        style: AppTypography.serif(26)),
                    Text(
                        widget.setup
                            ? 'One minute — it helps everyone at Gandhibhavan.'
                            : 'Keep your details up to date.',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (widget.setup)
                TextButton(
                  key: const ValueKey('profile-skip'),
                  onPressed: widget.onDone,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary),
                  child: const Text('Skip for now'),
                ),
            ],
          ),
        ),
        body: SafeArea(top: false, bottom: false, child: body),
        bottomNavigationBar: _saveBar(),
      ),
    );
  }

  List<Widget> _spaced(List<Widget> list) => [
        for (final (i, w) in list.indexed) ...[
          if (i > 0) const SizedBox(height: 16),
          w,
        ],
      ];

  Widget _saveBar() {
    final dirty = _dirty;
    return Container(
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, MediaQuery.paddingOf(context).bottom + 12),
      decoration: const BoxDecoration(
        color: AppColors.ivory,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AsyncButton(
                key: const ValueKey('profile-save'),
                label: widget.setup
                    ? (dirty ? 'Save and continue' : 'Continue')
                    : (dirty ? 'Save changes' : 'No changes yet'),
                icon: widget.setup
                    ? Icons.arrow_forward_rounded
                    : Icons.check_rounded,
                onPressed: widget.setup
                    ? (dirty ? _save : () async => widget.onDone?.call())
                    : (dirty ? _save : null),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------- Sections

  Widget _photoCard(Account me, {required bool large}) {
    final text = Theme.of(context).textTheme;
    final size = large ? 132.0 : 104.0;
    final image = _photoImage;
    return Container(
      key: _keys['photo'],
      padding: EdgeInsets.all(large ? 24 : 20),
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Flex(
        direction: large ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment:
            large ? CrossAxisAlignment.center : CrossAxisAlignment.center,
        children: [
          GestureDetector(
            key: const ValueKey('profile-photo'),
            onTap: _pickPhoto,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.9),
                        width: 2),
                  ),
                  child: MonogramAvatar(
                    name: me.name,
                    size: size,
                    background: AppColors.cream,
                    foreground: AppColors.forest,
                    image: image,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [
                        Color(0xFFE6BB72),
                        Color(0xFFB0712A),
                      ]),
                      border: Border.all(color: AppColors.forest, width: 3),
                    ),
                    child: const Icon(Icons.photo_camera_rounded,
                        color: Colors.white, size: 19),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: large ? 0 : 18, height: large ? 16 : 0),
          Flexible(
            // Only stretches side by side (phones); stacked it sizes itself.
            fit: FlexFit.loose,
            flex: large ? 0 : 1,
            child: Column(
              crossAxisAlignment: large
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(me.name,
                    textAlign: large ? TextAlign.center : TextAlign.start,
                    style: AppTypography.serif(large ? 26 : 22,
                        color: Colors.white)),
                const SizedBox(height: 6),
                RoleChip(me.role, dense: true),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _pickPhoto,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.sun,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: Text(
                      image == null ? 'Add your photo' : 'Change photo',
                      style: text.labelLarge?.copyWith(
                          color: AppColors.sun, fontWeight: FontWeight.w700)),
                ),
                if (_newPhoto != null || _removePhoto)
                  Text(
                      _removePhoto
                          ? 'Photo will be removed when you save'
                          : 'New photo — save to keep it',
                      style: text.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.75))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aboutSection(Account me) {
    final text = Theme.of(context).textTheme;
    final age = _draft.ageOn(DateTime.now());
    return _Section(
      icon: Icons.person_rounded,
      title: 'About you',
      children: [
        _ReadOnly(
          label: 'Full name',
          value: me.name,
          note: 'Set by your manager. Ask them if it’s spelled wrong.',
        ),
        AppTextField(
          label: 'What should we call you?',
          controller: _preferred,
          hint: 'e.g. ${me.firstName}, Sr. Grace, Mini',
          helper: 'Used in greetings like “Good morning, ${_preferred.text.trim().isEmpty ? me.firstName : _preferred.text.trim()}”.',
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
        ),
        KeyedSubtree(
          key: _keys['birthday'],
          child: _PickerTile(
            label: 'Date of birth',
            icon: Icons.cake_outlined,
            value: _dob == null
                ? null
                : '${_dob!.day} ${_monthName(_dob!.month)} ${_dob!.year}'
                    '${age == null ? '' : ' · $age years'}',
            placeholder: 'Choose a date',
            onTap: _pickDob,
            onClear: _dob == null ? null : () => setState(() => _dob = null),
          ),
        ),
        if (_dob != null)
          SwitchRow(
            title: 'Share my birthday with the team',
            subtitle: 'Colleagues see the day and month — never the year or your age',
            value: _shareBirthday,
            onChanged: (v) => setState(() => _shareBirthday = v),
          ),
        Column(
          key: _keys['blood'],
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FieldLabel('Blood group'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in MyProfile.bloodGroups)
                  _Choice(
                    label: g,
                    selected: _blood == g,
                    onTap: () => setState(() => _blood = _blood == g ? '' : g),
                    minWidth: 58,
                  ),
                _Choice(
                  label: 'Not sure',
                  selected: false,
                  muted: true,
                  onTap: () => setState(() => _blood = ''),
                ),
              ],
            ),
          ],
        ),
        Column(
          key: _keys['languages'],
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FieldLabel('Languages you speak'),
            const SizedBox(height: 2),
            Text('Tap all that apply.', style: text.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in {
                  ...MyProfile.commonLanguages,
                  ..._languages,
                })
                  _Choice(
                    label: l,
                    selected: _languages.contains(l),
                    check: true,
                    onTap: () => setState(() => _languages.contains(l)
                        ? _languages.remove(l)
                        : _languages.add(l)),
                  ),
                _Choice(
                  label: 'Other',
                  icon: Icons.add_rounded,
                  selected: false,
                  muted: true,
                  onTap: () async {
                    final l = await _ask('Another language', 'Language');
                    if (l != null && !_languages.contains(l)) {
                      setState(() => _languages.add(l));
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _emergencySection() {
    final relations = {
      ...MyProfile.relations,
      if (_relation.isNotEmpty) _relation,
    };
    return KeyedSubtree(
      key: _keys['emergency'],
      child: _Section(
        icon: Icons.emergency_rounded,
        title: 'Emergency contact',
        accent: AppColors.attention,
        subtitle: 'Who should we call if something happens to you at work?',
        children: [
          AppTextField(
            label: 'Their name',
            controller: _emName,
            hint: 'e.g. Thomas Joseph',
            textCapitalization: TextCapitalization.words,
            error: _showErrors ? _emNameError : null,
            prefixIcon: Icons.person_outline_rounded,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('They are your'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in relations)
                    _Choice(
                      label: r,
                      selected: _relation == r,
                      onTap: () =>
                          setState(() => _relation = _relation == r ? '' : r),
                    ),
                  _Choice(
                    label: 'Other',
                    icon: Icons.add_rounded,
                    selected: false,
                    muted: true,
                    onTap: () async {
                      final r = await _ask('How are they related?',
                          'e.g. Uncle, Neighbour');
                      if (r != null) setState(() => _relation = r);
                    },
                  ),
                ],
              ),
            ],
          ),
          AppTextField(
            label: 'Their mobile number',
            controller: _emPhone,
            hint: '10-digit number',
            keyboardType: TextInputType.phone,
            error: _showErrors ? _emPhoneError : null,
            prefixIcon: Icons.call_outlined,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactSection(Account me) {
    final text = Theme.of(context).textTheme;
    return _Section(
      icon: Icons.contact_phone_rounded,
      title: 'Contact',
      children: [
        _ReadOnly(
          label: 'Mobile number (your login)',
          value: '+91 ${me.phone.substring(0, 5)} ${me.phone.substring(5)}',
          note: 'Changed number? Tell your manager — it’s how you sign in.',
        ),
        Row(
          children: [
            const Icon(Icons.chat_rounded, color: Color(0xFF25A35A), size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text('WhatsApp on the same number',
                  style: text.titleSmall),
            ),
            Switch(
              key: const ValueKey('profile-whatsapp-same'),
              value: _whatsappSame,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => setState(() => _whatsappSame = v),
            ),
          ],
        ),
        if (!_whatsappSame)
          AppTextField(
            label: 'WhatsApp number',
            controller: _whatsapp,
            hint: '10-digit number',
            keyboardType: TextInputType.phone,
            error: _showErrors ? _whatsappError : null,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),
        AppTextField(
          label: 'Email (optional)',
          controller: _email,
          hint: 'name@example.com',
          keyboardType: TextInputType.emailAddress,
          textCapitalization: TextCapitalization.none,
          error: _showErrors ? _emailError : null,
          prefixIcon: Icons.alternate_email_rounded,
        ),
        KeyedSubtree(
          key: _keys['address'],
          child: AppTextField(
            label: 'Home address',
            controller: _address,
            hint: 'House name, place, district, PIN code',
            maxLines: 3,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [LengthLimitingTextInputFormatter(300)],
          ),
        ),
      ],
    );
  }

  Widget _workSection(Account me, Staff? staff) {
    return _Section(
      icon: Icons.work_rounded,
      title: 'Work',
      children: [
        if (staff != null) ...[
          _ReadOnly(
            label: 'Job',
            value: '${staff.role} · ${staff.department.label}',
            note: staff.joined == null
                ? null
                : 'With Gandhibhavan since ${_monthName(staff.joined!.month)} ${staff.joined!.year}',
          ),
        ] else
          _ReadOnly(
            label: 'Role in Thanal',
            value: me.role.label,
            note: 'Your manager links your login to the staff list.',
          ),
        AppTextField(
          label: 'Qualification',
          controller: _qualification,
          hint: 'e.g. GNM Nursing, BSW, Plus Two',
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
        ),
        AppTextField(
          label: 'Registration / licence number (if any)',
          controller: _registration,
          hint: 'e.g. Kerala Nurses & Midwives Council number',
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
        ),
      ],
    );
  }

  static String _monthName(int m) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][m - 1];
}

// ---------------------------------------------------------------- Parts

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.children,
    this.subtitle,
    this.accent = AppColors.forest,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color accent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.surface, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, style: AppTypography.serif(21)),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!,
                style: text.bodyMedium
                    ?.copyWith(color: AppColors.textSecondary)),
          ],
          for (final c in children) ...[
            const SizedBox(height: 16),
            c,
          ],
        ],
      ),
    );
  }
}

class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.cream.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(),
                    style: text.labelSmall?.copyWith(letterSpacing: 0.8)),
                const SizedBox(height: 3),
                Text(value,
                    style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal)),
                if (note != null) ...[
                  const SizedBox(height: 3),
                  Text(note!, style: text.bodySmall),
                ],
              ],
            ),
          ),
          const Icon(Icons.lock_outline_rounded,
              size: 18, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final IconData icon;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: Container(
              height: 54,
              padding: const EdgeInsets.only(left: 14, right: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: AppColors.muted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(value ?? placeholder,
                        style: text.bodyLarge?.copyWith(
                            color: value == null
                                ? AppColors.muted
                                : AppColors.charcoal)),
                  ),
                  if (onClear != null)
                    IconButton(
                      tooltip: 'Clear',
                      onPressed: onClear,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(Icons.calendar_month_outlined,
                          size: 20, color: AppColors.forest),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.check = false,
    this.muted = false,
    this.minWidth = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool check;
  final bool muted;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected ? AppColors.forest : AppColors.surface,
      shape: StadiumBorder(
          side: BorderSide(
              color: selected ? AppColors.forest : AppColors.hairline)),
      child: InkWell(
        key: ValueKey('choice-$label'),
        customBorder: const StadiumBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minWidth, minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected && check) ...[
                  const Icon(Icons.check_rounded,
                      size: 16, color: AppColors.sun),
                  const SizedBox(width: 6),
                ] else if (icon != null) ...[
                  Icon(icon, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                ],
                Text(label,
                    style: text.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : muted
                                ? AppColors.textSecondary
                                : AppColors.charcoal)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.attention : AppColors.forest;
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: danger ? AppColors.attention : AppColors.charcoal)),
    );
  }
}

/// Phone: a slim progress bar with the next thing to add.
class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip({required this.profile, required this.onTap});

  final MyProfile profile;
  final void Function(String key) onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final next = profile.nextStep;
    return Material(
      color: AppColors.sand.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: next == null ? null : () => onTap(next.key),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                      profile.complete
                          ? 'Profile complete'
                          : 'Profile ${profile.doneCount} of ${profile.steps.length} done',
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  if (next != null)
                    Text('Next: ${next.title}',
                        style: text.bodySmall?.copyWith(
                            color: AppColors.goldDeep,
                            fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 10),
              _Bar(value: profile.completeness),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 8,
          child: Stack(
            children: [
              Container(color: Colors.white.withValues(alpha: 0.7)),
              AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                widthFactor: value.clamp(0.02, 1.0),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xFFE6BB72), Color(0xFFB0712A)]),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Tablet: the full checklist beside the form.
class _Checklist extends StatelessWidget {
  const _Checklist({required this.profile, required this.onTap});

  final MyProfile profile;
  final void Function(String key) onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surface, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
              profile.complete
                  ? 'Profile complete'
                  : '${profile.doneCount} of ${profile.steps.length} done',
              style: AppTypography.serif(20)),
          const SizedBox(height: 10),
          _Bar(value: profile.completeness),
          const SizedBox(height: 8),
          for (final s in profile.steps)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onTap(s.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    Icon(
                        s.done
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: s.done ? AppColors.success : AppColors.muted,
                        size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.title,
                              style: text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: s.done
                                      ? AppColors.textSecondary
                                      : AppColors.charcoal)),
                          Text(s.why, style: text.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.shield_outlined,
                color: AppColors.goldDeep, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Only you and the managers can see these details. If you are on '
                'the staff list, your photo, qualification and emergency contact '
                'show there too.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.charcoal, height: 1.45),
              ),
            ),
          ],
        ),
      );
}

// ------------------------------------------------------- Profile tab card

/// The signed-in person on the Profile tab: photo (tap to edit), name,
/// role, and how complete their profile is.
class MyProfileCard extends StatelessWidget {
  const MyProfileCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final me = app.auth.current;
    if (me == null) return const SizedBox.shrink();
    final p = app.profile.profile;
    final loaded = app.profile.loaded;
    final text = Theme.of(context).textTheme;
    final next = p.nextStep;
    final callMe = p.preferredName.trim();

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('my-profile-card'),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          onTap: () => MyProfileScreen.open(context),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.85),
                                width: 1.5),
                          ),
                          child: MonogramAvatar(
                            name: me.name,
                            size: 62,
                            background: AppColors.cream,
                            foreground: AppColors.forest,
                            image: me.photoUrl == null
                                ? null
                                : ThrottledNetworkImage(me.photoUrl!),
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.sun,
                              border:
                                  Border.all(color: AppColors.forest, width: 2),
                            ),
                            child: const Icon(Icons.edit_rounded,
                                size: 13, color: AppColors.forest),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(me.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium
                                  ?.copyWith(color: AppColors.ivory)),
                          if (callMe.isNotEmpty && callMe != me.firstName)
                            Text('Goes by $callMe',
                                style: text.bodySmall?.copyWith(
                                    color: AppColors.ivory
                                        .withValues(alpha: 0.75))),
                          const SizedBox(height: 4),
                          RoleChip(me.role, dense: true),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(me.role.summary,
                    style: text.bodySmall?.copyWith(
                        color: AppColors.ivory.withValues(alpha: 0.8))),
                if (loaded) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CircularProgressIndicator(
                                value: p.completeness,
                                strokeWidth: 4,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.15),
                                color: AppColors.sun,
                              ),
                              Center(
                                child: Text('${p.doneCount}/${p.steps.length}',
                                    style: text.labelSmall?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  next == null
                                      ? 'Your profile is complete'
                                      : 'Finish your profile',
                                  style: text.titleSmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                  next == null
                                      ? 'Tap to update your details'
                                      : 'Next: ${next.title.toLowerCase()}',
                                  style: text.bodySmall?.copyWith(
                                      color: AppColors.sun)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: Colors.white),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
