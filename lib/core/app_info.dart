import 'package:package_info_plus/package_info_plus.dart';

import 'config/supabase_config.dart';

/// The installed app's version, read once at start-up from the build
/// (pubspec `version: 0.1.0+1` → version "0.1.0", build "1").
abstract final class AppInfo {
  static String version = '';
  static String build = '';

  static Future<void> load() async {
    try {
      final p = await PackageInfo.fromPlatform();
      version = p.version;
      build = p.buildNumber;
    } catch (_) {
      // Not fatal: the version just isn't shown.
    }
  }

  /// "Version 0.1.0 (1)", or '' if it couldn't be read.
  static String get label {
    if (version.isEmpty) return '';
    final env = SupabaseConfig.isProd ? '' : ' · UAT';
    if (build.isEmpty || build == version) return 'Version $version$env';
    return 'Version $version ($build)$env';
  }
}
