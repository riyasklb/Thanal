import 'package:flutter/material.dart';

import '../../core/layout/readable_width.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/auth/account.dart';
import '../../data/auth/app_role.dart';
import '../../data/staff/staff.dart';
import '../../state/app_scope.dart';
import '../shared/page_header.dart';
import '../staff/staff_parts.dart';
import 'account_parts.dart';

/// Who can sign in, with which role. Super Admin and managers only.
class LoginsScreen extends StatefulWidget {
  const LoginsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ReadableWidth(child: LoginsScreen())));

  @override
  State<LoginsScreen> createState() => _LoginsScreenState();
}

class _LoginsScreenState extends State<LoginsScreen> {
  @override
  void initState() {
    super.initState();
    AppScope.read(context).auth.loadAccounts().catchError((Object e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final me = auth.current!;
    final text = Theme.of(context).textTheme;
    final all = auth.accounts;
    final waiting = all.where((a) => a.active && a.mustSetPin).length;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-login'),
        onPressed: () => showNewLoginSheet(context),
        backgroundColor: AppColors.forest,
        foregroundColor: AppColors.ivory,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Add login'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 100),
          children: [
            PageHeader(
              title: 'Logins & roles',
              subtitle: all.isEmpty
                  ? 'Loading…'
                  : '${all.where((a) => a.active).length} people can sign in'
                      '${waiting > 0 ? ' · $waiting waiting' : ''}',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.sage.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lock_outline_rounded,
                        size: 18, color: AppColors.forest),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Everyone signs in with their own mobile number and PIN. '
                        'A new login gets a one-time code — tell them the code, '
                        'they choose their PIN.',
                        style: text.bodySmall
                            ?.copyWith(color: AppColors.forest),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final role in AppRole.values)
              if (all.any((a) => a.role == role)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                  child: Text(
                      '${role.label.toUpperCase()} · ${all.where((a) => a.role == role).length}',
                      style: text.labelSmall),
                ),
                Padding(
                  padding: AppSpacing.pagePadding,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final (i, a) in all
                            .where((a) => a.role == role)
                            .indexed) ...[
                          if (i > 0) const Divider(indent: 70, height: 1),
                          _AccountRow(account: a, me: me),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.account, required this.me});

  final Account account;
  final Account me;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = account;
    final (status, color) = accountStatus(a);
    final isMe = a.id == me.id;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('login-${a.id}'),
        onTap: () {
          if (isMe) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('That’s you. Change your PIN from Profile.')));
          } else if (!me.role.canManage(a.role)) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Only the Super Admin can change this login.')));
          } else {
            showLoginSheet(context, a.id);
          }
        },
        child: Opacity(
          opacity: a.active ? 1 : 0.55,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                AccountAvatar(account: a),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isMe ? '${a.name} (you)' : a.name,
                          style: text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(status,
                          style: text.bodySmall?.copyWith(
                              color: color, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                if (!isMe && me.role.canManage(a.role))
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- New login

Future<void> showNewLoginSheet(BuildContext context, {Staff? staff}) =>
    showAppSheet<void>(
      context,
      title: 'New login',
      subtitle: 'Pick the person, then what they can do.',
      builder: (_) => _NewLoginForm(staff: staff),
    );

class _NewLoginForm extends StatefulWidget {
  const _NewLoginForm({this.staff});

  final Staff? staff;

  @override
  State<_NewLoginForm> createState() => _NewLoginFormState();
}

class _NewLoginFormState extends State<_NewLoginForm> {
  late Staff? _staff = widget.staff;
  bool _outsider = false;
  final _query = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  AppRole? _role;

  @override
  void dispose() {
    _query.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// A sensible first guess from their job.
  AppRole? _suggest(Staff s, List<AppRole> allowed) {
    final guess = switch (s.role) {
      'Nurse' || 'Doctor' => AppRole.nurse,
      'Office staff' || 'PR officer' || 'Accountant' => AppRole.frontOffice,
      'Administrator' => AppRole.manager,
      _ => null,
    };
    return allowed.contains(guess) ? guess : null;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final auth = app.auth;
    final allowed = auth.role.canGrant;
    final text = Theme.of(context).textTheme;
    final taken = {for (final a in auth.accounts) a.phone};
    final hits = _query.text.trim().length < 2
        ? const <Staff>[]
        : app.staff.search(_query.text).take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Who is it?', required: true),
        const SizedBox(height: AppSpacing.xs),
        if (_staff != null)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.primary, width: 1.4),
            ),
            child: Row(
              children: [
                StaffAvatar(staff: _staff!, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_staff!.name, style: text.titleSmall),
                      Text(
                          '${_staff!.role} · ${_staff!.department.short} · ${_staff!.phone}',
                          style: text.bodySmall),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _staff = null),
                  child: const Text('Change'),
                ),
              ],
            ),
          )
        else if (_outsider) ...[
          AppTextField(label: 'Full name', controller: _name, required: true),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: 'Mobile number',
            controller: _phone,
            required: true,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),
          TextButton(
            onPressed: () => setState(() => _outsider = false),
            child: const Text('Pick from the staff list instead'),
          ),
        ] else ...[
          AppTextField(
            label: 'Find in staff list',
            controller: _query,
            hint: 'Name, job or phone',
            prefixIcon: Icons.search_rounded,
            onChanged: (_) => setState(() {}),
          ),
          for (final s in hits)
            ListTile(
              key: ValueKey('pick-${s.id}'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              enabled: !taken.contains(s.phone),
              leading: StaffAvatar(staff: s, size: 40),
              title: Text(s.name, style: text.titleSmall),
              subtitle: Text(taken.contains(s.phone)
                  ? 'Already has a login'
                  : '${s.role} · ${s.department.short}'),
              onTap: () => setState(() {
                _staff = s;
                _role ??= _suggest(s, allowed);
              }),
            ),
          TextButton.icon(
            onPressed: () => setState(() => _outsider = true),
            icon: const Icon(Icons.person_outline_rounded, size: 18),
            label: const Text('Not in the staff list (e.g. a trustee)'),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('What can they do?', required: true),
        const SizedBox(height: AppSpacing.xs),
        for (final r in allowed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: OptionCard(
              key: ValueKey('role-${r.key}'),
              title: r.label,
              subtitle: r.summary,
              icon: r.icon,
              tint: r.tint,
              accent: r.accent,
              selected: _role == r,
              onTap: () => setState(() => _role = r),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        AsyncButton(
          key: const ValueKey('create-login'),
          label: 'Create login',
          icon: Icons.key_rounded,
          onPressed: () async {
            final s = _staff;
            final name = s?.name ?? _name.text.trim();
            final phone = s?.phone ?? _phone.text.trim();
            if (s == null && !_outsider) throw 'Pick the person first.';
            if (_role == null) throw 'Choose what they can do.';
            final (account, code) = await auth.create(
              name: name,
              phone: phone,
              role: _role!,
            );
            if (!context.mounted) return;
            Navigator.pop(context);
            await showCodeSheet(context, account: account, code: code);
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- Login details

Future<void> showLoginSheet(BuildContext context, String id) {
  final a = AppScope.read(context).auth.accounts.firstWhere((x) => x.id == id);
  return showAppSheet<void>(
    context,
    title: a.name,
    subtitle: '${a.role.label} · ${a.phone}',
    builder: (_) => _LoginDetails(id: id),
  );
}

class _LoginDetails extends StatefulWidget {
  const _LoginDetails({required this.id});

  final String id;

  @override
  State<_LoginDetails> createState() => _LoginDetailsState();
}

class _LoginDetailsState extends State<_LoginDetails> {
  AppRole? _role;

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final a = auth.accounts.firstWhere((x) => x.id == widget.id);
    final text = Theme.of(context).textTheme;
    final (status, color) = accountStatus(a);
    final role = _role ?? a.role;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AccountAvatar(account: a, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RoleChip(a.role),
                  const SizedBox(height: 6),
                  Text(status,
                      style: text.bodySmall?.copyWith(
                          color: color, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Role'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<AppRole>(
          options: [
            for (final r in auth.role.canGrant)
              ChoiceOption(r, r.label, icon: r.icon),
          ],
          selected: {role},
          onChanged: (s) => setState(() => _role = s.first),
        ),
        const SizedBox(height: 6),
        Text(role.summary, style: text.bodySmall),
        if (_role != null && _role != a.role) ...[
          const SizedBox(height: AppSpacing.sm),
          AsyncButton(
            label: 'Make ${a.firstName} ${role.label}',
            icon: Icons.check_rounded,
            onPressed: () async {
              await auth.setRole(a.id, role);
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const Divider(height: 1),
        if (a.active)
          ListTile(
            key: const ValueKey('reset-pin'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.password_rounded, color: AppColors.forest),
            title: const Text('Reset PIN'),
            subtitle: const Text('Gives a new one-time code (also if they lost the first one). Old PIN stops working.'),
            onTap: () async {
              try {
                final code = await auth.resetPin(a.id);
                if (!context.mounted) return;
                Navigator.pop(context);
                await showCodeSheet(context,
                    account: auth.accounts.firstWhere((x) => x.id == a.id),
                    code: code,
                    reset: true);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('$e')));
                }
              }
            },
          ),
        ListTile(
          key: const ValueKey('toggle-login'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(
              a.active ? Icons.block_rounded : Icons.check_circle_outline,
              color: a.active ? AppColors.attention : AppColors.success),
          title: Text(a.active ? 'Turn login off' : 'Turn login back on',
              style: TextStyle(
                  color: a.active ? AppColors.attention : AppColors.success,
                  fontWeight: FontWeight.w600)),
          subtitle: Text(a.active
              ? 'For someone who left or lost their phone. Signs them out everywhere.'
              : 'They can sign in again with their PIN.'),
          onTap: () async {
            final off = a.active;
            final ok = !off ||
                await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: Text('Turn off ${a.firstName}’s login?'),
                        content: const Text(
                            'They won’t be able to sign in. Their staff profile and past work stay as they are.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: const Text('Cancel')),
                          TextButton(
                              onPressed: () => Navigator.pop(d, true),
                              child: const Text('Turn off',
                                  style: TextStyle(color: AppColors.attention))),
                        ],
                      ),
                    ) ==
                    true;
            if (!ok) return;
            await auth.setActive(a.id, !off);
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
