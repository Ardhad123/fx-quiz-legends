# FX Quiz - Legends — PRD Analysis v2.0 (27 Nov 2026)
Analysis only. No code generated. No build started. Awaiting explicit approval before implementation.

## 1. Understanding of the complete product
Premium, cross-platform multiplayer quiz + learning ecosystem, not a basic quiz app. Metallic crimson-red + black, background-only lustre animation (never inside cards/buttons/question containers/dialogs).

Core loop: play 10 questions x 10s = 100s per level -> verified XP + coins -> level up (unlimited, XP_required = ceil(100 * L^1.35) provisional) -> ranked / friends / tournaments -> cosmetics / collections -> return daily.

13 modes: Classic, Blitz, Endless, Survival, Daily Challenge, Learn, Boss Battle, Team Battle 5v5, Confidence Challenge, Mystery Challenge, Ranked Arena, Private friend matches / custom rooms, Tournament / Championship. Difficulties: Easy, Medium, Hard, Expert, Random. 10 categories: Science, Sports, History, Politics, Horror & Mystery, Geography, Technology, Entertainment, General Knowledge, Brain & Logic.

Target: 50,000 validated questions, ~5,000 per category — a target, not a claim the source already has it. Source named: uberspot/OpenTriviaQA, CC BY-SA 4.0 where applicable, attribution + share-alike required.

Economy: XP and coins separate. XP never purchasable. Coins non-cash, non-transferable, no wagering/gambling, no loot boxes. Provisional: level complete 10, perfect +15, Daily Challenge 50, login 5-25, rewarded ad 20 (verified callback only). Premium: FX Legends Premium — ad-free + cosmetics/convenience only, no competitive advantage.

Identity: permanent FX UID, never reused after deletion, searchable, moderated usernames, FX ID Card with real stats only. No placeholders, no fake stats, no dummy buttons, no lorem ipsum — every control works or shows a designed empty state (§3, §24).

Social: friends by FX UID, clubs/guilds, follow, activity feed, shareable result cards, optional private messaging only after safety review (block/report/rate-limit, youth restrictions, preset reactions as safe alternative). Clubs, club leaderboards, club vs club, weekly missions.

Live ops: seasons, events (Science Week etc.), Daily/Weekly tournaments, Championships, Hall of Fame, Global Community Milestones, Live Quiz Events, Scheduled Global Challenges, Countdown, Event Calendar.

AI: Quiz Coach, Practice Generator (practice-only), Smart Revision, Learning Insights, Difficulty Recommendations, Explanation Translation, Question Quality Assistant (admin, human approval required). No answers during competitive matches, no PII to AI, fallback + kill-switch.

Admin: separate secure dashboard (desktop + mobile browser where practical) — players, questions/datasets, competitive integrity, operations, announcements, flags, maintenance, analytics, RBAC + audit log.

## 2. System architecture
Flutter + Dart, one shared codebase, ~90% shared Dart, platform shells only where required.

Layers (Clean Architecture, feature-first):
- Presentation: Flutter widgets, go_router, Riverpod (recommended, to lock in Phase 0), shared design system / tokens for crimson-black theme, responsive layouts (phone/tablet/desktop), touch/mouse/keyboard.
- Domain: pure Dart use-cases, entities, XP/level, scoring, match state machines. No Firebase imports here.
- Data: repositories — Firestore (remote), Drift/sqflite (local), Firebase Auth, Storage, FCM, Remote Config.
- Platform services: billing, integrity, notifications, sharing/QR, file handling — abstracted behind interfaces, per-platform implementations.

Environments: dev / staging / prod as separate Firebase projects, separate signing identities, feature flags via Remote Config.

Client is untrusted for competitive outcomes. Server is authoritative for scores, timers, XP, coins, rank, rewards, matchmaking, tournament progression.

## 3. Database design

