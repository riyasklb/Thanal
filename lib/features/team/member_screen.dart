import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../profile/my_profile_screen.dart';
import '../residents/widgets/profile_parts.dart';
import '../staff/staff_parts.dart' show contactStaff;
import '../staff/staff_profile_screen.dart';
import 'request_sheets.dart';
import 'team_parts.dart';
import '../chat/conversation_screen.dart';
import '../../core/widgets/toast.dart';

/// A colleague: who they are, what they do, how to reach them, and the
/// requests between the two of you.
class MemberScreen extends StatelessWidget {
  const MemberScreen({super.key, required this.userId});

  final String userId;

  static Future<void> open(BuildContext context, String userId) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MemberScreen(userId: userId)));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final team = app.team;
    final m = team.byId(userId);
    if (m == null) {
      return const Scaffold(backgroundColor: AppColors.ivory);
    }
    final isMe = m.userId == team.myId;
    final between = isMe ? const <TeamRequest>[] : team.between(m.userId);
    final openBetween = [for (final r in between) if (r.isOpen) r];
    final staffRecord =
        m.staffId == null ? null : app.staff.byId(m.staffId!);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ------------------------------------------------------ Header
          SliverToBoxAdapter(
            child: Container(
              decoration:
                  const BoxDecoration(gradient: AppColors.greenGradient),
              padding: EdgeInsets.fromLTRB(
                  12, MediaQuery.paddingOf(context).top + 8, 12, 22),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (ModalRoute.of(context)?.canPop ?? false)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: AppColors.ivory, size: 20),
                        )
                      else
                        const SizedBox(height: 48),
                    ],
                  ),
                  MemberAvatar(member: m, size: 92, ring: true),
                  const SizedBox(height: 12),
                  Text(m.name,
                      textAlign: TextAlign.center,
                      style: AppTypography.serif(26,
                          color: AppColors.ivory, height: 1.15)),
                  if (m.preferredName != null &&
                      m.preferredName != m.firstName) ...[
                    const SizedBox(height: 2),
                    Text('Goes by “${m.preferredName}”',
                        style: text.bodyMedium?.copyWith(
                            color: AppColors.ivory.withValues(alpha: 0.85))),
                  ],
                  if (m.hasJob) ...[
                    const SizedBox(height: 6),
                    Text(m.jobLine,
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                            color: AppColors.ivory.withValues(alpha: 0.85))),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      RolePill(m.role, onDark: true),
                      if (m.isHead && m.department != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.sun,
                            borderRadius:
                                BorderRadius.circular(AppRadius.pill),
                          ),
                          child: const Text('Head of department',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.forest)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (isMe)
                    FilledButton.tonalIcon(
                      onPressed: () => MyProfileScreen.open(context),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('This is you · Edit my profile'),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _HeaderAction(
                          key: const ValueKey('member-message'),
                          icon: Icons.chat_bubble_rounded,
                          label: 'Message',
                          onTap: () async {
                            try {
                              final t = await AppScope.read(context)
                                  .chat
                                  .openDirect(m.userId);
                              if (context.mounted) {
                                ConversationScreen.open(context, t);
                              }
                            } catch (e) {
                              showToast('$e', tone: ToastTone.error);
                            }
                          },
                        ),
                        const SizedBox(width: 10),
                        _HeaderAction(
                          key: const ValueKey('member-call'),
                          icon: Icons.call_outlined,
                          label: 'Call',
                          onTap: () => contactStaff(context, m.phone),
                        ),
                        const SizedBox(width: 10),
                        _HeaderAction(
                          key: const ValueKey('member-whatsapp'),
                          icon: Icons.chat_outlined,
                          label: 'WhatsApp',
                          onTap: () => contactStaff(
                              context, m.whatsappNumber,
                              whatsapp: true),
                        ),
                        const SizedBox(width: 10),
                        _HeaderAction(
                          key: const ValueKey('member-request'),
                          icon: Icons.send_outlined,
                          label: 'Request',
                          onTap: () => showSendRequestSheet(context, to: m),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),

          SliverPadding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 32),
            sliver: SliverList.list(
              children: [
                // ----------------------------------------- Open requests
                if (openBetween.isNotEmpty)
                  ProfileSection(
                    title: 'Open requests',
                    subtitle: 'Between you and ${m.callName}',
                    child: Column(
                      children: [
                        for (final r in openBetween)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: RequestCard(request: r),
                          ),
                      ],
                    ),
                  ),

                // --------------------------------------------- Quick ask
                if (!isMe)
                  ProfileSection(
                    title: 'Ask ${m.callName}',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final k in RequestKind.values)
                          ActionChip(
                            key: ValueKey('ask-${k.key}'),
                            avatar: Icon(k.icon, size: 18, color: k.accent),
                            label: Text(k.label),
                            backgroundColor: k.tint,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                            onPressed: () => showSendRequestSheet(context,
                                to: m, kind: k),
                          ),
                      ],
                    ),
                  ),

                // ------------------------------------------------- Work
                ProfileSection(
                  title: 'Work',
                  child: InfoCard(children: [
                    FactRow(
                        icon: m.role.icon,
                        label: 'In Thanal',
                        value: '${m.role.label} — ${m.role.summary}'),
                    if (m.job != null)
                      FactRow(
                          icon: Icons.badge_outlined,
                          label: 'Job',
                          value: m.job!),
                    if (m.department != null)
                      FactRow(
                          icon: m.department!.icon,
                          label: 'Department',
                          value: m.department!.label),
                    if (m.workPlace != null)
                      FactRow(
                          icon: Icons.place_outlined,
                          label: 'Works at',
                          value: m.workPlace!),
                    if (m.qualification != null)
                      FactRow(
                          icon: Icons.school_outlined,
                          label: 'Qualification',
                          value: m.qualification!),
                    if (m.languages.isNotEmpty)
                      FactRow(
                          icon: Icons.translate_rounded,
                          label: 'Speaks',
                          value: m.languages.join(', ')),
                    if (m.joined != null)
                      FactRow(
                          icon: Icons.event_outlined,
                          label: 'Joined',
                          value: Formatters.fullDate(m.joined!)),
                    if (!m.hasJob)
                      const FactRow(
                          icon: Icons.badge_outlined,
                          label: 'Job',
                          value: 'Not on the staff list yet',
                          last: true),
                  ]),
                ),

                if (m.responsibilities.isNotEmpty)
                  ProfileSection(
                    title: 'Looks after',
                    child: InfoCard(children: [
                      for (final (i, r) in m.responsibilities.indexed) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_outline_rounded,
                                  size: 18, color: AppColors.forest),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(r,
                                    style: text.bodyMedium?.copyWith(
                                        color: AppColors.charcoal)),
                              ),
                            ],
                          ),
                        ),
                        if (i < m.responsibilities.length - 1)
                          const Divider(indent: 42, endIndent: 14, height: 1),
                      ],
                    ]),
                  ),

                // ---------------------------------------------- Contact
                ProfileSection(
                  title: 'Contact',
                  child: InfoCard(children: [
                    _ContactRow(
                      icon: Icons.call_outlined,
                      label: 'Phone',
                      value: m.phone,
                      onTap: isMe ? null : () => contactStaff(context, m.phone),
                    ),
                    if (m.whatsapp != null)
                      _ContactRow(
                        icon: Icons.chat_outlined,
                        label: 'WhatsApp',
                        value: m.whatsapp!,
                        onTap: isMe
                            ? null
                            : () => contactStaff(context, m.whatsapp!,
                                whatsapp: true),
                      ),
                    if (m.email != null)
                      _ContactRow(
                        icon: Icons.mail_outline_rounded,
                        label: 'Email',
                        value: m.email!,
                        onTap: isMe
                            ? null
                            : () => launchUrl(Uri.parse('mailto:${m.email}')),
                      ),
                  ]),
                ),

                // ------------------------- Staff record (managers only)
                if (staffRecord != null && app.auth.role.canEditStaff)
                  ProfileSection(
                    title: 'Staff record',
                    child: InfoCard(children: [
                      InkWell(
                        onTap: () =>
                            StaffProfileScreen.open(context, staffRecord.id),
                        child: const FactRow(
                            icon: Icons.folder_shared_outlined,
                            label: 'Staff list',
                            value: 'Emergency contact, notes, edit  ›',
                            last: true),
                      ),
                    ]),
                  ),

                // ------------------------------------------ Past requests
                if (between.length > openBetween.length)
                  ProfileSection(
                    title: 'Earlier requests',
                    child: Column(
                      children: [
                        for (final r in between.where((r) => !r.isOpen).take(6))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: RequestCard(request: r),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow(
      {required this.icon,
      required this.label,
      required this.value,
      this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.goldDeep),
            const SizedBox(width: 10),
            SizedBox(
              width: 104,
              child: Text(label, style: text.bodySmall?.copyWith(fontSize: 13)),
            ),
            Expanded(
              child: Text(value,
                  style: text.labelLarge?.copyWith(fontSize: 13.5)),
            ),
            SizedBox(
              height: AppSpacing.minTouch,
              child: onTap == null
                  ? null
                  : Icon(Icons.chevron_right_rounded,
                      color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon + label as one tap target on the green header.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction(
      {super.key,
      required this.icon,
      required this.label,
      required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.ivory.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.sun),
                ),
                const SizedBox(height: 6),
                Text(label,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: AppColors.ivory, fontSize: 12)),
              ],
            ),
          ),
        ),
      );
}
