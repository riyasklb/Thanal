import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/pressable.dart';
import '../../state/app_scope.dart';
import 'help_content.dart';
import 'help_parts.dart';
import 'help_progress.dart';

/// Is there room for a list and an open guide side by side?
bool helpSplit(BuildContext context) =>
    Breakpoints.useSidebar(context) &&
    SplitPane.fits(MediaQuery.sizeOf(context).width - 140);

/// Opens a guide: inside its topic (list + guide) on tablets, on its own
/// page on phones.
Future<void> openHelpArticle(BuildContext context, HelpArticle a) =>
    helpSplit(context)
        ? HelpTopicScreen.open(context, a.topic, article: a.id)
        : HelpArticleScreen.open(context, a.id);

/// One guide on its own page (phones).
class HelpArticleScreen extends StatelessWidget {
  const HelpArticleScreen({super.key, required this.articleId});

  final String articleId;

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => HelpArticleScreen(articleId: id)));

  @override
  Widget build(BuildContext context) {
    final a = helpArticle(articleId);
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: a == null
            ? const Center(child: Text('This guide has moved.'))
            : HelpArticleView(
                article: a,
                showBack: true,
                onOpen: (other) => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            HelpArticleScreen(articleId: other.id))),
              ),
      ),
    );
  }
}

/// The guide itself: steps on a timeline, tips, a "take me there" button,
/// 👍 / 👎, and related guides.
class HelpArticleView extends StatefulWidget {
  const HelpArticleView({
    super.key,
    required this.article,
    required this.onOpen,
    this.showBack = false,
  });

  final HelpArticle article;
  final ValueChanged<HelpArticle> onOpen;
  final bool showBack;

  @override
  State<HelpArticleView> createState() => _HelpArticleViewState();
}

class _HelpArticleViewState extends State<HelpArticleView> {
  @override
  void initState() {
    super.initState();
    _markRead();
  }

  @override
  void didUpdateWidget(HelpArticleView old) {
    super.didUpdateWidget(old);
    if (old.article.id != widget.article.id) _markRead();
  }

  void _markRead() {
    final id = widget.article.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) HelpProgress.instance.opened(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = widget.article;
    final topic = helpTopic(a.topic);
    final role = AppScope.of(context).auth.role;
    final related = [
      for (final o in helpArticles)
        if (o.topic == a.topic && o.id != a.id && o.show(role)) o
    ].take(3).toList();

    return ListView(
      key: PageStorageKey('help-${a.id}'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(24, widget.showBack ? 8 : 28, 24,
          MediaQuery.paddingOf(context).bottom + 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.showBack)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: IconButton(
                      tooltip: 'Back',
                      style: IconButton.styleFrom(
                          backgroundColor: AppColors.surface),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 18),
                    ),
                  ),
                if (topic != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: topic.tint,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(topic.icon, size: 15, color: topic.accent),
                        const SizedBox(width: 6),
                        Text(topic.title,
                            style: text.labelMedium?.copyWith(
                                color: topic.accent,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Semantics(
                  header: true,
                  child: Text(a.title,
                      key: const ValueKey('help-article-title'),
                      style: AppTypography.serif(32, height: 1.12)),
                ),
                const SizedBox(height: 10),
                Text(a.summary,
                    style: text.bodyLarge?.copyWith(
                        color: AppColors.textSecondary, height: 1.4)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Meta(Icons.schedule_rounded, '${a.minutes} min read'),
                    _Meta(Icons.format_list_numbered_rounded,
                        '${a.steps.length} steps'),
                  ],
                ),
                const SizedBox(height: 26),
                HelpCard(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < a.steps.length; i++)
                        _StepRow(
                            n: i + 1,
                            step: a.steps[i],
                            last: i == a.steps.length - 1),
                    ],
                  ),
                ),
                if (a.watchOut != null) ...[
                  const SizedBox(height: 14),
                  _Callout(
                    icon: Icons.warning_amber_rounded,
                    label: 'Careful',
                    body: a.watchOut!,
                    tint: AppColors.attentionSoft,
                    accent: AppColors.attention,
                  ),
                ],
                for (final t in a.tips) ...[
                  const SizedBox(height: 14),
                  _Callout(
                    icon: Icons.lightbulb_rounded,
                    label: 'Good to know',
                    body: t,
                    tint: AppColors.warningSoft,
                    accent: AppColors.goldDeep,
                  ),
                ],
                if (a.link != null) ...[
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      key: const ValueKey('help-take-me-there'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg)),
                      ),
                      onPressed: () => openHelpLink(context, a.link!),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: Text(a.link!.label,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                _Helpful(articleId: a.id),
                if (related.isNotEmpty) ...[
                  const HelpHeading('More in this topic'),
                  HelpCard(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      children: [
                        for (final r in related)
                          ArticleRow(
                              article: r, onTap: () => widget.onOpen(r)),
                      ],
                    ),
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

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: AppColors.textSecondary)),
          ],
        ),
      );
}

/// A numbered step on a vertical line.
class _StepRow extends StatelessWidget {
  const _StepRow({required this.n, required this.step, required this.last});

