import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/throttled_network_image.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';

/// The picture behind a resident's avatar: a photo on this phone (just
/// taken at admission), online, or the drawn placeholder.
ImageProvider? residentPhoto(Resident r) => switch (r.photoUrl) {
      null => null,
      final p when p.startsWith('/') => FileImage(File(p)),
      final p => ThrottledNetworkImage(p),
    };

/// WhatsApp-style: the round photo grows out of the avatar to fill the
/// screen. Pinch or double-tap to zoom, tap to hide the bar, swipe down to
/// close — and it shrinks back into the circle.
///
/// [avatar] is the BuildContext of the round photo (where it flies from).
Future<void> openResidentPhoto(BuildContext avatar, Resident r,
    {required String title}) {
  HapticFeedback.selectionClick();
  final box = avatar.findRenderObject() as RenderBox?;
  final from = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  return Navigator.of(avatar, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) =>
        ResidentPhotoViewer(residentId: r.id, title: title, from: from),
  ));
}

class ResidentPhotoViewer extends StatefulWidget {
  const ResidentPhotoViewer({
    super.key,
    required this.residentId,
    required this.title,
    this.from,
  });

  final String residentId;

  /// The name as shown on the profile (children's stay protected).
  final String title;

  /// Where the avatar sits on screen; null just fades in.
  final Rect? from;

  @override
  State<ResidentPhotoViewer> createState() => _ResidentPhotoViewerState();
}

