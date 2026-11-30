import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';

/// The real on-screen keyboard height, read once at the top of the app.
///
/// A Scaffold hides the keyboard inset from the screens inside it (it has
/// already made room), so a screen nested in the tablet shell can't tell
/// the keyboard is up from its own MediaQuery. This carries it down.
class KeyboardInset extends InheritedWidget {
  const KeyboardInset({super.key, required this.bottom, required super.child});

  final double bottom;

  /// Wrap the app (MaterialApp.builder) with this.
  static Widget watch(BuildContext context, Widget child) => KeyboardInset(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
        child: child,
      );

  @override
  bool updateShouldNotify(KeyboardInset old) => old.bottom != bottom;
}

/// Closes the on-screen keyboard, even if no field is focused any more.
void closeKeyboard(BuildContext context) {
  // Unfocus whatever field has focus, wherever it sits (a nested
  // navigator's scope may not be the one holding it).
  FocusManager.instance.primaryFocus?.unfocus();
  FocusScope.of(context).unfocus();
  SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
}

extension KeyboardContext on BuildContext {
  /// The on-screen keyboard is up — anywhere in the app.
  bool get keyboardOpen {
    final k = dependOnInheritedWidgetOfExactType<KeyboardInset>();
    return (k?.bottom ?? MediaQuery.viewInsetsOf(this).bottom) > 0;
  }
}

/// Folds its child away while the keyboard is up, so a form keeps its
/// room for the field being typed in. For step bars and bottom button bars.
class HideWhileTyping extends StatelessWidget {
  const HideWhileTyping({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final typing = context.keyboardOpen;
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: typing ? const SizedBox(width: double.infinity) : child,
    );
  }
}

/// Gives a screen at least [minHeight] to lay out in. When there is less
/// (a landscape tablet with the keyboard up leaves about a third of the
/// screen) the whole screen scrolls instead of overflowing, and the field
/// being typed in is scrolled into view.
class RoomToType extends StatelessWidget {
  const RoomToType({super.key, required this.child, this.minHeight = 560});

  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    // The frame around has already made room for the keyboard; pages
    // inside must not take its height off a second time.
    final page = MediaQuery.removeViewInsets(
        context: context, removeBottom: true, child: child);
    return LayoutBuilder(
      builder: (context, box) {
        final tight = box.hasBoundedHeight && box.maxHeight < minHeight;
        // Same widgets either way, so pages keep their state.
        return SingleChildScrollView(
          physics: tight
              ? const ClampingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: SizedBox(
            height: tight || !box.hasBoundedHeight ? minHeight : box.maxHeight,
            child: page,
          ),
        );
      },
    );
  }
}

/// Lays its child out at the full screen height even while the keyboard
/// takes the bottom of the screen; the keyboard simply covers the bottom.
/// For panels that don't hold the field being typed in — the side menu,
/// the sign-in photo panel — so they don't squash or overflow.
class IgnoreKeyboard extends StatelessWidget {
  const IgnoreKeyboard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = context.dependOnInheritedWidgetOfExactType<KeyboardInset>();
    final inset = k?.bottom ?? 0;
    // Same widgets with or without the keyboard, so nothing below is rebuilt
    // from scratch when it opens.
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedHeight) return child;
        final h = box.maxHeight + inset;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            // Take the child's own width: in a Row the width is unbounded.
            fit: OverflowBoxFit.deferToChild,
            minHeight: h,
            maxHeight: h,
            child: child,
          ),
        );
      },
    );
  }
}
