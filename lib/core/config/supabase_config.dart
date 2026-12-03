import 'environment.dart';

/// Which Supabase project this build talks to: UAT (testing) or PROD (live).
///
/// Normally decided by the switch in `environment.dart`. A build can also
/// force it with `--dart-define=THANAL_ENV=prod` (or `env/prod.json`).
///
/// The publishable key is meant to ship inside the app: what each person can
/// do is decided by their login and the database's access rules, not by this
/// key. Never put the secret / service-role key in the app.
abstract final class SupabaseConfig {
  static const _forced = String.fromEnvironment('THANAL_ENV');

  /// `uat` or `prod`.
  static const env = _forced == '' ? (currentEnv == AppEnv.prod ? 'prod' : 'uat') : _forced;

  static const isProd = env == 'prod';

  static const url = isProd
      ? 'https://lmyldfoaluxjyvrmtjkj.supabase.co' // thanal-prod
      : 'https://etiinqvlliqjtyfaefzr.supabase.co'; // thanal (UAT)

  static const publishableKey = isProd
      ? 'sb_publishable_sSiYef2nGFXmT97B56njIw_awdTZnu8'
      : 'sb_publishable_nsG8z3Yq1BqDj25Ne_HsMw_Ie5CW6KW';

  /// Shown on the UAT ribbon and in the About line.
  static String get label => isProd ? 'Live' : 'UAT · testing';
}
