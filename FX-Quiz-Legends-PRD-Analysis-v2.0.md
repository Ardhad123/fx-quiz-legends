# FX Quiz — Legends — Complete PRD Analysis v2.0
Date: 27 November 2026 | PRD: v2.0, 27 Nov 2026 | Status: ANALYSIS ONLY — no code, no build, no implementation started

> Scope note: On 25 Nov 2026 you set Saaya Diaries-only scope. This analysis is done only because you explicitly asked for it now, in this message, for FX Quiz - Legends. Nothing here starts implementation, and it does not change the Saaya every-3-days automation.

## 0. Verdict in 30 seconds

- **Product:** Premium cross-platform multiplayer quiz + learning ecosystem. Not a simple quiz app. 13 game modes, ranked play, 5v5, tournaments, clubs, cosmetics, XP/coins, Premium, AI coach, admin dashboard, 50,000-question target.
- **Stack — LOCKED:** Flutter + Dart, one shared codebase. Firebase backend. Android, iOS, Windows, macOS, Linux. Web is *not* a launch requirement.
- **AI Studio clarification — critical:** Selecting Android in Google AI Studio does **not** make this a Kotlin / Jetpack Compose app. AI Studio has no Flutter option in its framework dropdown, so Android was a compulsory configuration choice only. Anything AI Studio generates in that mode is Kotlin/Android-only and **must not** be presented as the Flutter app. The canonical app lives in a Flutter repo, not in AI Studio.
- **Can this environment generate/maintain Flutter?** Yes for authoring/organising — no for compiling/running here today. Checked 27 Nov 2026: `flutter` and `dart` are **not installed** in this VM. Node, npm and git are present. I can write, structure, review and maintain the complete Flutter project as files + Git, but I cannot `flutter run / build / test` here until the Flutter SDK is installed, and I cannot build iOS at all without macOS + Xcode. That is a tooling gap, not a Flutter gap.
- **Realistic path:** Flutter repo on GitHub (canonical) → edit from phone via GitHub / Codespaces / cloud IDE → builds via Codemagic or GitHub Actions (macOS runners for iOS) → Firebase for backend → TestFlight / Play Internal for testing. AI Studio is at most a disposable UI sketch tool, never the source of truth.
- **Biggest risks:** 50k validated questions (source does not match the PRD categories 1:1), server-authoritative multiplayer + anti-cheat, 5-platform payments, iOS release without a Mac, and phone-only development. All are solvable, none by cutting PRD features.
- **No placeholders, ever:** PRD §3 is absolute. Every shipped screen/control must work against a real backend or a designed empty state. No fake stats, no dummy buttons, no lorem ipsum.

---

## 1. Understanding of the complete product

### What it is
A premium, metallic crimson-red + black, cross-platform quiz game where players learn, level up forever, collect cosmetics, compete ranked, play with friends in rooms, join clubs and tournaments, and return daily for challenges, missions and events.

### Who it is for
Casual learners, competitive quiz players, friend groups, clubs/guilds, and completionists/collectors. Age-appropriate safeguards are required throughout — this is not an adults-only product.

### Core loop
Play 10-question level (10s/question) → earn verified XP + coins → level up / unlock milestone → improve category mastery → play ranked / friends / tournaments → earn cosmetics / titles → return for Daily Challenge, missions, events.

### What makes it different from a basic quiz app
- Unlimited levels, increasing XP curve, Prestige, Category Mastery, Career Timeline.
- Server-verified scores — client never decides competitive outcomes.
- 13 modes, not 1: Classic, Blitz, Endless, Survival, Daily Challenge, Learn, Boss Battle, Team Battle 5v5, Confidence Challenge, Mystery Challenge, Ranked Arena, Private/Custom rooms, Tournaments/Championships.
- Social layer: FX UID identity, friends, clubs, activity feed, shareable FX ID Card, optional (safety-reviewed) messaging.
- Live-ops layer: seasons, events, shop rotation, Hall of Fame, Global Challenges.
- Learning layer: explanations, bookmarks, Smart Revision, AI Coach — all *outside* competitive answer windows.
- Monetisation that must not buy wins: coins for cosmetics only, Premium for cosmetics/convenience only, ads optional and never in a match.

### Non-negotiables from the PRD
1. Flutter + Dart only. No Kotlin-only substitute.
2. All 5 platforms. Web later, only if parity + payments allow.
3. 50,000 validated questions, 10 categories, monthly versioned updates with rollback.
4. Permanent, never-reused FX UID. Searchable by UID.
5. XP ≠ coins. XP cannot be bought. Coins cannot be cashed out, wagered, or transferred for real money. No loot boxes, no pay-to-win.
6. Server-authoritative scoring, timers, rewards, matchmaking, tournaments.
7. Privacy, accessibility, anti-cheat, admin audit trail.
8. Nothing ships as "complete" until backend + validation + error states + tests work.

### What the PRD does NOT claim
- It does not claim OpenTriviaQA already has 5,000 valid questions per category. It explicitly says: check first, do not assume.
- It does not promise fixed economy numbers — coin values, XP formula `ceil(100 * L^1.35)`, rank thresholds, milestone rewards are provisional and must be tuned via Remote Config + playtesting.
- It does not promise absolute unmodifiability — §18 says that is impossible. Defence in depth + fail-closed server checks instead.
- It does not guarantee store approvals, ad revenue, or third-party service availability.

---

## 2. Recommended system architecture

### High-level diagram (logical)
```
Flutter App (1 codebase, 5 platforms)
  ├─ Presentation: screens, widgets, design system, navigation, accessibility
  ├─ Application: Riverpod/Bloc state, use-cases, game session controllers
  ├─ Domain: pure Dart models, XP/coin rules, scoring rules, validation
  ├─ Data: Firestore repos, Drift/SQLite local DB, Remote Config, secure storage
  └─ Platform services: billing, ads, notifications, integrity, sharing, deep links

Firebase (Google Cloud)
  ├─ Auth, Firestore, Cloud Functions (Gen 2, TypeScript), FCM, Remote Config
  ├─ Cloud Storage (question packs, avatars, thumbnails), Crashlytics, Analytics
  ├─ App Check, Play Integrity / App Attest, Secret Manager
  └─ BigQuery (export, analytics) — later / optional

Trusted server layer (Cloud Functions + Firestore rules)
  ├─ Authoritative match engine, scoring, rewards ledger, matchmaking queue
  ├─ Tournaments, leaderboards (aggregated), economy, entitlements
  └─ Admin API, question pipeline, AI gateway

Admin Dashboard (separate Flutter Web app OR Next.js — decision in §13)
  └─ Talks only to Cloud Functions + Firestore via admin custom claims, never direct client writes to sensitive collections

External (verified, not embedded in client)
  ├─ OpenTriviaQA + Open Trivia DB (supplemental sources, CC BY-SA 4.0)
  ├─ Gemini / Vertex AI (via Cloud Functions only, never with key in app)
  ├─ Google Play Billing / StoreKit / desktop payment provider
  └─ AdMob
```

