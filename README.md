# Kinbo

সবাই মিলে বাজার, এক লিস্টে — a Bangla-first collaborative shopping list and
expense app built with Flutter and Firebase (Spark plan).

## Status

| Phase | What | State |
| --- | --- | --- |
| 1 | Architecture & plan | done |
| 2 | Design system & mockups | done |
| 3 | Firebase setup, rules, CI | done (rules must be published once, see below) |
| 4 | Sign-in: email, Google, reset, logout, delete account | in this version |
| 5 | Lists & items, quick add (Bangla), offline | in this version |
| 6 | Invites, roles, members | next |
| 7 | Budgets, history, charts | next (monthly totals already work) |
| 8–11 | Voice, barcode, smart suggestions, PDF, notifications, polish | later |

## How the APK is built

There is no `android/` folder in the repo. On every push to `main`, GitHub
Actions (`.github/workflows/android.yml`):

1. runs `flutter create` to generate `android/` for the current Flutter stable,
2. applies Kinbo's settings with `tool/configure_android.py`
   (package `com.kinbo.app`, minSdk 23, Firebase plugin, release signing),
3. runs `flutter analyze` and `flutter test`,
4. builds a release APK and uploads it as a workflow artifact.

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
  `firebase deploy --only firestore`).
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
