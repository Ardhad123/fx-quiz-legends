# AdMob — FX Quiz Legends

IDs supplied by the user 2026-11-27 (AdMob account):

- **App ID:** `ca-app-pub-4252845026531841~3092325828`
  (in `android/app/src/main/AndroidManifest.xml` as
  `com.google.android.gms.ads.APPLICATION_ID`)
  — **changed in v0.4.0** (2026-11-28); the old App ID
  `ca-app-pub-4252845026531841~1254616072` must not be used any more.
- **App Open ad unit:** `ca-app-pub-4252845026531841/2340536846`
  (in `lib/core/services/app_open_ad_service.dart` — release builds only)
  — **changed in v0.4.0** (2026-11-28); the old unit
  `ca-app-pub-4252845026531841/2275308842` must not be used any more.

## How it works
- `google_mobile_ads` package. `AppOpenAdService` initialises the SDK at
  startup (Android/iOS only) and preloads one App Open ad.
- The ad shows when the app returns to the foreground, at most once a
  minute. **It also shows on first launch:** `initialize` is called with
  `showOnFirstLoad: true`, so the first loaded ad is shown immediately
  over the welcome screen, before sign-in. That first-launch show is
  exempt from the 1-minute cooldown only because no ad has been shown
  yet that launch (`_lastShownAt` is still null); the cooldown still
  applies to every later resume show.
- Ads never block play: if loading/showing fails, the app just
  carries on.
- **Debug builds use Google's official test App Open unit**
  (`ca-app-pub-3940256099942544/3419835294`) so development never generates
  real impressions. Release builds use the real unit above.

## Banner ads (Home screen)
- `lib/core/widgets/banner_ad_widget.dart`, placed at the bottom of
  `HomeScreen`'s scroll content, above the version footer. Anchored
  adaptive size for the current orientation.
- **Debug unit:** Google's official test banner
  `ca-app-pub-3940256099942544/6300978111`.
- **⚠️ Release unit: THE SAME Google test banner unit for now.**
  No real banner unit ID was ever supplied by the user — only App Open
  (`.../2340536846`) and Rewarded (`.../8255208503`) units exist. The
  release constant in `banner_ad_widget.dart` is named
  `_releaseUnitId` and is deliberately set to the test unit, with a
  comment stating it MUST be replaced with the real banner unit ID from
  the AdMob account. Until that happens the Home banner serves test ads
  and earns no revenue.
- A banner that fails to load renders nothing (`SizedBox.shrink`) — no
  gap, no crash. The widget initialises the Mobile Ads SDK itself if
  needed (idempotent), still after the first frame, never during launch.

## Still needed
- **Real banner unit ID** from the AdMob account — create a banner ad
  unit, then replace `_releaseUnitId` in
  `lib/core/widgets/banner_ad_widget.dart` (currently the Google test
  unit; see "Banner ads" above).
- iOS: the App ID also belongs in `ios/Runner/Info.plist` as
  `GADApplicationIdentifier` when the iOS build is wired up.
- A release keystore SHA-1 must be registered in the Firebase project for
  Google Sign-In; unrelated to AdMob, tracked in ONLINE_PLAN.md.

## Rewarded ads (+20 coins)
- **Rewarded ad unit:** `ca-app-pub-4252845026531841/8255208503`
  (supplied by user 2026-11-27, replaced in v0.4.0 2026-11-28; the old unit
  `ca-app-pub-4252845026531841/2385834530` must not be used any more). Wired in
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
  `tools:node="remove"` on the `androidx.work.WorkManagerInitializer`
  meta-data (the public class — NOT
  `androidx.work.impl.WorkManagerInitializer`, which matches nothing;
  MobileAdsInitProvider removal kept as well). Ads are still
  initialised from Dart only, after the first frame.
- If an ads build still crashes, check the merged manifest for other
  auto-init providers and the user's logcat before guessing further.
