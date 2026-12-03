import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../data/chat/chat.dart';
import '../../state/app_scope.dart';

/// Chat colours: soft green bubbles for me, white for others (the
/// WhatsApp feel, in Thanal's greens).
abstract final class ChatColors {
  static const mine = Color(0xFFD8EEDD);
  static const theirs = Colors.white;
  static const wall = Color(0xFFEFE9DC);
  static const read = Color(0xFF2E9BD6);
  static const online = Color(0xFF2FBF71);
  static const unread = Color(0xFF2F7A5B);

  /// Each person's name in a group gets their own colour.
  static const names = [
    Color(0xFF1F7A5C), Color(0xFFB0472F), Color(0xFF3F5E78), Color(0xFF9E5917),
    Color(0xFF7A3E8C), Color(0xFF2B6F9E), Color(0xFF8A6D1F), Color(0xFFB5386B),
  ];
  static Color nameColor(String id) => names[id.hashCode.abs() % names.length];
}

/// "5:32 PM", "Yesterday", "Tuesday", "28/11/26" — like a chat list.
String chatListTime(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return Formatters.time(t);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return Formatters.longDate(t).split(',').first;
  return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${(t.year % 100).toString().padLeft(2, '0')}';
}

/// "Today", "Yesterday", "Monday", "3 December 2026" — day chips.
String chatDayLabel(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return Formatters.longDate(t).split(',').first;
  final long = Formatters.longDate(t).split(', ').last;
  return t.year == now.year ? long : '$long ${t.year}';
}

/// What we call someone in chat.
String chatName(BuildContext context, String? userId) {
  if (userId == null) return 'Someone';
  final app = AppScope.of(context);
  if (userId == app.chat.me) return 'You';
  return app.team.who(userId)?.name ?? 'Someone';
}

/// The chat's name: the group's, or the other person's.
String threadTitle(BuildContext context, ChatThread t) => t.isGroup
    ? (t.title ?? 'Group')
    : AppScope.of(context).team.who(t.otherUser)?.fullName.trim().isNotEmpty == true
        ? AppScope.of(context).team.who(t.otherUser)!.fullName
        : chatName(context, t.otherUser);

/// A person's photo (or initials), with a green dot when they're online.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.userId, this.size = 52, this.showOnline = true});
  final String? userId;
  final double size;
  final bool showOnline;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final who = app.team.who(userId);
    final online = showOnline && userId != null && app.chat.online.contains(userId);
    final avatar = MonogramAvatar(
      name: who?.fullName.isNotEmpty == true ? who!.fullName : (who?.name ?? '?'),
      size: size,
      background: who?.role.tint ?? AppColors.sage,
      foreground: who?.role.accent ?? AppColors.forest,
      image: who?.photoUrl == null ? null : ThrottledNetworkImage(who!.photoUrl!),
    );
    if (!online) return avatar;
    final dot = size * 0.26;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(
              color: ChatColors.online,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// A chat's picture: the other person, or the group's badge.
class ThreadAvatar extends StatelessWidget {
  const ThreadAvatar({super.key, required this.thread, this.size = 52});
  final ChatThread thread;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!thread.isGroup) return PersonAvatar(userId: thread.otherUser, size: size);
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.greenGradient,
      ),
      alignment: Alignment.center,
      child: Icon(Icons.groups_rounded, color: AppColors.sun, size: size * 0.5),
    );
  }
}

/// ✓ sent · ✓✓ blue read · clock while sending · ! when it failed.
class Ticks extends StatelessWidget {
  const Ticks({super.key, required this.state, required this.read, this.size = 16, this.onDark = false});
  final SendState state;
  final bool read;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final grey = onDark ? Colors.white70 : AppColors.muted;
    return switch (state) {
      SendState.sending => Icon(Icons.schedule_rounded, size: size - 2, color: grey),
      SendState.failed => Icon(Icons.error_rounded, size: size, color: AppColors.attention),
      SendState.sent => Icon(read ? Icons.done_all_rounded : Icons.done_rounded,
          size: size, color: read ? ChatColors.read : grey),
    };
  }
}

/// A gold/green pill with a count.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.muted = false});
  final int count;
  final bool muted;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: muted ? AppColors.muted : ChatColors.unread,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(count > 99 ? '99+' : '$count',
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
      );
}

/// Three dots bouncing — someone is typing.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key, this.color = ChatColors.unread, this.size = 6});
  final Color color;
  final double size;

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Transform.translate(
                offset: Offset(0, -3 * _bounce((_c.value - i * 0.18) % 1)),
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  margin: EdgeInsets.symmetric(horizontal: widget.size * 0.22),
                  decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      );

  static double _bounce(double t) => t < 0.3 ? (t / 0.3) : t < 0.6 ? 1 - (t - 0.3) / 0.3 : 0;
}

/// The chat background: warm cream with faint leaves and dots.
class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _WallPainter(),
        child: child,
      );
}

class _WallPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ChatColors.wall);
    final leaf = Paint()..color = AppColors.forest.withValues(alpha: 0.045);
    final dot = Paint()..color = AppColors.gold.withValues(alpha: 0.08);
    const step = 76.0;
    var row = 0;
    for (var y = 10.0; y < size.height + step; y += step, row++) {
      for (var x = (row.isEven ? 12.0 : 50.0); x < size.width + step; x += step) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(((x + y) % 3 - 1) * 0.6);
        final path = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(9, -10, 18, 0)
          ..quadraticBezierTo(9, 10, 0, 0);
        canvas.drawPath(path, leaf);
        canvas.restore();
        canvas.drawCircle(Offset(x + 36, y + 30), 2.2, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
