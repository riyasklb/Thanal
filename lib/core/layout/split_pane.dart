import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Tablet list-and-details layout: the list stays on the left and the
/// chosen person or record opens in a rounded panel on the right, so staff
/// never lose their place.
///
/// Use [SplitPane.fits] with the space a screen actually has; below that
/// width screens keep their phone behaviour (tap opens a new page).
class SplitPane extends StatelessWidget {
  const SplitPane({
    super.key,
    required this.list,
    required this.detail,
    this.detailKey,
    this.nested = false,
  });

  /// Room for two panes (landscape tablets).
  static const minWidth = 860.0;

  static bool fits(double width) => width >= minWidth;

  /// Width of the list column for a given screen width.
  static double listWidthFor(double width) =>
      (width * 0.38).clamp(360.0, 460.0);

  final Widget list;
  final Widget detail;

  /// Changes when a different item is chosen (cross-fades the panel).
  final Key? detailKey;

  /// Give the panel its own page stack, so a page opened from inside it
  /// (a person in a department) slides in within the panel.
  final bool nested;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final listWidth = listWidthFor(c.maxWidth);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: listWidth, child: list),
          Expanded(
            child: DetailPanel(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                child: KeyedSubtree(
                  key: detailKey,
                  child: nested ? PanelNavigator(child: detail) : detail,
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

/// Rounded cream panel on the right of a [SplitPane]. Pages placed inside
/// lose their status-bar padding (the panel already sits below it).
class DetailPanel extends StatelessWidget {
  const DetailPanel({super.key, required this.child});

  final Widget child;

  static const radius = 32.0;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(4, pad.top + 14, 20, pad.bottom + 18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: AppColors.surface, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.10),
              blurRadius: 34,
              offset: const Offset(0, 14),
            ),
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 1.5),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            removeLeft: true,
            removeRight: true,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A page stack inside the right panel. The first page has no back arrow
/// (pages check `ModalRoute.canPop`); pages opened on top get one.
class PanelNavigator extends StatefulWidget {
  const PanelNavigator({super.key, required this.child});

  final Widget child;

  @override
  State<PanelNavigator> createState() => _PanelNavigatorState();
}

class _PanelNavigatorState extends State<PanelNavigator> {
  final _hero = HeroController();

  @override
  void dispose() {
    _hero.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HeroControllerScope(
      controller: _hero,
      child: Navigator(
        pages: [MaterialPage<void>(key: const ValueKey('panel-root'), child: widget.child)],
        onDidRemovePage: (_) {},
      ),
    );
  }
}

/// What the right panel shows before anything is chosen.
class SplitPlaceholder extends StatelessWidget {
  const SplitPlaceholder({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.card,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.greenGradient,
                  border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.7), width: 2),
                ),
                child: Icon(icon, size: 42, color: AppColors.sun),
              ),
              const SizedBox(height: 22),
              Text(title,
                  textAlign: TextAlign.center,
                  style: AppTypography.serif(26, height: 1.15)),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Text(message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Soft highlight behind the chosen row of a [SplitPane] list.
class SelectedRow extends StatelessWidget {
  const SelectedRow({super.key, required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? AppColors.sand : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected
              ? AppColors.gold.withValues(alpha: 0.55)
              : Colors.transparent,
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: child,
    );
  }
}
