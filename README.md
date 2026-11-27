# Thanal — Hope Foundation (mobile)

Premium, mobile-first charity & humanitarian care app. **Phase 1: Home screen only.**

## First run

The Dart code is complete; generate the native Android/iOS shells once
(this keeps the existing `lib/`, `pubspec.yaml` and `test/` untouched):

```bash
cd ~/Developer/Thanal
flutter create --org com.hopefoundation --project-name thanal --platforms=ios,android .
flutter pub get
flutter run            # pick an iPhone simulator or Android device
```

## Structure

Built for one house: **Gandhibhavan**, Pathanapuram — residents of all care types
(children, elders, palliative, special needs, recovery, women) under one roof.

```
lib/
  main.dart · app.dart          edge-to-edge, theme, AppScope, text-scale clamp
  core/                         theme tokens, formatters, reusable widgets, FloatingNavBar
  data/                         models, admission draft, CareRepository (fictional sample data)
  state/app_scope.dart          resident register + admission draft
  features/
    shell/                      Home · Residents · [+] · Schedule · More
    home/                       Home: greeting, Today card, Needs your attention,
                                Quick actions, Coming up today, Recent updates
    residents/                  directory (search, care-type groups) + profile
    admission/                  5-step admission wizard + success
    medication/                 medicine round checklist
    shared/                     quick-capture sheet
    more/                       all other modules, grouped
```

## Design notes

- **Palette** per brief. `#858B84` fails WCAG AA for text on ivory (3.2:1), so it is
  used for icons/hairlines only; readable secondary text uses `#656B64` (5.1:1).
  Small gold text uses `goldDeep #8A6D35` (4.5:1).
- **Fonts**: Manrope (headings), Inter (body) via `google_fonts` (fetched at runtime).
  For production/offline, bundle the TTFs under `assets/google_fonts/`.
- **Privacy**: children appear as first name + initial (tap “Identity protected” on the
  profile to reveal); phone numbers show last 4 digits only; avatars are initials.
- **Hero image** is a vector illustration (`HeroArtPainter`). To use a consented
  photograph: `HeroSection(image: AssetImage('assets/images/hero.jpg'))`.
- **Motion**: press-scale + haptics, staggered reveal, shimmer skeletons, count-up stats,
  snapping carousel — all respect the OS “reduce motion” setting.
- Touch targets ≥ 44 pt; safe areas respected (notch/Dynamic Island scrim, home indicator).