### Architectural principles
- **Clean Architecture + feature-first:** `lib/features/<feature>/{data,domain,presentation}`. Shared `core/` for theme, routing, errors, logging.
- **Server-authoritative for anything competitive:** client proposes, server disposes. Client is untrusted for scores, XP, coins, rank, rewards.
- **Offline-first for solo play, online-required for competitive play:** local Drift cache for questions + solo progress queue; sync on reconnect with idempotency keys.
- **Config-driven, not hard-coded:** Remote Config for XP curve, coin values, timers, feature flags, maintenance mode, event calendar.
- **Environments:** `dev / staging / prod` — separate Firebase projects, separate bundle IDs, separate signing. Never test economy changes in prod.
- **Schema versioning everywhere:** Firestore docs carry `schemaVersion`, question packs carry `packVersion`, migrations are explicit.

---

## 3. Flutter project architecture

### Recommended stack (all Flutter/Dart, no Kotlin business logic)
- **State:** Riverpod (recommended) — testable, compile-safe, good for async + offline. Alternative: Bloc if team prefers events. Do not mix both.
- **Routing:** go_router — deep links for room codes, invites, FX ID Card sharing, tournament links.
- **Local DB:** Drift (SQLite) — typed, migratable, good for 50k-question cache. sqflite is acceptable but Drift is safer at this scale.
- **Networking / Firebase:** `firebase_core, firebase_auth, cloud_firestore, firebase_storage, firebase_messaging, firebase_remote_config, firebase_crashlytics, firebase_analytics, firebase_app_check, cloud_functions`.
- **Secure storage:** `flutter_secure_storage`.
- **Billing:** `in_app_purchase` (+ `in_app_purchase_storekit` / Play Billing via plugin) — verify entitlement server-side, never trust client receipt alone.
- **Ads:** `google_mobile_ads` — rewarded + interstitial only, never in-match.
- **Realtime multiplayer:** Firestore listeners + Cloud Functions for state transitions; for 5v5 / low-latency, evaluate a dedicated realtime layer in Phase 3 (see §9) — Firestore alone is *not* ideal for 10-player sub-second sync.
- **Other:** `freezed + json_serializable` for models, `flutter_lints`, `go_router`, `cached_network_image`, `share_plus`, `qr_flutter`, `flutter_local_notifications` (local reminders only; FCM for remote).

### Folder structure (canonical repo)
```
fx_quiz_legends/
  apps/fx_quiz/                 # the Flutter app
    lib/
      main.dart  app.dart  bootstrap.dart
      core/  theme/  routing/  errors/  utils/  widgets/  l10n/
      features/
        auth/  profile/  home/  play/  modes/  ranked/  rooms/
        friends/  clubs/  shop/  progression/  learn/  ai_coach/
        tournaments/  events/  settings/  admin_link/
      data/  domain/  services/
    test/  integration_test/  test_driver/
    android/ ios/ windows/ macos/ linux/  # platform shells only, no game logic
    assets/  fonts/  l10n/  analysis_options.yaml  pubspec.yaml
  packages/
    fx_design_system/  fx_domain/  fx_question_pack/
  functions/                    # Cloud Functions (TypeScript)
  firestore.rules  storage.rules  firebase.json
  admin/                        # Admin dashboard (separate app)
  tools/question-pipeline/      # ingestion, validation, packaging
  docs/  .github/workflows/  codemagic.yaml
```

### Design system — metallic crimson + black
- Tokens only, no hard-coded colours in screens: `crimsonPrimary #C8102E-ish (tune), crimsonDeep, metallicGold/highlight, nearBlack #0A0A0C, surface #141416, borderMetallic`.
- Background-only flowing metallic lustre animation. **Never** inside cards, buttons, question containers or dialogs — PRD §2/§3. Implement as a single background layer (`CustomPainter` / shader, `RepaintBoundary`, respects `prefers-reduced-motion`).
- Typography: one display font + one body font, licensed for commercial use, with scalable text (`MediaQuery.textScaler`), min contrast AA.
- Components: `FXButton, FXCard, FXAvatar, FXRankBadge, FXTimerRing, FXQuestionCard, FXEmptyState, FXErrorState, FXLoadingState` — every state designed, not just happy path.

### Platform shells
Android/iOS/Windows/macOS/Linux folders contain only: app icon, splash, signing, permissions, deep-link schemes, billing/ads/integrity wiring. **Zero game logic in Kotlin/Swift/C++.** If AI Studio generates Kotlin logic, it is discarded, not merged.

---

## 4. Database design and data models

### Firestore — main collections (server-written for sensitive fields)
| Collection | Purpose | Key fields |
|---|---|---|
| `users/{uid}` | Profile, identity | `fxUid` (unique, indexed, never reused), `username, displayName, avatarId, frameId, titleId, level, lifetimeXp, seasonalXp, coins, rank, rating, privacy, createdAt, lastSeen, schemaVersion, deletedAt?` |
| `users/{uid}/inventory/*` | Owned cosmetics | `itemId, type, acquiredAt, source (earned/purchased/event), owned:true` |
| `users/{uid}/achievements/*` | Achievements/trophies | `achievementId, unlockedAt, progress` |
| `users/{uid}/stats/*` | Per-category + lifetime stats | `matches, wins, losses, accuracy, bestScore, bestStreak, masteryLevel, masteryXp` |
| `users/{uid}/matches/*` | Match history (verified) | `matchId, mode, result, score, xpEarned, coinsEarned, startedAt, endedAt` |
| `friends/{uid}/...` + `friendRequests/{id}` | Friends graph | `fromUid, toUid, status, createdAt`; block list separate |
| `rooms/{roomId}` | Private/custom rooms | `code (6-char, hashed index), hostUid, players[], status, config, expiresAt` |
| `matches/{matchId}` | Authoritative match state | `mode, players, questions[], answers (server), scores, timers, status, version` |
| `leaderboards/{scope}` | Aggregated, server-written | `seasonId, category, entries[] (top N, denormalised), updatedAt` — never client-written |
| `tournaments/{id}` + `brackets/{id}` | Tournaments | `format 16/32/64, rounds, participants, results, status` |
| `clubs/{id}` | Clubs/guilds | `name, members[], missions, leaderboardRef, privacy` |
| `events/{id}` | Seasons / live events | `type, startAt, endAt, rewards, config` |
| `shop/{rotationId}` | Daily shop | `items[], prices, startsAt, endsAt` |
| `economy/ledger/{txnId}` | **Append-only ledger** | `uid, type (xp/coin), delta, reason, matchId?, idempotencyKey, createdAt, serverValidated:true` — the source of truth for balances |
| `questions_meta/{questionId}` | Question metadata (not full text for competitive pools) | `category, difficulty, version, status, reportCount, source, license` |
| `question_reports/{id}` | User reports | `questionId, reason, reporterUid, status, reviewedBy` |
| `question_packs/{version}` | Monthly pack metadata | `version, checksum, url, size, questionCount, categories, publishedAt, status` |
| `admin/audit/{logId}` | Admin audit trail | `adminUid, action, target, before/after, timestamp` |
| `notifications/{uid}/...` | Notification prefs + inbox | `categories, quietHours, optOuts` |
| `entitlements/{uid}` | Premium / purchases (server-verified) | `productId, platform, expiresAt, status, verifiedBy` |

