import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../widgets/toast.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Ways to add a file. Each sheet offers only the ones that make sense.
enum AttachSource {
  camera('Take a photo', 'Use the camera — good for papers too',
      Icons.photo_camera_outlined),
  video('Record a video', 'Up to 3 minutes', Icons.videocam_outlined),
  gallery('Choose from gallery', 'Pictures already on this phone',
      Icons.photo_library_outlined),
  file('Choose a file', 'PDF, Word or image', Icons.upload_file_outlined);

  const AttachSource(this.label, this.hint, this.icon);
  final String label;
  final String hint;
  final IconData icon;
}

const _videoExt = {'mp4', 'mov', '3gp', 'mkv', 'webm', 'm4v'};
const _imageExt = {'jpg', 'jpeg', 'png', 'heic', 'heif', 'webp', 'gif'};

AttachmentKind kindForName(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (_videoExt.contains(ext)) return AttachmentKind.video;
  if (_imageExt.contains(ext)) return AttachmentKind.photo;
  return AttachmentKind.document;
}

int _seq = 0;
String _newId() => 'AT-${DateTime.now().millisecondsSinceEpoch}-${_seq++}';

/// Shows the "add" sheet, runs the chosen picker and returns the files as
/// [Attachment]s filed under [category]. Returns an empty list on cancel.
Future<List<Attachment>> pickAttachments(
  BuildContext context, {
  required String category,
  Set<AttachSource> sources = const {
    AttachSource.camera,
    AttachSource.gallery,
    AttachSource.file,
  },
  String? title,
  /// Papers: after each photo, offer "Take another page".
  bool pages = false,
}) async {
  final source = await showModalBottomSheet<AttachSource>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title ?? 'Add $category',
                  style: AppTypography.serif(22, height: 1.2)),
              const SizedBox(height: 12),
              for (final s in AttachSource.values)
                if (sources.contains(s))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(context, s),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                    color: AppColors.sage,
                                    shape: BoxShape.circle),
                                child: Icon(s.icon,
                                    size: 20, color: AppColors.forest),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.label, style: text.titleSmall),
                                    Text(s.hint,
                                        style: text.bodySmall
                                            ?.copyWith(fontSize: 12.5)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  color: AppColors.muted),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
  if (source == null || !context.mounted) return const [];

  try {
    final picker = ImagePicker();
    final files = <XFile>[];
    switch (source) {
      case AttachSource.camera:
        // A discharge summary is often 3 pages: keep the camera going.
        while (true) {
          final f = await picker.pickImage(
              source: ImageSource.camera, imageQuality: 82, maxWidth: 2200);
          if (f == null) break;
          files.add(f);
          if (!pages || !context.mounted) break;
          final more = await showDialog<bool>(
            context: context,
            builder: (d) => AlertDialog(
              title: Text('Page ${files.length} saved'),
              content: const Text('Does this paper have another page?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(d, false),
                    child: const Text('That’s all')),
                FilledButton.icon(
                    onPressed: () => Navigator.pop(d, true),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take another page')),
              ],
            ),
          );
          if (more != true) break;
        }
      case AttachSource.video:
        final f = await picker.pickVideo(
            source: ImageSource.camera,
            maxDuration: const Duration(minutes: 3));
        if (f != null) files.add(f);
      case AttachSource.gallery:
        final allowVideo = sources.contains(AttachSource.video);
        if (allowVideo) {
          files.addAll(await picker.pickMultipleMedia(
              imageQuality: 85, maxWidth: 2200));
        } else {
          files.addAll(
              await picker.pickMultiImage(imageQuality: 85, maxWidth: 2200));
        }
      case AttachSource.file:
        final picked = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const [
            'pdf', 'jpg', 'jpeg', 'png', 'heic', 'doc', 'docx'
          ],
        );
        files.addAll(picked.map((p) => p.xFile));
    }

    // Copy into the app's own permanent storage so the record keeps working
    // after the picker's temporary copy is cleaned up.
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/resident_files');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final out = <Attachment>[];
    for (final f in files) {
      final id = _newId();
      final safeName = f.name.replaceAll(RegExp(r'[^\w.\-]'), '_');
      final dest = '${dir.path}/${id}_$safeName';
      try {
        await f.saveTo(dest);
      } catch (_) {
        // Files from Drive/Downloads may only be readable as bytes.
        await File(dest).writeAsBytes(await f.readAsBytes(), flush: true);
      }
      out.add(Attachment(
        id: id,
        category: category,
        kind: kindForName(f.name),
        path: dest,
        name: f.name,
        addedAt: DateTime.now(),
        sizeBytes: await File(dest).length(),
      ));
    }
    if (out.isNotEmpty) HapticFeedback.lightImpact();
    return out;
  } on MissingPluginException catch (e) {
    debugPrint('pickAttachments: $e');
    if (context.mounted) {
      _fail(context,
        'Uploads need a full app restart after the update. Close the app and run it again.');
    }
    return const [];
  } on PlatformException catch (e) {
    debugPrint('pickAttachments: ${e.code} ${e.message}');
    final code = e.code.toLowerCase();
    if (context.mounted) {
      _fail(
        context,
        code.contains('camera') || code.contains('access') || code.contains('permission')
            ? 'Permission is off. Allow camera / photos for Thanal in phone Settings.'
            : 'Couldn’t add the file (${e.code}). Please try again.');
    }
    return const [];
  } catch (e, st) {
    debugPrint('pickAttachments: $e\n$st');
    if (context.mounted) _fail(context, 'Couldn’t add the file: $e');
    return const [];
  }
}