class _ResidentPhotoViewerState extends State<ResidentPhotoViewer>
    with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final AnimationController _snap;

  bool _chrome = true;
  double _drag = 0;
  double _snapFrom = 0;
  Offset _doubleTapAt = Offset.zero;
  bool _saving = false;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _snap = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(
          () => setState(() => _drag = _snapFrom * (1 - _snap.value)));
    _zoom.addListener(() {
      final z = _zoom.value.getMaxScaleOnAxis() > 1.01;
      if (z != _zoomed) setState(() => _zoomed = z);
    });
  }

  @override
  void dispose() {
    _zoom.dispose();
    _snap.dispose();
    super.dispose();
  }

  void _close() {
    // Fly back from the unzoomed photo, so it lands neatly in the circle.
    _zoom.value = Matrix4.identity();
    Navigator.of(context).pop();
  }

  // ------------------------------------------------------------ Gestures

  void _onUpdate(ScaleUpdateDetails d) {
    // Not zoomed, one finger: the drag moves the photo, to close it.
    if (_zoomed || d.pointerCount != 1) return;
    _snap.stop();
    setState(() => _drag += d.focalPointDelta.dy);
  }

  void _onEnd(ScaleEndDetails d) {
    if (_drag == 0) return;
    final fling = d.velocity.pixelsPerSecond.dy.abs() > 900;
    if (_drag.abs() > 120 || fling) {
      _close();
      return;
    }
    _snapFrom = _drag;
    _snap.forward(from: 0);
  }

  void _toggleZoom() {
    if (_zoomed) {
      _zoom.value = Matrix4.identity();
      return;
    }
    const s = 2.5;
    final p = _doubleTapAt;
    // Zoom in around the spot that was tapped.
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  // ---------------------------------------------------------- Change photo

  Future<void> _changePhoto(Resident r) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.ivory,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              subtitle: const Text('Face to the light, plain wall behind'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final camera = source == ImageSource.camera;
    XFile? f;
    try {
      f = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
    } catch (_) {
      showToast(
          camera
              ? 'Check Thanal is allowed to use the camera in the tablet’s settings.'
              : 'Check Thanal is allowed to see photos in the tablet’s settings.',
          title: 'Couldn’t open the ${camera ? 'camera' : 'photos'}',
          tone: ToastTone.error);
      return;
    }
    if (f == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await AppScope.read(context).store.changePhoto(widget.residentId, f.path);
      _zoom.value = Matrix4.identity();
      showToast(widget.title, title: 'Photo updated');
    } catch (e) {
      showToast('$e', title: 'Couldn’t save the photo', tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ----------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final r = app.store.byId(widget.residentId);
    if (r == null) return const SizedBox.shrink();
    final route = ModalRoute.of(context)!.animation!;
    final canChange = app.auth.role.seesHealth && !r.hasLeft;
    final image = residentPhoto(r);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      // Gives text, buttons and ripples their theme (no yellow underlines).
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
        animation: route,
        builder: (context, _) {
          final size = MediaQuery.sizeOf(context);
          final side = size.shortestSide;
          final t = Curves.easeOutCubic.transform(route.value);
          final flying = route.status != AnimationStatus.completed;
          // Fades as the photo is dragged away.
          final fade = (1 - _drag.abs() / 400).clamp(0.0, 1.0);
          final target = Rect.fromCenter(
              center: size.center(Offset(0, _drag)), width: side, height: side);
          final showBar = _chrome && _drag == 0 && !flying;

          return Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                    color: Colors.black.withValues(alpha: t * fade)),
              ),
              if (flying)
                // The circle opens into the square (and closes on the way back).
                _flight(image, target, t)
              else
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => setState(() => _chrome = !_chrome),
                    onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
                    onDoubleTap: _toggleZoom,
                    child: InteractiveViewer(
                      transformationController: _zoom,
                      minScale: 1,
                      maxScale: 5,
                      // Unzoomed, one-finger drags close the photo instead.
                      panEnabled: _zoomed,
                      onInteractionUpdate: _onUpdate,
                      onInteractionEnd: _onEnd,
                      child: SizedBox(
                        width: size.width,
                        height: size.height,
                        child: Stack(children: [
                          Positioned.fromRect(
                            rect: target,
                            child: _Photo(image: image, sharp: true),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              _topBar(r, canChange, showBar),
              if (!r.hasPhoto && showBar) _noPhoto(r, canChange),
            ],
          );
        },
      ),
      ),
    );
  }

  Widget _flight(ImageProvider? image, Rect target, double t) {
    final from = widget.from;
    if (from == null) {
      return Positioned.fromRect(
        rect: target,
        child: Opacity(opacity: t, child: _Photo(image: image)),
      );
    }
    final rect = Rect.lerp(from, target, t)!;
    return Positioned.fromRect(
      rect: rect,
      child: ClipRRect(
        borderRadius:
            BorderRadius.circular(lerpDouble(from.shortestSide / 2, 0, t)!),
        child: _Photo(image: image),
      ),
    );
  }

  Widget _topBar(Resident r, bool canChange, bool show) {
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: IgnorePointer(
        ignoring: !show,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Container(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xCC000000), Color(0x00000000)],
              ),
            ),
            child: SizedBox(
              height: 72,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Back',
                    color: Colors.white,
                    onPressed: _close,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600)),
                        Text(r.room,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ),
                  if (canChange)
                    _saving
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white)),
                          )
                        : IconButton(
                            tooltip: r.hasPhoto ? 'Change photo' : 'Add a photo',
                            color: Colors.white,
                            onPressed: () => _changePhoto(r),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                  const SizedBox(width: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// No real photo yet: say so, and offer to take one.
  Widget _noPhoto(Resident r, bool canChange) => Positioned(
        left: 0,
        right: 0,
        bottom: MediaQuery.paddingOf(context).bottom + 32,
        child: Column(
          children: [
            const Text('No photo yet — this is a drawing',
                style: TextStyle(color: Colors.white70, fontSize: 14)),
            if (canChange) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _saving ? null : () => _changePhoto(r),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.sun,
                  foregroundColor: AppColors.forest,
                  minimumSize: const Size(200, 50),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Add a photo'),
              ),
            ],
          ],
        ),
      );
}

/// The photo, square-cropped like WhatsApp. The small copy the avatar
/// already loaded shows at once; the sharp one fades in over it.
class _Photo extends StatelessWidget {
  const _Photo({required this.image, this.sharp = false});
  final ImageProvider? image;
  final bool sharp;

  @override
  Widget build(BuildContext context) {
    final img = image;
    if (img == null) return const ColoredBox(color: AppColors.forest);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // Same size the profile avatar decodes at (96 px), so it's in memory.
    final small = Image(
      image: ResizeImage(img,
          width: (96 * dpr).round(), policy: ResizeImagePolicy.fit),
      fit: BoxFit.cover,
      gaplessPlayback: true,
    );
    if (!sharp) return small;
    return Stack(
      fit: StackFit.expand,
      children: [
        small,
        Image(
          image: img,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          frameBuilder: (_, child, frame, sync) => AnimatedOpacity(
            opacity: frame == null && !sync ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: child,
          ),
        ),
      ],
    );
  }
}