### Firestore (server truth)
- `users/{authUid}`: fxUid (unique, indexed), username/displayName (moderated), avatar/frame/nameplate/title, level, lifetimeXP, seasonalXP, coins balance (derived from ledger, never client-written), rank/rating, stats (matches, wins/losses, verified accuracy), categoryStats, mastery, achievements, showcase slots, privacy, notification prefs, joinDate, devices, entitlements, deletionTombstone.
- `fxUidIndex/{fxUid}` -> authUid (for search, never reuse after deletion).
- `friends/{uid}/friends`, `friendRequests/{id}`: from/to, status, timestamps, rate-limit counters.
- `blocks`, `reports/{id}`: reporter/target, reason, status, moderator notes.
- `clubs/{id}`: name (moderated), members, roles, missions, leaderboards.
- `rooms/{id}`: 6-char code (secure random, indexed, rate-limited), host, players, ready state, config (2-10 players, 10/20/30 questions, 5/10/15s timers, category, difficulty, private/public, spectators), state, expiry, host-transfer log.
- `matches/{id}`: mode, players, questionPackVersion, questionIds (server-picked), per-player answers + server timestamps, state machine, results (server-calculated), replay data, disconnect/forfeit handling.
- `leaderboards/{scope}`: global / category / club / seasonal / tournament — aggregated, server-written only, never client-written.
- `tournaments/{id}` + `brackets/{id}`: 16/32/64 knockout, scheduling, results, standings, history.
- `events/{id}`, `seasons/{id}`, `hallOfFame/{id}`: verified historical records only.
- `economyLedger/{uid}/entries/{id}`: append-only, idempotencyKey, source, XP/coins delta, balanceAfter, server timestamp, related match/mission. This is the source of truth — balances are derived, not trusted from client.
- `inventory/{uid}`, `shop/{itemId}`, `cosmetics/{id}`: ownership, earned-vs-purchased label, daily rotation (server-generated, transparent).
- `achievements/{uid}`, `missions/{uid}`, `dailyChallenges/{date}`.
- `questionsMeta/{questionId}`: category, difficulty, language, version, status, source/license, report count. Full question text/answers live in versioned packs, NOT as 50k Firestore docs read per match (cost/latency).
- `questionPacks/{version}`: manifest, checksum, category counts, download URL (Storage/CDN), status, rollback target.
- `reports`, `moderationQueue`, `adminAudit/{id}`: actor, action, target, before/after, timestamp.
- `entitlements/{uid}`: premium status, platform, expiry, verified via store webhooks.

### Local — Drift / sqflite (SQLite)
- `questions`: id, text, options, correctAnswerIndex (obfuscated at rest where practical), category, difficulty, language, explanation, version, packVersion, hash.
- `question_packs`: version, checksum, status (active/pending/previous), downloadedAt.
- `offline_progress`: queued verified solo results to sync, with idempotency keys.
- `bookmarks`, `revision_queue`, `preferences`, `cache_meta`.
Rule (§6, §20): never delete last valid pack before new pack is downloaded, checksum-verified and activated. Rollback = reactivate previous version.

### Schema governance
Versioned models (Freezed/json_serializable), migration plan for both Firestore fields and Drift, no breaking renames without migration + Remote Config gate.

## 4. Screen and navigation structure
Primary tabs (after auth): Home, Play, Ranked, Friends, Profile. Plus deep routes via go_router, all with loading / empty / offline / error / permission-denied states.

- Auth: Sign-in / Register, recovery, session/device management, onboarding, age/consent where required.
- Home / Dashboard: Daily Challenge, missions, events countdown, continue learning, news/announcements, level progress.
- Play Hub: category + difficulty picker, all 13 modes, mode rules (esp. Confidence scoring explained before match).
- Game: Question screen (10s timer — server-validated in competitive modes), Mystery clues, Boss Battle, Confidence selector, Team Battle lobby/scoreboard.
- Results: verified score, XP/coins earned, accuracy, explanations, bookmarks, weak-topic insights, shareable result card, rematch.
- Ranked Arena: rating, Bronze→Legend, promotion/demotion, season, matchmaking queue, protection vs repeated mismatches.
- Leaderboards: Global / Category / Club / Seasonal / Tournament, filters (season/category/region), personal rank.
- Tournaments: list, bracket (16/32/64), schedule, standings, history, Hall of Fame.
- Rooms: Create Room, Join by 6-char code, share link / QR, Lobby (players, ready, config, host controls), Spectator (delayed), Best of 3/5, rematch, room history.
- Friends: Search by FX UID, requests (send/accept/reject/cancel), remove, favourite, recently played, compare dashboard, invite/challenge, group rooms, online indicator (privacy-gated).
- Clubs: browse/create/join, members, leaderboards, vs-club, weekly missions.
- Profile: FX ID Card (shareable, real stats only), level/prestige/mastery, career timeline, personal records, achievements/trophies/badges, showcase slots, match history, privacy controls.
- Shop / Collection: Daily Rotation, avatars/frames/nameplates/titles/backgrounds, inventory, collection book, trophy vault, wishlist, purchase history.
- Learn: Learn Mode, AI Coach, Practice Generator, Smart Revision, Insights, bookmarks.
- Wallet / Premium: coins balance (ledger-derived), Premium benefits, restore purchases, billing disclosures.
- Settings: notifications (per-category, quiet hours), accessibility (text scaling, reduced motion, contrast, screen-reader labels, keyboard nav), privacy, account export, account deletion, data controls.
- Admin: separate app — players, reports, questions/datasets + publish/rollback, leaderboards/integrity alerts, tournaments/events, announcements/flags/maintenance, analytics, audit log.

