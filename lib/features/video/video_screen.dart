import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/layout/breakpoints.dart';

/// Plays a public Facebook video/reel in-app through Facebook's official
/// embedded player, with "Open in Facebook" as a fallback.
class VideoScreen extends StatefulWidget {
  const VideoScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.facebookUrl,
  });

  final String title;
  final String subtitle;
  final String facebookUrl;

  static Future<void> open(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String facebookUrl,
  }) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => VideoScreen(
            title: title, subtitle: subtitle, facebookUrl: facebookUrl),
      ));

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  late final WebViewController _web;
  bool _loading = true;
  bool _failed = false;
  Size? _loadedFor;

  @override
  void initState() {
    super.initState();
    // iOS: play the film inside the page, not in the system full-screen
    // player (which turns to portrait for this reel).
    final params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _web = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted);
    // macOS's web view can't change its background (it throws "opaque is not
    // implemented on macOS"); the page itself is already black there.
    if (defaultTargetPlatform != TargetPlatform.macOS) {
      _web.setBackgroundColor(Colors.black);
    }
    _web.setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) {
            setState(() {
              _failed = true;
              _loading = false;
            });
          }
        },
        // Keep the player inside the app; anything else opens outside.
        onNavigationRequest: (req) {
          final u = req.url;
          final inPlayer = !req.isMainFrame ||
              u.startsWith('about:') ||
              u.startsWith('data:') ||
              u.startsWith('https://www.facebook.com/plugins/') ||
              u == 'https://www.facebook.com/';
          if (inPlayer) return NavigationDecision.navigate;
          _openExternally(u);
          return NavigationDecision.prevent;
        },
      ));

    // Start playing as soon as the player is ready (Android requires
    // this to be allowed explicitly; iOS plays on the first tap).
    final platform = _web.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
  }

  @override
  void dispose() {
    Breakpoints.applyOrientation();
    super.dispose();
  }

  void _load(Size box) {
    // Reels are 9:16 — fit the largest such frame in the available box.
    var w = box.width;
    var h = w * 16 / 9;
    if (h > box.height) {
      h = box.height;
      w = h * 9 / 16;
    }
    final size = Size(w.floorToDouble(), h.floorToDouble());
    if (_loadedFor == size) return;
    _loadedFor = size;
    final href = Uri.encodeComponent(widget.facebookUrl);
    final src = 'https://www.facebook.com/plugins/video.php?href=$href'
        '&show_text=false&width=${size.width.toInt()}'
        '&height=${size.height.toInt()}&playsinline=1';
    _web.loadHtmlString('''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden;
display:flex;align-items:center;justify-content:center}iframe{border:0}</style>
</head><body>
<iframe src="$src" width="${size.width.toInt()}" height="${size.height.toInt()}"
 scrolling="no" allowfullscreen="true"
 allow="autoplay; clipboard-write; encrypted-media; picture-in-picture; web-share"></iframe>
</body></html>''', baseUrl: 'https://www.facebook.com/');
  }

  Future<void> _openExternally([String? url]) async {
    final uri = Uri.parse(url ?? widget.facebookUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showToast('Couldn’t open Facebook.', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, AppSpacing.md, 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded,
                          color: AppColors.ivory),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.title,
                              style: AppTypography.serif(22,
                                  color: AppColors.ivory)),
                          Text(widget.subtitle,
                              style: text.bodySmall?.copyWith(
                                  color:
                                      AppColors.ivory.withValues(alpha: 0.7))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, c) {
                  if (!_failed) _load(c.biggest);
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!_failed) WebViewWidget(controller: _web),
                      if (_loading)
                        const CircularProgressIndicator(color: AppColors.gold),
                      if (_failed)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.wifi_off_rounded,
                                  color: AppColors.gold, size: 40),
                              const SizedBox(height: AppSpacing.md),
                              Text('The video couldn’t load here.',
                                  style: text.titleMedium
                                      ?.copyWith(color: AppColors.ivory)),
                              const SizedBox(height: 4),
                              Text('Check the connection, or watch it on Facebook.',
                                  textAlign: TextAlign.center,
                                  style: text.bodyMedium?.copyWith(
                                      color: AppColors.ivory
                                          .withValues(alpha: 0.7))),
                            ],
                          ),
                        ),
                    ],
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.sm),
                child: OutlinedButton.icon(
                  onPressed: _openExternally,
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Open in Facebook'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: AppColors.ivory,
                    side: BorderSide(
                        color: AppColors.ivory.withValues(alpha: 0.3)),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