  final int n;
  final HelpStep step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    gradient: AppColors.greenGradient,
                    shape: BoxShape.circle,
                  ),
                  child: Text('$n',
                      style: AppTypography.figure(15, color: Colors.white)),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.sage,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 6, bottom: last ? 14 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title,
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  if (step.detail != null) ...[
                    const SizedBox(height: 4),
                    Text(step.detail!,
                        style: text.bodyMedium?.copyWith(
                            color: AppColors.textSecondary, height: 1.4)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({
    required this.icon,
    required this.label,
    required this.body,
    required this.tint,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String body;
  final Color tint;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(),
                    style: text.labelSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8)),
                const SizedBox(height: 4),
                Text(body,
                    style: text.bodyMedium
                        ?.copyWith(color: AppColors.charcoal, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Was this helpful?" — remembered on this device. A 👎 offers people
/// who can help.
class _Helpful extends StatelessWidget {
  const _Helpful({required this.articleId});

  final String articleId;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: HelpProgress.instance,
      builder: (context, _) {
        final vote = HelpProgress.instance.vote(articleId);
        Widget choice(bool yes) {
          final on = vote == yes;
          return Pressable(
            key: ValueKey('help-vote-${yes ? 'yes' : 'no'}'),
            onTap: () => HelpProgress.instance.setVote(articleId, yes),
            semanticLabel: yes ? 'Yes, helpful' : 'No, not helpful',
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: on
                    ? (yes ? AppColors.forest : AppColors.attention)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                    color: on ? Colors.transparent : AppColors.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                      yes
                          ? Icons.thumb_up_alt_rounded
                          : Icons.thumb_down_alt_rounded,
                      size: 18,
                      color: on ? Colors.white : AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Text(yes ? 'Yes' : 'Not really',
                      style: text.labelLarge?.copyWith(
                          color: on ? Colors.white : AppColors.charcoal)),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 10,
                children: [
                  Text(
                      vote == true
                          ? 'Thank you — glad it helped! 🙏'
                          : 'Was this helpful?',
                      style: text.titleSmall),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [choice(true), const SizedBox(width: 8), choice(false)],
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              child: vote == false
                  ? const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: AskSomeoneCard(compact: true),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        );
      },
    );
  }
}

// --------------------------------------------------------------------------
// A topic: its guides (and, on tablets, the open guide beside them)
// --------------------------------------------------------------------------

class HelpTopicScreen extends StatefulWidget {
  const HelpTopicScreen({super.key, required this.topicId, this.initial});

  final String topicId;
  final String? initial;

  static Future<void> open(BuildContext context, String topicId,
          {String? article}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory,
              body: HelpTopicScreen(topicId: topicId, initial: article))));

  @override
  State<HelpTopicScreen> createState() => _HelpTopicScreenState();
}

class _HelpTopicScreenState extends State<HelpTopicScreen> {
  late String? _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    final role = AppScope.of(context).auth.role;
    final topic = helpTopic(widget.topicId);
    if (topic == null) return const Center(child: Text('Not found'));
    final articles = [
      for (final a in helpArticles)
        if (a.topic == topic.id && a.show(role)) a
    ];
    final faqs = [
      for (final f in helpFaqs)
        if (f.topic == topic.id && f.show(role)) f
    ];
    final split = helpSplit(context);

    if (!split) {
      return _list(context, topic, articles, faqs, split: false);
    }
    if (_selected == null || !articles.any((a) => a.id == _selected)) {
      _selected = articles.firstOrNull?.id;
    }
    final open = _selected == null ? null : helpArticle(_selected!);
    return SplitPane(
      list: _list(context, topic, articles, faqs, split: true),
      detailKey: ValueKey(_selected ?? 'none'),
      detail: open == null
          ? const SplitPlaceholder(
              icon: Icons.menu_book_rounded,
              title: 'Guides',
              message: 'Pick a guide on the left.')
          : HelpArticleView(
              article: open,
              onOpen: (o) => setState(() => _selected = o.id),
            ),
    );
  }

  Widget _list(BuildContext context, HelpTopic topic,
      List<HelpArticle> articles, List<HelpFaq> faqs,
      {required bool split}) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter, 8, AppSpacing.gutter,
            MediaQuery.paddingOf(context).bottom + 32),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Back',
              style: IconButton.styleFrom(backgroundColor: AppColors.surface),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconBadge(
                  icon: topic.icon,
                  size: 58,
                  iconSize: 28,
                  background: topic.tint,
                  foreground: topic.accent),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(topic.title, style: AppTypography.serif(28)),
                    const SizedBox(height: 4),
                    Text(
                        '${articles.length} ${articles.length == 1 ? 'guide' : 'guides'} · ${topic.blurb}',
                        style: text.bodyMedium
                            ?.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          HelpCard(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final a in articles)
                  ArticleRow(
                    article: a,
                    selected: split && a.id == _selected,
                    onTap: () => split
                        ? setState(() => _selected = a.id)
                        : HelpArticleScreen.open(context, a.id),
                  ),
              ],
            ),
          ),
          if (faqs.isNotEmpty) ...[
            const HelpHeading('Questions'),
            FaqCard(faqs: faqs),
          ],
        ],
      ),
    );
  }
}
