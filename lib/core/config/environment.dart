/// ┌──────────────────────────────────────────────────────────────────┐
/// │  THE SWITCH — which database does `flutter run` talk to?          │
/// │                                                                  │
/// │    AppEnv.uat   testing data, app "Thanal UAT", orange ribbon    │
/// │    AppEnv.prod  LIVE care-home data, app "Thanal"                │
/// │                                                                  │
/// │  Change the word below, then STOP and run again (hot reload is   │
/// │  not enough — on Android it installs a different app).          │
/// │  Leave it on uat when you commit.                                │
/// └──────────────────────────────────────────────────────────────────┘
const AppEnv currentEnv = AppEnv.uat;

enum AppEnv { uat, prod }

// Android reads the line `currentEnv = AppEnv.…` above from
// android/app/build.gradle.kts to pick the app id and name, so keep its shape.
// A `--dart-define=THANAL_ENV=prod` (VS Code configs, env/*.json) wins over
// the switch, for both Dart and Android.