## 5. Backend architecture (Firebase)
Firebase Auth (Email, Google, Apple on iOS; guest = solo offline only, no competitive FX UID until upgraded), Firestore, Cloud Functions Gen 2 (TypeScript, recommended), Cloud Storage, FCM, Analytics + Crashlytics (privacy-minimised, consent-gated), Remote Config, App Check, Firebase project per environment.

Required Cloud Functions / APIs (all idempotent, rate-limited, auth + App Check verified):
- Identity: `createPlayerProfile` (issues FX UID), `searchPlayerByFxUid`, username moderation, session/device revoke, export/delete account (with tombstone + grace period).
- Solo: `submitSoloResult` (server validates timing, question version, duplicate submission), `claimDailyLogin`, `claimMission`, `claimMilestone`.
- Multiplayer: `createRoom`, `joinRoom`, `startMatch`, `submitMatchAnswer`, `finishMatch`, `reconnectMatch`, `transferHost`, ranked queue (`enqueueRanked`, `cancelQueue`), `submitTournamentResult`.
- Economy: `grantReward` (ledger only), `purchaseVerified` (Play RTDN / App Store notifications), `restorePurchases`, rewarded-ad SSV verification.
- Content: `publishQuestionPack`, `rollbackQuestionPack`, question ingestion/validation pipeline (offline job, not per-request), AI quality-assistant suggestions (admin only).
- Social: friend request/invite, block/report, club create/join/mission, notifications dispatch.
- AI: Coach / Practice / Explain / Translate via Functions + Gemini, no PII, no answers during matches.
- Ops: daily/weekly/season resets, leaderboard aggregation, event scheduling, health/integrity checks, maintenance/flag evaluation.

Missing / not specified in PRD and needed before build: AI provider + model + cost/limits, realtime transport decision for 5v5 (see Risks), desktop payment provider, email delivery service for recovery/notifications, search/moderation service, CDN/hosting for packs, admin stack choice, analytics warehouse / retention policy.

## 6. Security and anti-cheat architecture
Defence in depth, fail-closed, risk-based (no ban on a single unreliable signal, review + appeal).

- Platform integrity: Play Integrity API (Android), App Attest + DeviceCheck (iOS), code signing + notarisation (macOS), signed packages (Windows/Linux), signed releases, pack checksum verification, repackaging detection, version revocation.
- Backend enforcement: App Check, Auth + custom claims (admin), Firestore Security Rules (deny-by-default, server-only writes for scores/rewards/leaderboards), Functions validate auth, session, App Check, rate limits, replay protection (nonce + idempotency keys), duplicate-claim detection.
- Competitive: server-authoritative timers (server clock, not client), server-picked questions from versioned packs, server-calculated scores, answer-timing validation, impossible-score / pattern detection, leaderboard manipulation monitoring, suspicious-score review queue.
- Economy: ledger-only grants, no client coin/XP writes, purchase verification via store server notifications, rewarded ads via SSV, clock-manipulation guards (server time for daily/mission claims).
- Privacy/safety: data minimisation, no precise location, no personal contact in messaging, block/report/mute, username/club/content moderation, age-appropriate ads/consent, export + deletion, retention/deletion rules.
- Fail-closed: integrity failure -> block ranked/rewards/leaderboard, show clear warning + legitimate recovery/update path, terminate/restrict session where appropriate. Do not crash or permanently ban on one signal.

## 7. Development roadmap
PRD §23 phases preserved, with Phase 0 added (decisions/spikes — no feature work until these are locked). No dates promised until Phase 0 is measured.

