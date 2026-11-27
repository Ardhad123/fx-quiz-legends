# FX Quiz - Legends — Phase 0 Decisions
Status: APPROVED to start Phase 0 on 27 Nov 2026. Defaults below are provisional — any one can be changed before Phase 1 code that depends on it is locked, but Phase 0 proceeds on these so work is not blocked waiting on a reply.

## The 6 open decisions — locked for Phase 0

### 1. FX UID format — LOCKED
`FX-` + 8 characters, uppercase alphanumeric excluding ambiguous chars `0 O 1 I L`.
Example: `FX-7K3M9Q2A`
- Generated server-side only, in `createPlayerProfile` Cloud Function, with a uniqueness check + retry.
- Permanent, never reused after account deletion. Deletion writes a tombstone in `fxUidIndex/{fxUid}` (`deletedAt`, no authUid reuse).
- Searchable by exact FX UID only. No sequential IDs (no enumeration / guessing).

### 2. Admin stack — LOCKED
Flutter Web, separate app in the same monorepo (`apps/admin_web/`), Firebase Hosting.
- Same Dart, shared models in `packages/core/`. No admin screens inside the player app.
- Auth: Firebase Auth + custom claims (`admin`, `moderator`, `content`), MFA required for admin, RBAC + audit log on every action.
- Alternative considered (Next.js) rejected for Phase 0: would split the codebase and duplicate models.

### 3. Realtime transport for multiplayer / 5v5 — LOCKED (with escape hatch)
Firestore first, behind an abstract `MatchSyncService` interface.
- Rooms, lobby, answers and results flow through Firestore + Cloud Functions (server-authoritative).
- Phase 3 load test is the gate: if 10-player sub-second sync fails on Firestore (latency / cost / write limits), swap the implementation to Firebase Realtime Database or WebSocket on Cloud Run — Firestore remains source of truth for results/ledger.
- No custom socket server built in Phase 0.

### 4. Desktop payment provider — LOCKED
Stripe, via Cloud Functions, for Windows / macOS / Linux direct builds.
- Mobile stays Play Billing (Android) / Apple In-App Purchase (iOS).
- Entitlements are synced by account (server-side, verified via Play RTDN / App Store notifications / Stripe webhooks), never by store alone. Restore works cross-platform.
- No payment code in Phase 0 — only the interface + entitlement model. Real billing lands in Phase 7.

### 5. AI provider — LOCKED
Gemini via Cloud Functions (server-side only, no API key in the app).
- Coach / Practice Generator / Explain / Translate / Quality Assistant all go through Functions, with cost caps, rate limits, no PII, no answers during competitive matches, and a Remote Config kill-switch.
- Generated questions are practice-only by default. Human/admin approval required before any AI content enters a competitive pack.
- Model/version pinned in Functions config, not in the client.

### 6. Question count at Phase 1 launch — LOCKED
Phase 1 ships with a smaller *validated* count, building to 50,000. Never fake the count.
- Phase 0 spike: audit `uberspot/OpenTriviaQA` (actual record count, format, categories, licence) + Open Trivia DB as supplement.
- Phase 1 target: a validated, deduplicated, correctly-categorised subset (exact number set by the audit — not promised until the audit is done). 50,000 remains the product target, tracked in `questionPacks` metadata with real counts only.

## Other Phase 0 locks
- State: Riverpod. Routing: go_router. Local DB: Drift (SQLite). Models: Freezed + json_serializable.
- Firebase: Auth, Firestore, Functions Gen 2 (TypeScript), Storage, FCM, Remote Config, App Check, Crashlytics/Analytics. Separate dev / staging / prod projects.
- CI: GitHub Actions — Android APK, iOS (macOS runner), Windows, macOS, Linux. Codemagic is the fallback if GitHub macOS runners are insufficient.
- Theme: metallic crimson-red + black, background-only lustre. No lustre inside cards/buttons/question containers.
- No placeholders: any screen shipped must work or show a designed empty state.
- Linux Firebase spike is a Phase 0 exit gate: if Auth/Firestore do not work on Linux via FlutterFire, Linux ships via Functions REST client (documented in the spike result) — parity is not promised until the spike proves it.