### Local Drift (SQLite) — on device
- `questions` (id, text, options JSON, correctIndex, category, subcategory, difficulty, explanation, language, source, license, packVersion, hash, lastSeenAt)
- `question_packs` (version, checksum, installedAt, status)
- `offline_progress` (queued solo results with idempotencyKey, syncStatus)
- `bookmarks`, `revision_queue`, `preferences`, `cached_profile`
- **Rule:** never delete last valid pack before new pack is downloaded + checksum-verified + activated. Rollback = reactivate previous version.

### Core Dart models (domain, pure)
`Player, FxUid, Profile, AvatarItem, Cosmetic, Match, MatchPlayer, Question, QuestionPack, LeaderboardEntry, Tournament, Club, Friend, Reward, Transaction, Mission, Achievement, Season, ShopItem, Entitlement`
- All models: `freezed`, `schemaVersion`, `fromJson/toJson`, validation in constructor/factory, no UI imports in domain.

### Data rules
- Firestore Security Rules: deny-by-default; users can read own data + public profiles per privacy; **no client writes** to `economy/ledger, matches (scores), leaderboards, entitlements, users.{level,xp,coins,rank}` — only Cloud Functions (via Admin SDK / custom claims).
- Indexes: `fxUid` unique lookup, `rooms.code`, leaderboards by season+category+score, friends by status.
- Retention/deletion: on account deletion, anonymise or delete per policy, **never reuse FX UID** — keep a tombstone `deletedFxUids/{fxUid}` with no PII.

---

## 5. Complete screen and navigation structure

### Navigation model
Bottom nav (mobile) / side rail (desktop) + go_router deep links. Five primary tabs: Home, Play, Ranked, Friends, Profile. Everything else is a pushed route.

### Screen map — all routes must exist and work, or show a designed empty state
**Auth & onboarding:** Splash / Bootstrap → Sign-in (email, Google, Apple where available) → Register → Verify / Recover password → Onboarding (username, avatar pick, privacy) → FX UID issued screen.
**Home:** Home Dashboard (Daily Challenge card, missions, events, streak, news/announcements) → Event Detail → Announcement Detail → Daily Challenge → Missions list.
**Play:** Play Hub (all modes) → Category Select → Difficulty Select → Classic Level (10 Q) → Blitz → Endless → Survival → Learn Mode → Boss Battle → Confidence Challenge → Mystery Challenge → Question screen (shared, with timer ring, explanations) → Results screen → Match History → Match Detail / Replay (Phase 4).
**Ranked:** Ranked Arena Hub → Rank Queue → Rank Match → Rank Results → Rank Tiers (Bronze→Legend) → Leaderboards (Global / Category / Seasonal / Club / Tournament) → Hall of Fame → Season Detail.
**Rooms & multiplayer:** Create Room → Room Lobby (players, ready, config) → Join by Code → Invite (share link / QR) → Room Match → Rematch → Spectator View → Room History → Team Battle 5v5 Lobby.
**Tournaments:** Tournament Hub → Tournament Detail → Bracket View (16/32/64) → Championship Countdown → Live Quiz Event → Scheduled Global Challenge.
**Friends & social:** Friends List → Search by FX UID → Friend Requests (sent/received) → Friend Profile / Compare → Friend Group Rooms → Clubs List → Club Detail → Club Leaderboard → Club Missions → Activity Feed → FX ID Card (shareable) → Share Result Card.
**Progression:** Profile → Level / XP Detail → Prestige → Category Mastery (per category) → Personal Records → Career Timeline → Achievements / Trophy Vault → Showcase Slots editor.
**Shop & cosmetics:** Shop (Daily Rotation) → Cosmetic Detail → Inventory / Collection Book → Avatar / Frame / Nameplate / Title pickers → Purchase History → Wishlist.
**Economy & Premium:** Coins / Rewards Hub → Daily Login Reward → Premium Hub (FX Legends Premium) → Subscription Manage / Restore → Purchase confirmation / error states.
**Learn & AI:** Learn Mode → Bookmarks → Smart Revision → Weak Topics → AI Quiz Coach (chat, outside matches) → Practice Generator → Learning Insights → Explanation Translation view.
**Settings & account:** Settings → Profile Edit → Privacy Controls → Notification Preferences (per-category + quiet hours) → Accessibility Profiles (text size, contrast, reduced motion, screen reader) → Language → Account: Cloud Save, Data Export, Session/Device Management, Delete Account (with confirmation + grace) → Help / Support → Legal: Privacy Policy, Terms, Licences & Attribution (OpenTriviaQA CC BY-SA 4.0), Credits.
**Admin (separate app, not in player app):** Admin Login (MFA) → Dashboard → Players → Reports / Moderation → Questions (add/edit/validate) → Datasets / Monthly Publish + Rollback → Tournaments / Events → Leaderboard Integrity / Anti-cheat Alerts → Announcements / Feature Flags / Maintenance → Analytics / Monetisation → Audit Log.

### Navigation rules
- Every route has loading / empty / offline / error / permission-denied states.
- Deep links: `fxquiz://room/<code>`, `fxquiz://player/<fxUid>`, `fxquiz://tournament/<id>`, `fxquiz://invite/<code>`.
- Back behaviour, focus order, and screen-reader labels tested on phone + desktop.

---

## 6. Firebase backend architecture

### Projects & environments
- 3 Firebase projects: `fx-quiz-dev`, `fx-quiz-staging`, `fx-quiz-prod`. Same structure, different data. `flutterfire configure` per flavour (`--flavor dev/staging/prod`).
- Services: Auth, Firestore, Functions Gen 2, Storage, FCM, Remote Config, App Check, Crashlytics, Analytics, Performance Monitoring (opt-in, privacy-minimised).

