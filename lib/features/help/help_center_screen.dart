import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/pressable.dart';
import '../../data/auth/app_role.dart';
import '../../state/app_scope.dart';
import '../onboarding/welcome_tour.dart';
import 'help_article.dart';
import 'help_content.dart';
import 'help_parts.dart';
import 'help_progress.dart';

/// Help Centre — search every guide, a "Start here" path for the person's
/// role, topics, common questions and who to ask. Everything is filtered
/// by role, so nobody reads about screens they can't open.
class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const HelpCenterScreen()));

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    final me = AppScope.read(context).auth.current;
    if (me != null) HelpProgress.instance.load(me.id);
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setQuery(String q) {
    _search.value = TextEditingValue(
        text: q, selection: TextSelection.collapsed(offset: q.length));
    setState(() => _query = q);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final role = app.auth.role;
    final first = app.auth.current?.firstName ?? '';
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 860;

    final body = _query.trim().isEmpty
        ? _home(context, role, first, wide)
        : _results(context, role);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: GestureDetector(
        onTap: () => _focus.unfocus(),
        behavior: HitTestBehavior.translucent,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(child: _hero(context, role, first, wide)),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(AppSpacing.gutter, 0,
                  AppSpacing.gutter, MediaQuery.paddingOf(context).bottom + 40),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: KeyedSubtree(
                        key: ValueKey(_query.trim().isEmpty),
                        child: body,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Hero

  Widget _hero(BuildContext context, AppRole role, String first, bool wide) {
    final top = MediaQuery.paddingOf(context).top;
    final popular = [
      for (final id in popularFor(role))
        if (helpArticle(id) case final a? when a.show(role)) a
    ];
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Stack(
        children: [
          // Soft decoration: a big faded lifebuoy and a warm glow.
          Positioned(
            right: -40,
            top: top - 10,
            child: Icon(Icons.support_rounded,
                size: wide ? 300 : 210,
                color: Colors.white.withValues(alpha: 0.05)),
          ),
          Positioned(
            left: -80,
            bottom: -120,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  AppColors.gold.withValues(alpha: 0.22),
                  AppColors.gold.withValues(alpha: 0),
                ]),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter, top + 8, AppSpacing.gutter, 30),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.12)),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 18, color: Colors.white),
                    ),
                    SizedBox(height: wide ? 22 : 14),
                    Row(
                      children: [
                        const Icon(Icons.support_agent_rounded,
                            size: 18, color: AppColors.sun),
                        const SizedBox(width: 8),
                        Text('HELP CENTRE',
                            style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6,
                                color: AppColors.sun)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      header: true,
                      child: Text(
                        first.isEmpty
                            ? 'How can we help?'
                            : 'How can we help, $first?',
                        style: AppTypography.serif(wide ? 44 : 32,
                            color: Colors.white, height: 1.1),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Short, simple guides for ${role.label.toLowerCase()} work at Gandhibhavan — step by step.',
                      style: GoogleFonts.inter(
                          fontSize: wide ? 16.5 : 15,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.86)),
                    ),
                    SizedBox(height: wide ? 24 : 18),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: _SearchBox(
                        controller: _search,
                        focus: _focus,
                        onChanged: (q) => setState(() => _query = q),
                        onClear: () => _setQuery(''),
                      ),
                    ),
                    if (popular.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Popular:',
                              style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.75))),
                          for (final a in popular)
                            _PopularChip(
                                label: a.title,
                                onTap: () => openHelpArticle(context, a)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ Home

  Widget _home(BuildContext context, AppRole role, String first, bool wide) {
    final topics = [for (final t in helpTopics) if (t.show(role)) t];
    final faqs = [for (final f in helpFaqs) if (f.show(role)) f].take(6).toList();

    final start = _StartHere(role: role, first: first);
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RoleCard(role: role),
        const SizedBox(height: 16),
        const _Recent(),
      ],
    );

    return Column(
      key: const ValueKey('help-home'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        FadeSlideIn(
          child: wide
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: start),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: side),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [start, const SizedBox(height: 16), side],
                ),
        ),
        HelpHeading('Browse by topic',
            trailing: '${topics.length} topics'),
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 900
                ? 4
                : c.maxWidth >= 600
                    ? 3
                    : 2;
            const gap = 12.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final t in topics)
                  SizedBox(width: w, child: _TopicCard(topic: t, role: role)),
              ],
            );
          }),
        ),
        const HelpHeading('Common questions'),
        FadeSlideIn(
          delay: const Duration(milliseconds: 140),
          child: FaqCard(faqs: faqs),
        ),
        const SizedBox(height: 28),
        const AskSomeoneCard(),
        const SizedBox(height: 28),
        Text('Thanal · Gandhibhavan International Trust',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall),
        if (AppInfo.label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(AppInfo.label,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.muted)),
          ),
      ],
    );
  }

  // --------------------------------------------------------------- Results

  Widget _results(BuildContext context, AppRole role) {
    final r = searchHelp(_query, role);
    final text = Theme.of(context).textTheme;
    final n = r.articles.length + r.faqs.length;
    return Column(
      key: const ValueKey('help-results'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            r.isEmpty
                ? 'Nothing found for “${_query.trim()}”'
                : '$n ${n == 1 ? 'answer' : 'answers'} for “${_query.trim()}”',
            style: text.titleMedium,
          ),
        ),
        if (r.isEmpty) ...[
          const SizedBox(height: 18),
          HelpCard(
            child: Column(
              children: [
                const IconBadge(
                    icon: Icons.travel_explore_rounded,
                    size: 64,
                    iconSize: 30,
                    background: AppColors.sage,
                    foreground: AppColors.forest),
                const SizedBox(height: 12),
                Text('No guide for that yet', style: AppTypography.serif(20)),
                const SizedBox(height: 6),
                Text(
                    'Try fewer or other words — “bed”, “PIN”, “donation”, “medicine”.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final w in const ['bed', 'PIN', 'visitor', 'chat'])
                      ActionChip(
                        label: Text(w),
                        onPressed: () => _setQuery(w),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const AskSomeoneCard(),
        ],
        if (r.articles.isNotEmpty) ...[
          const HelpHeading('Guides'),
          HelpCard(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final a in r.articles)
                  ArticleRow(
                    article: a,
                    showTopic: true,
                    onTap: () => openHelpArticle(context, a),
                  ),
              ],
            ),
          ),
        ],
        if (r.faqs.isNotEmpty) ...[
          const HelpHeading('Questions'),
          FaqCard(faqs: r.faqs),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------------------

class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.focus,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: const [
          BoxShadow(
              color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: TextField(
        key: const ValueKey('help-search'),
        controller: controller,
        focusNode: focus,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: GoogleFonts.inter(fontSize: 17, color: AppColors.charcoal),
        decoration: InputDecoration(
          hintText: 'Search — e.g. “free bed”, “forgot PIN”',
          hintStyle: GoogleFonts.inter(fontSize: 16, color: AppColors.muted),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: 14, right: 6),
            child: Icon(Icons.search_rounded,
                size: 26, color: AppColors.primary),
          ),
          suffixIcon: ValueListenableBuilder(
            valueListenable: controller,
            builder: (_, v, __) => v.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textSecondary),
                  ),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            borderSide: const BorderSide(color: AppColors.sun, width: 2),
          ),
        ),
      ),
    );
  }
}

