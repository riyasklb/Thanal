import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/pressable.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../team/member_screen.dart';

/// When something happened, in the way staff say it: "2:15 PM" today,
/// "Yesterday 6:40 PM", "12 Nov".
String whenSaid(DateTime at) {
  final day = Formatters.relativeDay(at);
  if (day == 'Today') return Formatters.time(at);
  if (day == 'Yesterday') return 'Yesterday ${Formatters.time(at)}';
  return at.year == DateTime.now().year
      ? Formatters.shortDate(at)
      : Formatters.fullDate(at);
}

bool _dateOnly(DateTime t) =>
    t.hour == 0 && t.minute == 0 && t.second == 0 && t.millisecond == 0;

/// Small round photo (or initials in their role's colour).
class WhoAvatar extends StatelessWidget {
  const WhoAvatar({super.key, required this.who, this.size = 20});
  final Who who;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = who.photoUrl;
    final initial = Container(
      color: who.role.tint,
      alignment: Alignment.center,
      child: Text(
        who.name.isEmpty ? '?' : who.name.characters.first.toUpperCase(),
        style: TextStyle(
            fontSize: size * 0.52,
            fontWeight: FontWeight.w800,
            color: who.role.accent,
            height: 1),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.surface, width: 1.2),
      ),
      child: ClipOval(
        // The initial shows while the photo loads, or if it can't.
        child: url == null ? initial : NetImage(url, fallback: initial),
      ),
    );
  }
}

/// "Added by Mini · Nurse · 2:15 PM" — who did it, with their photo.
/// Tap opens their page, so you can call or message them about it.
/// Shows nothing for old records that never kept a name.
class ByLine extends StatelessWidget {
  const ByLine(
    this.userId, {
    super.key,
    this.verb = 'By',
    this.at,
    this.fallback,
    this.color,
    this.center = false,
    this.timeOnly = false,
  });

  final String? userId;

  /// "Added by", "Checked in by", "Admitted 12 Nov by"…
  final String verb;
  final DateTime? at;

  /// A name kept as text on older records (e.g. vitals "taken by").
  final String? fallback;
  final Color? color;
  final bool center;

  /// Show just the clock time (the date is already on screen).
  final bool timeOnly;

  @override
  Widget build(BuildContext context) {
    final team = AppScope.of(context).team;
    final who = team.who(userId);
    final me = team.isMe(userId);
    final fb = fallback?.trim() ?? '';
    if (who == null && fb.isEmpty) return const SizedBox.shrink();

    final text = Theme.of(context).textTheme;
    final c = color ?? AppColors.textSecondary;
    final name = me ? 'you' : who?.name ?? fb;
    final role = who == null || me
        ? null
        : who.active
            ? who.role.label
            : '${who.role.label}, former staff';
    final canOpen = who != null && who.active && !me;

    final line = Text.rich(
      TextSpan(children: [
        TextSpan(text: '$verb '),
        TextSpan(
            text: name,
            style: TextStyle(
                fontWeight: FontWeight.w700,
                // On a dark card the caller passes a light colour.
                color: color ?? AppColors.charcoal,
                decoration: canOpen ? TextDecoration.underline : null,
                decorationColor: AppColors.hairline)),
        if (role != null) TextSpan(text: ' · $role'),
        // A date with no time (e.g. a diagnosis "since") shows no 12:00 AM.
        if (at != null && !(timeOnly && _dateOnly(at!)))
          TextSpan(text: ' · ${timeOnly ? Formatters.time(at!) : whenSaid(at!)}'),
      ]),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: text.bodySmall?.copyWith(fontSize: 12, color: c, height: 1.3),
    );

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        if (who != null) ...[
          WhoAvatar(who: who, size: 18),
          const SizedBox(width: 6),
        ],
        Flexible(child: line),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: canOpen
          ? Pressable(
              onTap: () => MemberScreen.open(context, who.userId),
              pressedScale: 0.97,
              semanticLabel:
                  '$verb ${who.name}, ${who.role.label}${at == null ? '' : ', ${whenSaid(at!)}'}. Opens their page to call or message.',
              child: row,
            )
          : Semantics(
              label: '$verb $name${role == null ? '' : ', $role'}',
              excludeSemantics: true,
              child: row,
            ),
    );
  }
}

/// A few steps of one record, each with who did it:
///   Checked in   Ravi · Front office · 10:02 AM
///   Gift received Ravi · Front office
///   Checked out  Mini · Nurse · 12:30 PM
class WhoTrail extends StatelessWidget {
  const WhoTrail({super.key, required this.steps});

  /// (what, user id, when) — steps without a person are left out.
  final List<(String, String?, DateTime?)> steps;

  @override
  Widget build(BuildContext context) {
    final team = AppScope.of(context).team;
    final shown = [for (final s in steps) if (team.who(s.$2) != null) s];
    if (shown.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('WHO HANDLED IT',
              style: text.labelSmall?.copyWith(
                  letterSpacing: 1,
                  color: AppColors.goldDeep,
                  fontWeight: FontWeight.w800)),
          for (final s in shown) ByLine(s.$2, verb: s.$1, at: s.$3),
        ],
      ),
    );
  }
}
