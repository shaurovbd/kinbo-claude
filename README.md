# Kinbo

সবাই মিলে বাজার, এক লিস্টে — a Bangla-first collaborative shopping list and
expense app built with Flutter and Firebase (Spark plan).

## Status

| Phase | What | State |
| --- | --- | --- |
| 1 | Architecture & plan | done |
| 2 | Design system & mockups | done |
| 3 | Firebase setup, rules, CI | done |
| 4 | Sign-in: email, Google, reset, logout, delete account | done |
| 5 | Lists & items, quick add (Bangla), offline | done |
| 6 | Invites (revocable codes), roles, members, activity feed | done |
| 7 | Budgets, history, charts | done |
| 8 | Voice input (Bangla), barcode scanning, shared catalog | done |
| 9 | On-device smart suggestions | done |
| — | Code review fixes (rules tests, issues 1–9, smaller fixes) | on branch `fix/step2`, not merged |
| 10–11 | PDF export, notifications, polish | later |

Security rules are tested on the Firestore emulator in CI
(`test/rules`, workflow *Firestore rules tests*). Rules are published by hand
in the Firebase console after backing up the live rules.

## How the APK is built

There is no `android/` folder in the repo. On every push to `main`, GitHub
Actions (`.github/workflows/android.yml`):

1. runs `flutter create` to generate `android/` with the pinned Flutter
   version (see the workflow; `pubspec.lock` pins the packages),
2. applies Kinbo's settings with `tool/configure_android.py`
   (package `com.kinbo.app`, minSdk 23, Firebase plugin, release signing),
3. runs `flutter analyze` and `flutter test`,
4. builds a release APK and uploads it as a workflow artifact. Its
   versionCode is 100 + the run number, so every build installs as an update.

Download it from the **Actions** tab → latest run → **Artifacts**.

### Repository secrets (Settings › Secrets and variables › Actions)

| Name | Value |
| --- | --- |
| `GOOGLE_SERVICES_JSON` | the full text of `google-services.json` from Firebase |
| `KEYSTORE_BASE64` | the signing key, base64 encoded |
| `KEYSTORE_PASSWORD` | the signing key password |
| `KEY_ALIAS` | `kinbo` |

Without the signing secrets the APK is signed with a throwaway debug key:
Google sign-in will not work and updates will not install over the old app.

## Firebase (one-time)

* Project `kinbo-1ac5d`, Spark plan. Android app `com.kinbo.app`.
* Authentication: Email/Password and Google enabled.
* Add the signing key's SHA-1 and SHA-256 under Project settings › Your apps,
  then download a fresh `google-services.json` and update the secret.
* Firestore (asia-south1): publish `firestore.rules` (Firestore › Rules) and
  create the indexes in `firestore.indexes.json` (Firestore › Indexes, or
  `firebase deploy --only firestore:indexes`). Create new indexes *before*
  installing an APK that needs them.
* Optional: TTL policy on `activities.expireAt` (collection group) to remove
  old activity after 90 days.

## Code layout

```
lib/
  core/        theme, Bangla/English strings, formatters, shared widgets
  firebase/    Firebase providers and collection names
  routing/     GoRouter with bottom navigation (5 tabs)
  features/
    authentication/  data · domain · presentation
    shopping_lists/  data · domain · presentation (lists, items, quick add)
    dashboard/       home
    collaboration/   activity feed
    insights/        monthly spending
    profile/         settings, logout, delete account
```

State: Riverpod. Navigation: GoRouter. Offline: Firestore's own cache.
All multi-document changes are single `WriteBatch`es checked by
`firestore.rules` (no Cloud Functions on Spark).

Fonts: Noto Sans Bengali (SIL Open Font License, `assets/fonts/OFL.txt`).