class _PopularChip extends StatelessWidget {
  const _PopularChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Text(label,
              style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ),
      );
}

/// Five guides for this role, ticked as they're read.
class _StartHere extends StatelessWidget {
  const _StartHere({required this.role, required this.first});

  final AppRole role;
  final String first;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guides = [
      for (final id in quickStartFor(role))
        if (helpArticle(id) case final a? when a.show(role)) a
    ];
    return ListenableBuilder(
      listenable: HelpProgress.instance,
      builder: (context, _) {
        final p = HelpProgress.instance;
        final done = guides.where((a) => p.hasRead(a.id)).length;
        final all = done == guides.length && guides.isNotEmpty;
        return HelpCard(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Ring(done: done, total: guides.length),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(all ? 'You know your way around 🎉' : 'Start here',
                            style: AppTypography.serif(22)),
                        const SizedBox(height: 4),
                        Text(
                          all
                              ? 'All ${guides.length} guides read. Come back whenever you’re stuck.'
                              : '${guides.length} short guides for ${role.label.toLowerCase()} work. About a minute each.',
                          style: text.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < guides.length; i++)
                _StartRow(
                  n: i + 1,
                  article: guides[i],
                  read: p.hasRead(guides[i].id),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final v = total == 0 ? 0.0 : done / total;
    return SizedBox.square(
      dimension: 68,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: v),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, value, __) => CircularProgressIndicator(
              value: value,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.sage,
              color: done == total ? AppColors.success : AppColors.gold,
            ),
          ),
          Center(
            child: Text('$done/$total',
                style: AppTypography.figure(17, color: AppColors.forest)),
          ),
        ],
      ),
    );
  }
}