### Why Firebase fits — and where it does not
- Fits: auth, profiles, friends, leaderboards (aggregated), events, Remote Config, notifications, storage for packs/avatars.
- Does **not** fit alone for: sub-second 10-player realtime sync (needs a realtime layer / careful Firestore design + Functions), heavy question-pack processing (needs Cloud Run / pipeline), or complex bracket transactions at scale (needs Functions transactions + idempotency).
- No server secrets in the app. All Gemini / payment verification / signing keys live in Secret Manager, accessed only by Functions.

### Security Rules + App Check
- Firestore/Storage rules deny-by-default, tested with the Firebase Emulator Suite.
- App Check enforced for Functions + Firestore in prod (Play Integrity on Android, App Attest/DeviceCheck on iOS, reCAPTCHA / custom on desktop where supported — desktop App Check is limited, so desktop gets stricter server risk checks, not a false promise of device attestation).
- Remote Config: fetch interval, defaults in-app, kill-switches for modes/payments/AI.

### Storage layout
- `question-packs/v{n}/pack.db` (+ `.sha256`, `manifest.json`)
- `avatars/{id}.png`, `frames/`, `banners/` (admin-uploaded only)
- `users/{uid}/avatar-uploads/` (size/type validated by Functions, never trusted client-side)
- `exports/{uid}/...` (data export, time-limited signed URLs)

---

## 7. Required Cloud Functions and APIs

All in TypeScript, Functions Gen 2, with idempotency keys, rate limits, structured logging, and App Check where applicable. **No competitive logic in the client.**

| Function | Trigger | What it does (authoritative) |
|---|---|---|
| `createPlayerProfile` | Auth onCreate | Issues permanent FX UID (collision-checked), creates `users/{uid}`, default avatar, welcome rewards (ledger) |
| `searchPlayerByFxUid` | Callable | UID lookup respecting privacy; rate-limited |
| `submitSoloResult` | Callable | Validates question IDs, timing, pack version; calculates XP/coins via ledger; updates stats/mastery; returns verified result |
| `claimDailyLogin` / `claimMission` / `claimMilestone` | Callable | Idempotent claim, duplicate/replay protection, clock checks |
| `createRoom` / `joinRoom` / `leaveRoom` / `startMatch` | Callable | 6-char code (secure random, hashed), lobby state, host transfer, expiry |
| `submitMatchAnswer` | Callable | Server timer validation, duplicate-submission guard, scoring |
| `finishMatch` / `forfeitMatch` | Callable / scheduled | Final scores, XP/coins, rank delta, leaderboard update, match history |
| `enqueueRanked` / `cancelQueue` | Callable | Skill-based matchmaking queue (see §9) |
| `getLeaderboard` | Callable | Reads server-aggregated boards; no client aggregation |
| `createTournament` / `advanceBracket` | Callable (admin) / scheduled | Bracket generation, progression, forfeit/tie rules |
| `purchaseVerified` | Play/Apple webhook + callable | Verifies receipt with store, writes `entitlements`, grants Premium, ledger entry |
| `restorePurchases` | Callable | Re-validates with store, syncs entitlement cross-platform |
| `grantRewardedAd` | Callable (AdMob SSV) | Verifies server-side callback before granting 20 coins (provisional) |
| `publishQuestionPack` | Scheduled / admin callable | Validates pack, checksum, publishes metadata, notifies clients |
| `ingestQuestions` | Cloud Run / scheduled | Pipeline entry (see §10) |
| `aiCoach` / `aiPracticeGenerate` / `aiExplain` / `aiTranslateExplanation` | Callable | Gemini via Vertex AI, content filters, no PII, rate-limited, never during a match |
| `aiQuestionQualityCheck` | Callable (admin) | Duplicate/ambiguity/outdated detection, suggestions only — human approval required |
| `moderateUsername` / `reportUser` / `blockUser` | Callable | Profanity/impersonation checks, report intake, audit |
| `sendNotification` | Firestore trigger | FCM fan-out per prefs, no sensitive text on lock screen |
| `exportUserData` / `deleteUserAccount` | Callable | GDPR-style export (signed URL) / anonymised deletion, FX UID tombstone |
| `adminAudit` (helper) | All admin functions | Writes `admin/audit` for every sensitive admin action |
| `dailyReset` / `weeklyReset` / `seasonRollover` | Scheduled | Missions, shop rotation, Daily Challenge, season reset/recalibration |
| `healthCheck` / `integrityCheck` | Scheduled / callable | Pack checksums, ledger consistency, leaderboard integrity alerts |

### API contracts
- All callables: `{ data, idempotencyKey, clientVersion, packVersion }` in; `{ ok, data | error{code,message} }` out. Versioned (`v1/` prefix). Errors are user-safe, never leak internals.
- Webhooks: Play RTDN + App Store Server Notifications — verify signatures, store raw event, idempotent handling.

---

## 8. Authentication and account management architecture

### Sign-in methods (per platform, store-compliant)
- Email + password (with recovery), Google Sign-In, Apple Sign-In (required on iOS where other social login is offered).
- Anonymous / guest play: **solo offline only, no competitive, no FX UID permanence until upgraded** — must be explicit in UX, with upgrade path that preserves local progress.
- MFA for admin only (player MFA optional later, not a launch blocker unless policy requires it).

### Identity
- Firebase Auth `uid` (internal) ≠ FX UID (public, permanent). FX UID format: e.g. `FX-XXXXXX` (define once, human-readable, no ambiguous chars like 0/O, 1/I). Issued once by `createPlayerProfile`, never changed, never reused after deletion.
- Username: unique, moderated, 3–20 chars, no impersonation (`admin`, `FX`, `support` reserved), change allowed with cooldown + history.

### Sessions & devices
- Firebase Auth sessions + refresh; device list (`devices/{deviceId}`: platform, model, lastSeen, trusted?) — user can revoke a device, which revokes refresh tokens.
- Cloud save: profile + inventory + stats in Firestore; local cache is a copy, server is truth.
- Recovery: email reset + (where available) account recovery via verified email; no password in chat/support, no support-agent password resets.

### Privacy, export, deletion
- Privacy settings: profile visibility (public/friends/private), presence (online indicator), activity feed, showcase visibility.
- Export: `exportUserData` → JSON (profile, stats, matches, purchases, inventory) via signed URL, emailed/secure link, expires in 7 days.
- Deletion: in-app flow → confirmation → 30-day grace (recoverable) → anonymisation → FX UID tombstoned, username released only after grace + audit. Complies with Play/App Store deletion requirements (in-app deletion link required).

### Child / teen safety
- Age gate at registration (date of birth, region-aware). Under-age accounts: stricter defaults (private profile, no DM, no public activity, age-appropriate ads, no direct messaging). No precise location, no personal contact exposure.

