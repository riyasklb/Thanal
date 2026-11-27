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
flutter test
```

## Structure

Built for **Gandhibhavan International Trust** (Pathanapuram) — a multi-home care
institution: children, elders, palliative/bedridden, special needs, de-addiction, women.

```
lib/
  main.dart · app.dart          edge-to-edge, theme, AppScope, text-scale clamp
  core/                         theme tokens, formatters, reusable widgets, FloatingNavBar
  data/
    models.dart                 CareType · CareHome · Resident · AttentionItem · ScheduleEvent …
    care_repository.dart        sample data (fictional residents) — swap for Supabase later
  state/app_scope.dart          selected care home (null = all homes), shared by tabs
  features/
    shell/                      Today · Residents · [+] · Schedule · More
    home/                       Today: header + home switcher, hero, census, Needs attention,
                                quick actions, Our homes, today's agenda, recent activity
    residents/                  directory (search, care-type chips, grouped by home) and
                                profile (snapshot, medicines, vitals, care plan, legal, contacts)
    shared/                     home picker sheet, quick-capture sheet
    more/                       all modules grouped: Care · People · Operations · Funds · Insights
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