class _StartRow extends StatelessWidget {
  const _StartRow(
      {required this.n, required this.article, required this.read});

  final int n;
  final HelpArticle article;
  final bool read;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: ValueKey('help-start-${article.id}'),
      onTap: () => openHelpArticle(context, article),
      pressedScale: 0.985,
      semanticLabel:
          '${article.title}${read ? ', read' : ''}. ${article.minutes} minute.',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: read ? AppColors.success : AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(
                    color: read ? AppColors.success : AppColors.goldLight,
                    width: 1.5),
              ),
              child: read
                  ? const Icon(Icons.check_rounded,
                      size: 18, color: Colors.white)
                  : Text('$n',
                      style: AppTypography.figure(13,
                          color: AppColors.goldDeep)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(article.title,
                  style: text.titleSmall?.copyWith(
                      color: read ? AppColors.textSecondary : null)),
            ),
            Text('${article.minutes} min',
                style: text.bodySmall?.copyWith(color: AppColors.muted)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.role});

  final AppRole role;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: role.tint,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                  icon: role.icon,
                  size: 44,
                  iconSize: 22,
                  background: Colors.white,
                  foreground: role.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('YOU’RE SIGNED IN AS',
                        style: text.labelSmall?.copyWith(
                            color: role.accent, letterSpacing: 0.8)),
                    Text(role.label, style: AppTypography.serif(20)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(role.summary,
              style: text.bodyMedium?.copyWith(color: AppColors.charcoal)),
          const SizedBox(height: 6),
          TextButton.icon(
            key: const ValueKey('help-role-guide'),
            style: TextButton.styleFrom(
                padding: EdgeInsets.zero, foregroundColor: role.accent),
            onPressed: () => WelcomeTour.open(context),
            icon: const Icon(Icons.play_circle_fill_rounded, size: 20),
            label: const Text('Replay my welcome tour',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/// The last guides opened on this device.
class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final role = AppScope.of(context).auth.role;
    return ListenableBuilder(
      listenable: HelpProgress.instance,
      builder: (context, _) {
        final recent = [
          for (final id in HelpProgress.instance.recent)
            if (helpArticle(id) case final a? when a.show(role)) a
        ].take(3).toList();
        final text = Theme.of(context).textTheme;
        return HelpCard(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    const Icon(Icons.history_rounded,
                        size: 18, color: AppColors.goldDeep),
                    const SizedBox(width: 8),
                    Text('Pick up where you left off',
                        style: text.titleSmall),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                  child: Text('Guides you open will show here.',
                      style: text.bodySmall
                          ?.copyWith(color: AppColors.textSecondary)),
                )
              else
                for (final a in recent)
                  ArticleRow(
                      article: a, onTap: () => openHelpArticle(context, a)),
            ],
          ),
        );
      },
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic, required this.role});

  final HelpTopic topic;
  final AppRole role;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guides = [
      for (final a in helpArticles)
        if (a.topic == topic.id && a.show(role)) a
    ];
    return ListenableBuilder(
      listenable: HelpProgress.instance,
      builder: (context, _) {
        final read =
            guides.where((a) => HelpProgress.instance.hasRead(a.id)).length;
        return Pressable(
          key: ValueKey('help-topic-${topic.id}'),
          onTap: () => HelpTopicScreen.open(context, topic.id),
          pressedScale: 0.97,
          semanticLabel: '${topic.title}. ${topic.blurb}. ${guides.length} guides',
          child: Container(
            height: 152,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBadge(
                        icon: topic.icon,
                        size: 46,
                        iconSize: 23,
                        background: topic.tint,
                        foreground: topic.accent),
                    const Spacer(),
                    if (read > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text('$read/${guides.length} read',
                            style: text.labelSmall
                                ?.copyWith(color: AppColors.success)),
                      ),
                  ],
                ),
                const Spacer(),
                Text(topic.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(topic.blurb,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall
                        ?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text('${guides.length} ${guides.length == 1 ? 'guide' : 'guides'}',
                    style: text.labelMedium?.copyWith(
                        color: topic.accent, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        );
      },
    );
  }
}