---

## 9. Multiplayer and matchmaking architecture

### Private rooms
- Create → secure random 6-char alphanumeric code (CSPRNG, exclude ambiguous chars) → Firestore `rooms/{id}` with `codeHash`, TTL (e.g. 24h or until match ends), host, config (2–10 players, 10/20/30 Q, 5/10/15s timers, category, difficulty, private/public, spectators).
- Join: by code, share link (`https://fxquiz.app/r/<code>`), or QR. Rate-limit code guesses (e.g. 5/min/IP+uid, exponential backoff, CAPTCHA/App Check on abuse).
- Lobby: realtime listeners, ready states, host controls, host transfer on disconnect (oldest ready player), reconnect window (e.g. 60s), rematch, Best of 3/5.
- Room chat: **approved quick reactions + preset messages only at launch**; free text only after safety review (Phase 5). Emoji reactions allowed, rate-limited.

### Match engine (server-authoritative)
- Match is created by Functions, not the client. Functions selects questions from the *versioned* pool for that category/difficulty, shuffles per-player order (same set, different order where fair), and stores correct answers server-side only.
- Client sends `{ matchId, questionId, answerIndex, clientTimestamp }`. Server validates: match is live, question is current, timer has not expired (server clock), no duplicate submission, player is in match.
- Scoring: base points + time bonus (server-calculated from server receive time, not client clock). No client score is trusted.
- Disconnect: reconnect token, rejoin same match, auto-forfeit after timeout (documented in rules), no penalty for first transient disconnect in casual, ranked forfeit rules apply after grace.
- Spectator: delayed feed (e.g. 10–15s), no answers shown until locked, no unreleased questions leaked.

### Matchmaking (ranked + casual)
- Queue in Firestore/Functions: `matchmaking/{queueId}` with `rating, region, mode, queuedAt, uid`. Functions matcher runs every few seconds: skill band widens with wait time, region preference, avoids repeat mismatches, avoids materially different difficulty pools.
- 1v1 first, then Team 5v5 (two teams of five, balanced by average rating), then tournaments.
- Queue timeout + cancellation, clear UX, no hidden queue.
- **Realtime transport decision (Phase 3 gate):** Firestore listeners are fine for lobby + turn-based, but for 10-player live sync with 5–15s timers, evaluate Firebase Realtime Database or a WebSocket service (Cloud Run + Firestore) before committing to Firestore-only. Do not promise sub-second sync on Firestore alone.

### Tournaments & brackets
- 16/32/64 knockout, auto-generated by Functions, seeded by rating, scheduled rounds, forfeit/tie rules documented in-app, history + standings stored server-side, Hall of Fame fed only from verified tournament results.

---

## 10. Question database and monthly update architecture

### Source reality check (verified 27 Nov 2026)
- `uberspot/OpenTriviaQA` exists, CC BY-SA 4.0, ~48,862 records cited by QuizBase, format is plain text (`#Q …` / `^ correct answer`), **not** structured MCQ with category/difficulty/explanation in the PRD's 10 categories. It is a *starting* source, not a ready 50k bank.
- **Implication:** 50,000 is a *target to build to*, not a count the repo already guarantees in the required distribution. You will need: OpenTriviaQA + Open Trivia DB (also CC BY-SA 4.0, ~5k) + responsibly licensed / originally authored supplements, plus human/AI-assisted validation, to reach 5,000/category across Science, Sports, History, Politics, Horror & Mystery, Geography, Technology, Entertainment, General Knowledge, Brain & Logic.
- Horror & Mystery, Politics, Brain & Logic will be thinnest from those sources — plan original authoring + curation for those first.
- **Licence duty:** every imported question keeps `source, license (CC BY-SA 4.0), attribution, modifications`. Adapted material must be shared under CC BY-SA 4.0 where the source requires it. Show attribution in-app (Settings → Licences & Attribution). Get legal review before commercial launch — this is not legal advice.

### Pipeline (tools/question-pipeline, Cloud Run + Functions)
```
Fetch (GitHub / OpenTDB API) → Parse → Normalise (4 options, 1 correct)
  → Deduplicate (exact + near-duplicate via embeddings / text similarity)
  → Classify (category/subcategory, difficulty via model + human spot-check)
  → Validate (correct answer, factual check, ambiguity, outdated, cultural bias)
  → Supplement (author missing categories, translate where needed)
  → AI Quality Assistant suggests, HUMAN approves (never auto-publish to competitive pools)
  → Package (SQLite .db + manifest + checksum, versioned)
  → Publish (Storage + Firestore metadata) → Client downloads → Verify → Activate → Rollback if fail
```

### Monthly cycle (PRD §6, 9 steps — implement exactly)
1. Prepare/retrieve next dataset. 2. Ingest + validate. 3. Deduplicate + categorise. 4. Generate versioned package. 5. Publish package + metadata. 6. Clients download. 7. Validate package before activation. 8. Retain previous valid DB until new version is safely installed. 9. Roll back if validation/activation fails.
- Incremental updates where practical (delta packs), full pack fallback, retry with backoff, offline use preserved, no forced unsafe update.
- Question freshness engine: track `lastSeenAt` per user, avoid repeats in a window, weight unseen + weak topics.
- Reporting: in-question Report → `question_reports` → admin review → correct/disable/replace → pack version bump if competitive impact.

### Question model (local + meta)
`id (stable), text, options[4], correctIndex, category, subcategory, difficulty (Easy/Medium/Hard/Expert), language, explanation?, source, license, version, status (active/disabled/under-review), reportCount, hash, packVersion`

---

## 11. XP, coins, rewards and subscription architecture

### Two currencies, never mixed
|  | XP | Coins |
|---|---|---|
| Purpose | Levels, mastery, milestones | Cosmetics, themes, decorations |
| Earn | Verified gameplay, missions, Daily Challenge | Level complete, perfect, Daily Challenge, login, rewarded ad |
| Buy? | **Never** | Via IAP bundles (if offered) — never via XP |
| Competitive effect | None from purchase | None |

### XP formula (provisional, Remote Config-tunable)
`XP_required(L) = ceil(100 * L^1.35)` — L = current level. Unlimited levels, each level costs more than the last. Lifetime XP vs seasonal XP distinguished in UI and in data. Multipliers are temporary, disclosed, earned (missions/events), never paid for competitive advantage, single-use / non-stackable unless explicitly designed.
- Milestones (provisional, configurable): L5 avatar, L10 frame, L20 avatar, L30 nameplate, L50 legendary avatar, L75 title, L100 legendary trophy.

### Coins (provisional, tunable)
Level complete 10, Perfect +15, Daily Challenge 50, Daily login 5–25, Rewarded ad 20 (after verified SSV callback). All grants go through the **append-only ledger** with `idempotencyKey` — no double-claim, no replay, no clock manipulation (server time only).

