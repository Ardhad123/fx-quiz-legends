# AdMob — FX Quiz Legends

IDs supplied by the user 2026-11-27 (AdMob account):

- **App ID:** `ca-app-pub-4252845026531841~1254616072`
  (in `android/app/src/main/AndroidManifest.xml` as
  `com.google.android.gms.ads.APPLICATION_ID`)
- **App Open ad unit:** `ca-app-pub-4252845026531841/2275308842`
  (in `lib/core/services/app_open_ad_service.dart` — release builds only)

## How it works
- `google_mobile_ads` package. `AppOpenAdService` initialises the SDK at
  startup (Android/iOS only) and preloads one App Open ad.
- The ad shows when the app returns to the foreground, at most once a
  minute. Ads never block play: if loading/showing fails, the app just
  carries on.
- **Debug builds use Google's official test App Open unit**
  (`ca-app-pub-3940256099942544/3419835294`) so development never generates
  real impressions. Release builds use the real unit above.

## Still needed
- iOS: the App ID also belongs in `ios/Runner/Info.plist` as
  `GADApplicationIdentifier` when the iOS build is wired up.
- A release keystore SHA-1 must be registered in the Firebase project for
  Google Sign-In; unrelated to AdMob, tracked in ONLINE_PLAN.md.

## Rewarded ads (+20 coins)
- **Rewarded ad unit:** `ca-app-pub-4252845026531841/2385834530`
  (supplied by user 2026-11-27). Wired in
  `lib/core/services/rewarded_ad_service.dart`; Shop screen has a
  "Watch an ad, get 20 coins" button.
- Coins are granted ONLY in the SDK's verified `onUserEarnedReward`
  callback (`AppState.grantRewardedAdCoins`) — never on show or dismiss.
- Debug builds use Google's official test rewarded unit
  (`ca-app-pub-3940256099942544/5224354917`); release builds use the real
  unit above.

## Launch crash (27 Nov 2026) — WorkManager auto-init disabled
- Every build with google_mobile_ads 8.0.0 crashed instantly at launch
  (Android "runtime exception" dialog). Removing MobileAdsInitProvider
  alone did NOT fix it; the no-ads bisect build (commit 2606dad) opened
  fine, proving ads were the cause.
- Prime suspect: WorkManagerInitializer (androidx.startup), pulled in
  transitively by google_mobile_ads 8.0.0 — the only new pre-Flutter
  native init. It is disabled in AndroidManifest.xml via
  `tools:node="remove"` on the `androidx.work.impl.WorkManagerInitializer`
  meta-data (MobileAdsInitProvider removal kept as well). Ads are still
  initialised from Dart only, after the first frame.
- If an ads build still crashes, check the merged manifest for other
  auto-init providers and the user's logcat before guessing further.
