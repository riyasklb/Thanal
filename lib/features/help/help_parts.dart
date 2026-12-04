import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/toast.dart';
import '../../data/auth/app_role.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../admin/activity_screen.dart';
import '../admin/logins_screen.dart';
import '../admission/admission_screen.dart';
import '../assets/assets_screen.dart';
import '../care/care_today_screen.dart';
import '../chat/chats_screen.dart';
import '../chat/conversation_screen.dart';
import '../donors/donors_screen.dart';
import '../events/events_screen.dart';
import '../onboarding/welcome_tour.dart';
import '../profile/my_profile_screen.dart';
import '../rooms/rooms_screen.dart';
import '../search/global_search_screen.dart';
import '../team/team_parts.dart';
import '../team/team_screen.dart';
import '../visitors/visitors_screen.dart';
import 'help_content.dart';
import 'help_progress.dart';

/// "Take me there" — opens the screen a guide talks about.
Future<void> openHelpLink(BuildContext context, HelpLink link) =>
    switch (link) {
      HelpLink.search => GlobalSearchScreen.open(context),
      HelpLink.tour => WelcomeTour.open(context),
      HelpLink.myProfile => MyProfileScreen.open(context),
      HelpLink.admission => AdmissionScreen.open(context),
      HelpLink.care => CareTodayScreen.open(context),
      HelpLink.rooms => RoomsScreen.open(context),
      HelpLink.visitors => VisitorsScreen.open(context),
      HelpLink.donors => DonorsScreen.open(context),
      HelpLink.events => EventsScreen.open(context),
      HelpLink.assets => AssetsScreen.open(context),
      HelpLink.team => TeamScreen.open(context),
      HelpLink.chats => ChatsScreen.open(context),
      HelpLink.logins => LoginsScreen.open(context),
      HelpLink.activity => ActivityScreen.open(context),
    };

/// White rounded card used across the Help Centre.
class HelpCard extends StatelessWidget {
  const HelpCard(
      {super.key, required this.child, this.padding = const EdgeInsets.all(18)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.hairline),
          boxShadow: [
            BoxShadow(
                color: AppColors.forest.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 6)),
          ],
        ),
        child: child,
      );
}

/// Section heading: small caps label with an optional trailing note.
class HelpHeading extends StatelessWidget {
  const HelpHeading(this.title, {super.key, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 28, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: AppTypography.serif(22, letterSpacing: -0.3)),
            ),
            if (trailing != null)
              Text(trailing!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary)),
          ],
        ),
      );
}

/// One guide in a list: topic icon, title, summary, ✓ when read.
class ArticleRow extends StatelessWidget {
  const ArticleRow({
    super.key,
    required this.article,
    required this.onTap,
    this.selected = false,
    this.showTopic = false,
  });

  final HelpArticle article;
  final VoidCallback onTap;
  final bool selected;
  final bool showTopic;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final topic = helpTopic(article.topic);
    return ListenableBuilder(
      listenable: HelpProgress.instance,
      builder: (context, _) {
        final read = HelpProgress.instance.hasRead(article.id);
        return Pressable(
          key: ValueKey('help-article-${article.id}'),
          onTap: onTap,
          pressedScale: 0.985,
          semanticLabel: '${article.title}. ${article.summary}',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.sand : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: [
                IconBadge(
                  icon: topic?.icon ?? Icons.article_rounded,
                  size: 40,
                  iconSize: 19,
                  background: topic?.tint ?? AppColors.cream,
                  foreground: topic?.accent ?? AppColors.forest,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(article.title, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        showTopic && topic != null
                            ? '${topic.title} · ${article.summary}'
                            : article.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (read)
                  const Icon(Icons.check_circle_rounded,
                      size: 20, color: AppColors.success)
                else
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.muted),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A question that opens to show its answer.
class FaqTile extends StatefulWidget {
  const FaqTile({super.key, required this.faq, this.first = false});

  final HelpFaq faq;
  final bool first;

  @override
  State<FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<FaqTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final f = widget.faq;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.first) const Divider(height: 1),
        Pressable(
          onTap: () => setState(() => _open = !_open),
          pressedScale: 0.99,
          semanticLabel: f.question,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _open ? AppColors.forest : AppColors.sage,
                    shape: BoxShape.circle,
                  ),
                  child: Text('?',
                      style: AppTypography.figure(15,
                          color: _open ? Colors.white : AppColors.forest)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(f.question, style: text.titleSmall)),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_rounded,
                      color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(58, 0, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.answer,
                          style: text.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary)),
                      if (f.link != null) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: AppColors.primary),
                          onPressed: () => openHelpLink(context, f.link!),
                          icon: const Icon(Icons.arrow_forward_rounded,
                              size: 18),
                          label: Text(f.link!.label),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// The questions, in one white card.
class FaqCard extends StatelessWidget {
  const FaqCard({super.key, required this.faqs});

  final List<HelpFaq> faqs;

  @override
  Widget build(BuildContext context) => HelpCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < faqs.length; i++)
              FaqTile(faq: faqs[i], first: i == 0),
          ],
        ),
      );
}

/// "Still need help?" — the people who can sort it out, with Call and
/// Message buttons. Managers ask the Super Admin; everyone else asks the
/// managers.
class AskSomeoneCard extends StatelessWidget {
  const AskSomeoneCard({super.key, this.compact = false});

  final bool compact;

  static List<TeamMember> helpersFor(
      List<TeamMember> everyone, AppRole me, String? myId) {
    final pool = [
      for (final m in everyone)
        if (m.userId != myId) m
    ];
    final order = switch (me) {
      AppRole.superAdmin => const [AppRole.manager, AppRole.superAdmin],
      AppRole.manager => const [AppRole.superAdmin, AppRole.manager],
      _ => const [AppRole.manager, AppRole.superAdmin],
    };
    return [
      for (final r in order) ...pool.where((m) => m.role == r),
    ].take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final people =
        helpersFor(app.team.members, app.auth.role, app.team.myId);
    return Container(
      padding: EdgeInsets.all(compact ? 16 : 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.sand, Color(0xFFFBF3E4)],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.goldLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(
                  icon: Icons.support_agent_rounded,
                  size: 46,
                  iconSize: 24,
                  background: Colors.white,
                  foreground: AppColors.goldDeep),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Still need help?',
                        style: AppTypography.serif(compact ? 18 : 21)),
                    const SizedBox(height: 2),
                    Text(
                      people.isEmpty
                          ? 'Ask the office — someone will sort it out with you.'
                          : 'These people can sort it out with you.',
                      style: text.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (people.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final m in people) _Helper(member: m),
          ],
        ],
      ),
    );
  }
}

class _Helper extends StatelessWidget {
  const _Helper({required this.member});

  final TeamMember member;

  Future<void> _message(BuildContext context) async {
    try {
      final t = await AppScope.read(context).chat.openDirect(member.userId);
      if (context.mounted) await ConversationScreen.open(context, t);
    } catch (e) {
      showToast('$e', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          MemberAvatar(member: member, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall),
                Text(member.role.label,
                    style: text.bodySmall
                        ?.copyWith(color: member.role.accent)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Call ${member.callName}',
            onPressed: member.phone.isEmpty
                ? null
                : () => launchUrl(Uri.parse('tel:${member.phone}')),
            icon: const Icon(Icons.call_rounded, color: AppColors.primary),
          ),
          IconButton(
            tooltip: 'Message ${member.callName}',
            onPressed: () => _message(context),
            icon: const Icon(Icons.chat_bubble_rounded,
                color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}