### Prestige & Mastery
- Prestige after defined milestone: preserves lifetime achievements + level history, explains any reset/conversion *before* use, opt-in only.
- Category Mastery: per-category XP + accuracy, independent levels/milestones, based on validated play only.

### Premium — FX Legends Premium
- Benefits (cosmetic/convenience only): ad-free, exclusive themes/frames/avatars, extra customisation, expanded non-competitive stats/insights. **No** rating, timer, score, or matchmaking advantage.
- Payments: Play Billing (Android), StoreKit (iOS), appropriate desktop mechanism (e.g. Stripe / platform store where supported — desktop payments are *not* Play/Apple IAP; this needs a separate provider decision in Phase 7). Entitlement is verified server-side via store webhooks + `purchaseVerified`, synced cross-platform by account (not by device), restorable in-app, with clear renewal/cancellation disclosures.
- Ads: rewarded (opt-in, reward stated before viewing, verified callback, frequency caps), interstitial (natural breaks only, never in-match, never during questions, age-appropriate, frequency caps).

### Economy safety
- Ledger is source of truth; `users.coins` is a cached balance, reconciled from ledger. Daily/weekly economy reports in admin. No wagering, no loot boxes, no real-money trading, no cash-out.

---

## 12. Security and anti-cheat architecture

### Defence in depth (PRD §18 — absolute unmodifiability is impossible)
**Client integrity:**
- Signed releases, Play Integrity (Android), App Attest/DeviceCheck (iOS), code signing + notarisation (macOS), signed packages (Windows/Linux). Integrity checks for critical files / question packs (checksum).
- **Risk-based, not single-signal bans:** one anomaly ≠ ban. Combine signals, human review, appeal process. Never crash or permanently ban on a single unreliable signal. Distinguish OS update / harmless variation from tampering.

**Server enforcement (the real anti-cheat):**
- All scoring, timers, rewards, rank, leaderboards server-side. Client clock ignored.
- Replay protection (nonce/idempotency), rate limits (per-uid, per-IP), duplicate-submission + duplicate-reward guards, impossible-score detection (e.g. 10/10 in <1s/question, accuracy vs time anomalies), leaderboard manipulation monitoring.
- App Check + Auth + custom claims for admin. No private keys in app. Purchase verification server-side.
- Fail-closed: integrity failure → block ranked / rewards / leaderboard writes, show clear warning + recovery/update steps, terminate/restrict session where appropriate. Solo offline play may continue with local cache, but *no* competitive credit until verified.

**Data & privacy:**
- Minimise collection, encrypt in transit (TLS) + at rest (Firebase defaults), secure storage for tokens, no PII in logs/analytics, no precise location, no personal contact in social features.

**Admin & audit:**
- RBAC (Owner / Admin / Moderator / Support — least privilege), MFA, audit log for every sensitive action, sensitive-action confirmation (e.g. suspend, publish pack, rollback).

---

## 13. Admin dashboard architecture

### Separate app, separate auth
- **Recommendation:** Flutter Web admin app (shares design tokens + Dart models, faster for a Flutter team) — *or* a small Next.js admin if the team prefers web-first tooling. Either is acceptable; what is *not* acceptable is building admin inside the player app or giving the player app admin privileges. Decision gate at Phase 1 end.
- Access: Firebase Auth + custom claims (`admin`, `moderator`, `support`), MFA enforced, session timeout, IP allow-list optional, audit log.
- Usable from desktop primarily, mobile browser where practical (responsive, but complex tables are desktop-first).

### Modules
Players (search by FX UID/username, view profile, reports, suspend/restrict with reason + duration, audit), Questions (add/edit/disable, categories, difficulty, reports queue, AI suggestions — approve/reject), Datasets (monthly publish workflow, version history, validation status, rollback, client update status), Competitive (leaderboard integrity, suspicious scores, anti-cheat alerts, tournaments/events manager, match-issue resolution), Operations (announcements, feature flags, maintenance mode, emergency disable), Analytics (DAU/MAU, retention, match completion, crash-free, latency, economy, subscription — privacy-respecting, role-restricted), Audit Log (immutable, exportable).

---

## 14. AI-powered features architecture

### Principles
- AI is a *learning* aid, never a competitive aid. No answers during a match. No AI content enters official competitive pools without human validation.
- All AI calls go through Cloud Functions (Gemini / Vertex AI), with content filters, PII minimisation, rate limits, and fallback ("AI unavailable — try Learn Mode / revision").

### Features
| Feature | How it works |
|---|---|
| AI Quiz Coach | Callable, outside matches. Explains concepts/answers in plain language, age-appropriate, cites the question/explanation, no PII sent. |
| Practice Generator | Player picks category/difficulty/language → Gemini generates practice Qs → marked `practiceOnly:true`, validated (format + duplicate check) before showing, never auto-added to competitive bank. |
| Smart Revision | Local + server: missed/bookmarked Qs, spaced schedule, improvement tracking, no shaming language. |
| Learning Insights | From *real* performance data only. Shows strengths/weak topics, explains calculation ("based on last 50 Science questions, 62% accuracy"). No unsupported ability claims. |
| Difficulty Recommendations | Suggests practice difficulty from performance; player stays in control; ranked fairness untouched. |
| Explanation Translation | Translates explanations, preserves meaning, flags "may need review" where confidence is low. |
| Question Quality Assistant | Admin-only. Flags ambiguity, duplicates, outdated facts, possible wrong answers. Suggestions only — human approves. |

### Safety & cost
- Per-user rate limits, prompt-injection guardrails, output validation, logging (no PII), cost caps + alerts, Remote Config kill-switch.

---

## 15. Cross-platform compatibility analysis

| Platform | Build / signing | Store / distribution | Specific notes |
|---|---|---|---|
| Android | Flutter + Gradle, Play App Signing | Google Play | Play Integrity, Play Billing, FCM, AdMob — best supported. Min SDK to be set at Phase 1 (recommend API 24+). |
| iOS | **Requires macOS + Xcode** — cannot build/release from Android phone or Linux/Windows alone | App Store / TestFlight | App Attest, StoreKit, Apple Sign-In required if Google login offered. Privacy Nutrition Labels, ATT for ads. |
| Windows | Flutter + Visual Studio (C++) | Microsoft Store / direct MSIX | Desktop payments ≠ Play/Apple IAP — needs Stripe/other. Mouse/keyboard, window resizing, MSIX signing. |
| macOS | Flutter + Xcode on macOS | App Store / direct DMG | Notarisation, entitlements, Apple Silicon + Intel. |
| Linux | Flutter + clang/CMake | Snap / Flatpak / .deb / AppImage | No Play/Apple billing or integrity attestation — server risk checks + Stripe/other for payments. Distro testing (Ubuntu LTS first). |
| Web (later) | Flutter Web | — | Not a launch requirement. Auth, payments, performance and parity gaps must be re-evaluated before committing. |