- Phase 0 — Decisions & spikes: FX UID format, admin stack, realtime transport for 5v5, desktop payments, AI provider, question-source audit (OpenTriviaQA actual counts/format/license), Firebase on Linux spike, CI/CD (GitHub Actions / Codemagic) from phone. Exit: written decisions + working hello-world builds on all 5 targets (or documented blocker).
- Phase 1 — Foundation: Flutter architecture + design system, Firebase envs, Auth + FX UID, profile foundation, Drift local DB, ingestion/validation pipeline, Classic mode, basic XP/coin ledger, admin question management. Exit: Classic end-to-end, server-verified.
- Phase 2 — Core game: all solo modes, categories/difficulties, explanations/bookmarks, offline cache + monthly update, results/stats/achievements, Daily Challenges + missions.
- Phase 3 — Multiplayer: 1v1, private room codes, friend invites, reconnect + server-authoritative scoring, Team Battle 5v5, spectator/room features, tournament infra.
- Phase 4 — Competitive: Ranked Arena, global/category leaderboards, championship brackets, Hall of Fame, seasons/events, match replay, club competitions.
- Phase 5 — Progression & social: Prestige, Category Mastery, Career Timeline, Personal Records, Legacy Badges, showcase, cosmetic inventory/collections, friend activity/group rooms, optional messaging after safety review.
- Phase 6 — AI & learning: Coach, Practice Generator, Smart Revision, Insights, Difficulty Recommendations, Translation, Quality Assistant.
- Phase 7 — Monetisation & hardening: AdMob, Premium, restoration/entitlement sync, anti-cheat hardening, accessibility audit, performance/load testing, signing/release checks, staged rollout.

Dependencies: 1 blocks everything; 3 needs 1+2 (match state + ledger); 4 needs 3 (ranked needs verified matches); 5 needs 2+4 (progression needs verified stats); 6 needs 2 (needs real performance data); 7 needs 5+6 (economy + entitlements before store submission). Admin + question pipeline run in parallel from Phase 1.

Phone-first workflow: edit/review from Android phone via GitHub / Codespaces / cloud IDE, trigger cloud builds (Codemagic / GitHub Actions, macOS runners for iOS), test via Play Internal / TestFlight / App Distribution. Phone cannot compile Flutter, build iOS, or sign desktop releases locally — cloud CI is mandatory, not optional.

## 8. Technical risks and solutions
1. Linux Firebase: FlutterFire plugins have limited/no official Linux support for Auth/Firestore. Risk: Linux build cannot use Firebase directly. Solution: Phase 0 spike — REST API via Cloud Functions / custom Dart client, or Linux ships with reduced online features + clear messaging. Do not promise parity until spike proves it.
2. iOS/macOS builds need macOS + Xcode; Windows/Linux need their own signing environments. Solution: cloud CI with macOS runners, no local phone builds.
3. Question target 50k: OpenTriviaQA is plain-text Q/answer, not structured MCQ, not 5,000/category, no explanations, uneven difficulty. Solution: audit first, combine OpenTriviaQA + Open Trivia DB + original authoring (esp. Horror & Mystery, Politics, Brain & Logic), validate/dedupe/classify, ship Phase 1 with a smaller validated count, build to 50k — never fake the count.
4. Realtime 5v5: Firestore alone may be too slow / costly for sub-second 10-player sync. Solution: evaluate Realtime Database / WebSocket on Cloud Run in Phase 0/3, keep Firestore as source of truth.
5. Desktop payments: no Play/Apple IAP on Windows/Linux/macOS direct builds. Solution: decide Stripe / other provider in Phase 0, entitlements synced by account, not by store alone.
6. Ads on desktop: AdMob is mobile-only. Solution: desktop ships ad-free or with a separate ad provider, Premium covers it — decide in Phase 7, do not promise AdMob on desktop.
7. Anti-cheat: absolute unmodifiability impossible. Solution: server-authoritative + integrity + analytics + human review, fail-closed, appeal process.
8. AI cost/quality: generated questions can be wrong, hallucinations must never enter competitive pools. Solution: human/admin validation gate, practice-only by default, cost caps + Remote Config kill-switch.
9. Phone-only dev: no local Flutter SDK, no emulator, no desktop builds on phone. Solution: cloud IDE + CI + device testing, as above.
10. Store/privacy compliance: children/teen ads, data, subscriptions, loot-box rules differ by store/region. Solution: legal/privacy review in Phase 0/7, age gating, consent, clear billing disclosures.

## 9. Testing & release
Unit/widget/integration, Functions + Rules tests, content validation, security, 5-platform compatibility, accessibility, load testing. Release only when all 17 PRD §24 acceptance criteria pass, with staged rollout, feature flags, rollback, monitoring, backups, incident response. A feature is not complete because its screen exists — flow + backend + validation + error states + security + accessibility + tests must all work.

## Decisions needed before code (6)
1. FX UID format (e.g. FX-XXXXXX, no ambiguous chars).
2. Admin stack (Flutter Web vs other).
3. Realtime transport for 5v5.
4. Desktop payment provider.
5. AI provider/model + budget.
6. Accept Phase 1 ships with a smaller validated question count while building to 50k.
