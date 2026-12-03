# Environments

| | UAT (testing) | PROD (live) |
|---|---|---|
| Supabase project | `thanal` · etiinqvlliqjtyfaefzr | `thanal-prod` · lmyldfoaluxjyvrmtjkj |
| Android app id | com.hopefoundation.thanal.uat | com.hopefoundation.thanal |
| App name on the tablet | Thanal UAT (orange "UAT" ribbon) | Thanal |

## The easy way: the switch
Open `lib/core/config/environment.dart` and set

    const AppEnv currentEnv = AppEnv.uat;   // or AppEnv.prod

then stop the app and run plain

    flutter run

Hot reload is not enough after changing it — on Android it is a different app.
Leave it on `uat` when you commit.

## Forcing one without touching the code
These win over the switch (handy for release builds and VS Code):

    flutter run --dart-define-from-file=env/uat.json
    flutter run --dart-define-from-file=env/prod.json
    flutter build apk --release --dart-define-from-file=env/prod.json

The URLs and publishable keys live in `lib/core/config/supabase_config.dart`
(publishable keys are meant to ship in the app). Never put a secret /
service-role key in the app.