### Shared vs platform-specific
- ~90%+ shared Dart/UI. Platform differences are isolated in `platform/` services: billing, integrity, notifications, sharing, file paths, window management.
- Responsive: phone (single column), tablet (two-pane where useful), desktop (side rail, wider grids, keyboard shortcuts, mouse hover). Touch targets ≥48dp, focus indicators, keyboard nav on desktop.
- **Do not promise** that all five targets compile on an Android phone. They do not.

---

## 16. Android-phone-based development workflow

### What you *can* do from a phone
- Edit code/docs, review PRs, manage Firebase Console, manage GitHub, trigger cloud builds, test via Play Internal / Firebase App Distribution, review analytics/crashes, manage admin dashboard (mobile browser where practical), write content / questions in Sheets/Docs.

### What you *cannot* do from a phone alone
- Run Flutter locally, run iOS builds, sign/release iOS, run desktop builds, run the full emulator/test suite, or do heavy video/asset work comfortably.

### Realistic workflow (phone-first, cloud-build)
1. **Canonical repo on GitHub** — `fx-quiz-legends`, protected `main`, PRs, CI required.
2. **Editing from phone:** GitHub Mobile (review/small edits) + **GitHub Codespaces** or **Project IDX / cloud IDE** in mobile browser (full VS Code in cloud, Flutter extension) + Termux/SSH only if you are comfortable — Codespaces is the recommended path.
3. **This environment (Muse):** author/organise/review Flutter + Functions + docs, keep the repo tidy, prepare PRs. It cannot compile Flutter here today (no SDK installed) — that is why CI is mandatory, not optional.
4. **Builds:** **Codemagic** (recommended — Flutter + iOS macOS builders, Play/App Store deploy) *or* GitHub Actions with macOS runners. Every push → `flutter analyze + test` → build APK/AAB + iOS (macOS runner) + desktop artefacts.
5. **Distribution:** Firebase App Distribution / Play Internal Track / TestFlight for testers; Play + App Store + Microsoft Store for prod.
6. **Firebase:** Firebase Console (mobile web/app) for Auth/Firestore/Remote Config/Crashlytics; `firebase` CLI via Codespaces for rules/functions deploy.
7. **Secrets:** never in the repo, never in chat. GitHub Secrets + Firebase Secret Manager + Codemagic env vars. Signing keys in Play App Signing / Codemagic secure storage.
8. **AI Studio role:** at most a disposable Android UI sketch. **Never** merge AI Studio Kotlin output into the Flutter repo. If you prototype there, label it `prototype-android-only — not the Flutter app`.

---

## 17. Technical risks and realistic solutions

| # | Risk | Impact | Solution (without cutting PRD) |
|---|---|---|---|
| R1 | OpenTriviaQA ≠ 5k/category, no difficulty/explanations | 50k target missed, unfair pools | Multi-source + original authoring for thin categories; classification + human validation; ship Phase 1 with a *validated subset* (e.g. 5–10k) and grow to 50k by Phase 2 — do not fake the count |
| R2 | CC BY-SA 4.0 share-alike | Legal / store risk if attribution dropped | Per-question source+licence, in-app attribution, legal review, publish adapted dumps as required |
| R3 | Firestore-only realtime for 5v5 | Lag, timer disputes | Phase 3 gate: evaluate Realtime DB / WebSocket (Cloud Run); server timers remain authoritative either way |
| R4 | Anti-cheat false positives | Legit players banned | Risk-based scoring, human review, appeals, no single-signal ban |
| R5 | Phone-only dev, no Mac | iOS cannot be built/released | Codemagic / GitHub macOS runners; borrow/rent Mac for final signing if needed; TestFlight via cloud |
| R6 | 5-platform payments | Desktop has no Play/Apple IAP | Stripe/other for desktop, server-verified entitlements synced by account; do not promise desktop IAP until provider chosen |
| R7 | Economy exploitation (replay, clock) | Coins/XP inflation | Ledger + idempotency + server time + rate limits; economy monitoring + rollback of fraudulent grants |
| R8 | AI hallucinations in questions/coach | Wrong learning, unfair Qs | AI never auto-publishes to competitive pools; validation + human approval; practice-only labelling |
| R9 | Scope creep (13 modes + clubs + tournaments + AI) | Never ships | Phased roadmap (§18) — Phase 1 is playable solo Classic only; each phase gates on acceptance criteria (§22) |
| R10 | No-placeholder rule vs early builds | Pressure to fake data | Designed empty states + feature flags; hide unfinished modes behind flags, do not ship them as fake |
| R11 | Privacy / child safety / ads | Store rejection, legal risk | Age gate, privacy-by-default, consent, no personal data in ads/scoring, Play/App Store policies checked per phase |
| R12 | Flutter SDK not in this VM | Cannot compile/test here | Install SDK in Codespaces/CI; this env authors + reviews; CI is the source of truth for builds |

---

## 18. Complete development roadmap — phases, dependencies, milestones

**Estimates are sequencing, not promises.** No dates are committed until Phase 1 (foundation + question pipeline spike) is measured. Do not sacrifice security/correctness for a schedule.

### Phase 0 — Inception & spikes (gate before Phase 1)
- Decisions: Riverpod, Drift, go_router, admin stack (Flutter Web vs Next.js), realtime transport spike, payment provider for desktop, question-source audit.
- Repo, CI, Firebase dev/staging/prod, design tokens, FX UID format, XP/coin Remote Config schema.
- **Milestone M0:** repo + CI green, `flutter analyze + test` passing on a hello-world Flutter app, Firebase projects live, question-source audit report done.

### Phase 1 — Foundation (PRD §23)
Flutter architecture + design system, Firebase setup + envs, Auth + permanent FX UID, profile foundation, local SQLite question DB, ingestion/validation pipeline (v1), Classic gameplay (10 Q, 10s), basic XP/coin ledger, admin question management (v1).
- **Dependencies:** M0. **Milestone M1:** playable Classic solo, offline, with real profile + FX UID + ledger, no placeholders. Question bank: validated subset, honestly counted.

### Phase 2 — Core game
All solo modes (Blitz, Endless, Survival, Daily Challenge, Learn, Confidence, Mystery, Boss), categories + difficulties, explanations + bookmarks, offline cache + monthly update (v1), results/stats/achievements, daily/weekly missions.
- **Milestone M2:** all solo modes playable end-to-end, monthly pack update + rollback tested.