void _fail(BuildContext context, String message) {
  if (!context.mounted) return;
  showToast(message, title: 'Couldn’t add the file', tone: ToastTone.error);
}

/// Opens an attachment: photos in an in-app viewer, everything else with
/// the phone's default app (PDF viewer, video player, Word…).
Future<void> openAttachment(BuildContext context, Attachment a) async {
  if (a.kind == AttachmentKind.photo) {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _PhotoViewer(attachment: a),
    ));
    return;
  }
  var path = a.path;
  if (_isWeb(path)) {
    // Stored online: bring it to the phone first, then open.
    final busy = showToast(a.name,
        title: 'Opening file…', tone: ToastTone.progress);
    try {
      path = await _download(a);
    } catch (_) {
      hideToast(busy);
      showToast('Check the internet and try again.',
          title: 'Couldn’t download ${a.name}', tone: ToastTone.error);
      return;
    }
    hideToast(busy);
  }
  final result = await OpenFilex.open(path);
  if (result.type != ResultType.done && context.mounted) {
    showToast(
        result.type == ResultType.noAppToOpen
            ? 'No app on this device can open ${a.name}.'
            : 'Couldn’t open ${a.name}.',
        tone: ToastTone.error);
  }
}

bool _isWeb(String path) =>
    path.startsWith('https://') || path.startsWith('http://');

/// Downloads a stored file into the phone's cache (once) and returns its path.
Future<String> _download(Attachment a) async {
  final dir = await getTemporaryDirectory();
  final safe = a.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  final file = File('${dir.path}/doc-${a.id}-$safe');
  if (await file.exists() && await file.length() > 0) return file.path;
  final client = HttpClient();
  try {
    final req = await client.getUrl(Uri.parse(a.path));
    final res = await req.close();
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final sink = file.openWrite();
    await res.pipe(sink);
    return file.path;
  } finally {
    client.close();
  }
}

/// The picture for a photo attachment, whether on the phone or online.
Widget _attachmentImage(Attachment a,
    {BoxFit? fit, int? cacheWidth, ImageErrorWidgetBuilder? errorBuilder}) {
  if (_isWeb(a.path)) {
    return Image.network(a.path,
        // Links are re-signed on refresh: keep showing the old picture
        // until the new one arrives, instead of flashing black.
        gaplessPlayback: true,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: errorBuilder,
        // The spinner sits over whatever is showing (the old picture
        // while a re-signed link loads), not in place of it.
        loadingBuilder: (_, child, progress) => progress == null
            ? child
            : Stack(alignment: Alignment.center, fit: StackFit.passthrough, children: [
                child,
                const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              ]));
  }
  return Image.file(File(a.path),
      fit: fit, cacheWidth: cacheWidth, errorBuilder: errorBuilder);
}

/// A photo attachment's picture, on the phone or online (for viewers and
/// galleries outside this file).
Widget attachmentImage(Attachment a,
        {BoxFit? fit, int? cacheWidth, ImageErrorWidgetBuilder? errorBuilder}) =>
    _attachmentImage(a,
        fit: fit, cacheWidth: cacheWidth, errorBuilder: errorBuilder);

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.attachment});

  final Attachment attachment;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(attachment.category,
            style: const TextStyle(color: Colors.white, fontSize: 16)),
      ),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: _attachmentImage(attachment),
        ),
      ),
    );
  }
}

/// Square preview: the image itself, or an icon for videos and documents.
class AttachmentThumb extends StatelessWidget {
  const AttachmentThumb({
    super.key,
    required this.attachment,
    this.size = 72,
    this.onTap,
    this.onRemove,
  });

  final Attachment attachment;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final Widget inner = switch (a.kind) {
      AttachmentKind.photo => _attachmentImage(
          a,
          fit: BoxFit.cover,
          cacheWidth: (size * dpr).round(),
          errorBuilder: (_, _, _) => _iconTile(a),
        ),
      _ => _iconTile(a),
    };
    return Semantics(
      button: onTap != null,
      label: '${a.category}, ${a.kind.label}, ${a.name}',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: onTap,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: inner,
                ),
              ),
            ),
            if (a.kind == AttachmentKind.video)
              const Center(
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: Color(0x99000000),
                  child: Icon(Icons.play_arrow_rounded,
                      size: 18, color: Colors.white),
                ),
              ),
            if (onRemove != null)
              Positioned(
                top: -6,
                right: -6,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.charcoal,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ivory, width: 2),
                    ),
                    child: const Icon(Icons.close_rounded,
                        size: 13, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _iconTile(Attachment a) {
    final isPdf = a.name.toLowerCase().endsWith('.pdf');
    return Container(
      color: a.kind == AttachmentKind.video ? AppColors.forest : AppColors.sand,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            a.kind == AttachmentKind.video
                ? Icons.videocam_rounded
                : isPdf
                    ? Icons.picture_as_pdf_outlined
                    : Icons.description_outlined,
            size: size * 0.34,
            color: a.kind == AttachmentKind.video
                ? AppColors.sun
                : AppColors.goldDeep,
          ),
          if (a.kind == AttachmentKind.document && size >= 64) ...[
            const SizedBox(height: 2),
            Text(
              isPdf ? 'PDF' : a.name.split('.').last.toUpperCase(),
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDeep),
            ),
          ],
        ],
      ),
    );
  }
}
