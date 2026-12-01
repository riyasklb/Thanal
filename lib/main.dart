import 'package:flutter/foundation.dart';
import 'package:flutter_driver/driver_extension.dart'; // TEMP
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/app_info.dart';
import 'core/config/supabase_config.dart';
import 'core/layout/breakpoints.dart';
import 'core/network/logging_client.dart';
import 'core/network/network_aware_client.dart';
import 'core/network/network_status.dart';
import 'core/push/push_service.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  if (kDebugMode) enableFlutterDriverExtension(enableTextEntryEmulation: false); // TEMP
  WidgetsFlutterBinding.ensureInitialized();

  // Edge-to-edge on Android, transparent bars on both platforms.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayStyle);
  // Phones upright; tablets in landscape.
  await Breakpoints.applyOrientation();

  // The installed version, shown on the splash, sign-in and More.
  await AppInfo.load();

  // Logins, roles and the activity log live in Supabase (Mumbai).
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
    // Every call reports to NetworkStatus (offline banner) and gives up on
    // a dead connection instead of spinning. Debug builds also log every
    // call (secrets redacted); release builds don't.
    httpClient: NetworkAwareClient(kDebugMode ? LoggingClient() : null),
  );

  // Push notifications (Firebase Cloud Messaging). Optional: if it can't
  // start, Thanal works as before without notifications.
  await PushService.instance.init();

  // Watches the connection: offline banner, retries, refresh when back.
  NetworkStatus.instance.start();

  runApp(const ThanalApp());
}