### Phase 3 — Multiplayer
1v1, private room codes, friend invites, reconnect + server-authoritative scoring, Team 5v5, spectator + room features, tournament infra (v1).
- **Dependencies:** M1/M2, realtime gate. **Milestone M3:** 1v1 + rooms + 5v5 playable with server scores, reconnect tested.

### Phase 4 — Competitive ecosystem
Ranked Arena, global/category leaderboards, championship brackets (16/32/64), Hall of Fame, seasonal championships/events, Match Replay, club competitions.
- **Milestone M4:** ranked season playable, leaderboards verified (no fake entries), brackets complete a full tournament.

### Phase 5 — Progression & social
Prestige + Category Mastery, Career Timeline + Personal Records, Legacy Badges + showcases, cosmetic inventory/collections, friend activity + group rooms, optional messaging **after safety review**.
- **Milestone M5:** progression + social complete, messaging safety review signed off or messaging stays disabled.

### Phase 6 — AI & learning
AI Coach, Practice Generator, Smart Revision, Learning Insights, Difficulty Recommendations, Explanation Translation, Question Quality Assistant.
- **Dependencies:** Functions + Gemini, human-approval workflow. **Milestone M6:** AI features live with fallbacks, no AI content in competitive pools without approval.

### Phase 7 — Monetisation & hardening
AdMob, Premium subscription, purchase restoration + entitlement sync, security/anti-cheat hardening, accessibility audit, performance/load testing, platform signing + release checks.
- **Milestone M7:** store submissions (Play + App Store first, desktop after), all §22 acceptance checks green.

### After M7 — Launch & live-ops
Staged rollout (Internal → Closed → Open), monthly question packs, seasons, events, monitoring, incident response, economy tuning.

---

## 19. Testing and production-release strategy

### Testing pyramid
- **Unit:** domain rules (XP formula, scoring, ledger, matchmaking bands), models, validation. `flutter test`.
- **Widget:** every screen's loading/empty/error/success states, accessibility semantics, responsive layouts (phone/tablet/desktop sizes).
- **Integration:** `integration_test` — auth → play Classic → result → ledger; room create/join; purchase restore (sandbox); monthly pack update + rollback.
- **Backend:** Functions unit + emulator tests, Firestore rules tests, idempotency/replay tests, rate-limit tests.
- **Content:** question validation suite (duplicate, answer, difficulty distribution, licence), pack checksum tests.
- **Security:** authz tests, App Check, purchase verification (sandbox), anti-cheat anomaly tests, admin RBAC tests.
- **Compatibility:** Android (multiple API levels), iOS (TestFlight), Windows/macOS/Linux (VMs + Codemagic artefacts), touch/mouse/keyboard, screen readers (TalkBack/VoiceOver), reduced motion, large text.
- **Performance/load:** matchmaking load, leaderboard aggregation, Functions cold-start, pack download size/time, 50k-question query performance.

### Release gates (PRD §22 + §24 — all 17 acceptance criteria)
No feature is "done" until its flow + backend + validation + error states + security + accessibility + tests work. No placeholders, no fake stats, no dummy buttons.
- **Environments:** dev → staging (full E2E + store sandbox) → prod (staged rollout, monitoring, rollback plan, feature flags to disable a mode/payment/AI instantly).
- **Monitoring:** Crashlytics, Performance, Functions logs, ledger reconciliation, economy dashboards, anti-cheat alerts, uptime.
- **Incident response:** documented runbook (pack rollback, maintenance mode, entitlement fix, leaderboard freeze), on-call / owner contact, backups + tested restore.

### What is still missing / to be decided (not hidden)
1. Exact FX UID format, username rules, age thresholds by region — decide in Phase 0, document in `docs/decisions/`.
2. Desktop payment provider, realtime transport for 5v5, admin stack — Phase 0 gates, not assumed.
3. Full 50k question bank — to be built via pipeline, not assumed to exist.
4. Legal review: CC BY-SA 4.0, privacy (GDPR/DPDP/children), store policies, ad consent — before launch.
5. Final economy numbers, rank thresholds, XP tuning — via playtesting + Remote Config, not fixed now.
6. Gemini / Vertex AI project, quotas, costs — Phase 6, with cost caps.

---

## 20. What I need from you before implementation

**Nothing is built until you explicitly approve.** When you are ready, confirm:
1. Phase 0 decisions (Riverpod + Drift + go_router — or your preference if different).
2. Admin stack: Flutter Web or Next.js?
3. Realtime: proceed with Firestore-first + Phase 3 gate, or choose a WebSocket service now?
4. Desktop payments: Stripe (or another) — or desktop launches without paid Premium initially?
5. Question bank: proceed with multi-source + original authoring to reach 50k, accepting that Phase 1 ships with a smaller validated count?
6. Repo + CI: create GitHub repo + Codemagic now, or after your approval?

**I will not generate code, create the app, or start Phase 0 until you say so in your own words.**

---

## Verification addendum — 27 Nov 2026, ~14:40 IST (research check)

- **OpenTriviaQA total confirmed at ~49,717 questions across 22 categories** (Hugging Face mirror kth8/OpenTriviaQA per-category counts; HackerNoon test of the same dataset: 49,717 total). The "~48,862 cited by QuizBase" figure in §10 is therefore close on the total but its source is unverified — use 49,717 as the working total.
- **Per-category counts (HF mirror) vs the PRD's 10 categories:** music 5,633; television 5,232; world 4,890; movies 4,315; general 3,293; celebrities 3,202; newest 3,016; sports 2,840; people 2,746; science-technology 2,487; rated 2,199; history 1,645; animals 1,368; literature 1,294; hobbies 1,242; humanities 1,098; geography 842; for-kids 762; religion-faith 639; video-games 600; entertainment 280; brain-teasers 214. **Politics, Horror & Mystery, and standalone Technology have no category at all** — they must be authored/curated from scratch. Only music clears 5,000 on its own. This strengthens §10/R1: the 50k target is a build-to target, not a ready bank.
- **Google AI Studio Build mode confirmed:** Google's own docs say it builds web apps (React default) and native Android apps (Kotlin + Jetpack Compose) only — no Flutter option. **Firebase Studio is the separate Google product with Flutter templates** — do not confuse the two names when choosing the phone-first workflow in §16.
- **Gemini 4 Neon is real:** launched 18 Nov 2026, 1M-token context, $3 / $15 per million input/output tokens, available in AI Studio (paid API) and Antigravity for Pro/Ultra subscribers.
- **This VM check, 27 Nov 2026:** `flutter` and `dart` are not installed; Node/npm/git are present. The "Open Trivia DB (~5k)" figure in §10 was not independently verified — treat as unverified until the Phase 0 source audit.
