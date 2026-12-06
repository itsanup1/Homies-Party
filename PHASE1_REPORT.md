# Homies Party — Phase 1: Live Backend & Firebase Verification Report

> **Date**: December 6, 2026  
> **Git Checkpoint**: `5d9338fc`  
> **Rule Compliance**: No secret values from `server/.env`, `server/secrets/`, or `google-services.json` were read, printed, or logged.

---

## 1. Configuration & Environment Status

| Component / Key | Status | Notes |
| :--- | :--- | :--- |
| `DATABASE_URL` (`server/.env`) | **SET & WORKING** | PostgreSQL 18 connected (`npm run migrate:up` -> `Migrations complete!`, 24 tables) |
| `PORT` (`server/.env`) | **SET** | Backend server started on `127.0.0.1:3000` (`GET /health` -> `ok`) |
| `GOOGLE_APPLICATION_CREDENTIALS` (`server/.env`) | **SET & WORKING** | `server/secrets/firebase-service-account.json` **PRESENT**; verified real Firebase ID tokens |
| `FIREBASE_WEB_API_KEY` (`server/.env`) | **SET & WORKING** | Issued real Firebase anonymous guest tokens (`test:guest`, `test:rooms`, `test:realtime`, `test:live`) |
| `FEATURE_PUBLIC_DISCOVERY` (`server/.env`) | **SET** | Enabled for local Quick Match verification |
| `DEV_AUTH` | **MISSING** (OFF by default) | Disabled by default; blocked when `NODE_ENV=production` in `server/src/firebase.ts` |
| `lib/firebase_options.dart` | **REAL** | Targets project ID **`homies-party-test`**; passed via `DefaultFirebaseOptions.currentPlatform` in `lib/main.dart` |
| `android/app/google-services.json` | **MISSING** | Android uses `DefaultFirebaseOptions.android` from `firebase_options.dart` |
| Cleartext HTTP (`debug` only) | **ENABLED** | `android:usesCleartextTraffic="true"` added in `android/app/src/debug/AndroidManifest.xml` |

---

## 2. Live Verification Matrix (`VERIFIED LIVE` / `PARTIAL` / `PLACEHOLDER` / `BROKEN`)

| Feature | Status | Evidence (Real Output) |
| :--- | :--- | :--- |
| PostgreSQL Migrations & 24 Tables | **VERIFIED LIVE** | `npm run migrate:up` -> `Migrations complete!` (`admin_audit_log`, `blocks`, `direct_messages`, `discover_intents`, `events`, `feature_flags`, `friend_requests`, `friendships`, `party_invites`, `pgmigrations`, `recent_players`, `reports`, `room_kicks`, `room_players`, `rooms`, `social_room_members`, `social_room_messages`, `social_room_mutes`, `social_room_reveals`, `social_rooms`, `user_achievements`, `user_consents`, `users`, `xp_ledger`) |
| Firebase Auth & Guest Profile | **VERIFIED LIVE** | `test:guest` + `test:live`: `PASS: POST /v1/auth/guest`, `GET /v1/me`, `PATCH /v1/me`, `401` without token, `18plus` consent (`A, B, C`) |
| Recent Players & Friends | **VERIFIED LIVE** | `test:live`: `PASS (b): Recent players, friend request, accept, and friend list verified` |
| Real-Time Presence | **VERIFIED LIVE** | `test:live`: `PASS (c): Presence online, disconnect offline, reconnect, non-friend isolation` |
| Direct Messages | **VERIFIED LIVE** | `test:live`: `PASS (d): Direct messages (live, PG history, read, offline, non-friend, block, 429 rate limit)` |
| Quick Match | **VERIFIED LIVE** | `test:live`: `PASS (e): Quick Match paired A & B into live room 37UGZP` |
| Rooms & Realtime Events | **VERIFIED LIVE** | `test:rooms` (14 checks) + `test:realtime` (9 checks) + `test:live`: create, join, ready, start, leave, `room:updated`, `room:started` |
| Online Connect Four | **VERIFIED LIVE** | `test:live`: `PASS (f + g1): Rooms + Connect Four full scripted game, illegal move rejected, disconnect/reconnect` |
| Online Snakes & Ladders | **VERIFIED LIVE** | `test:live`: `PASS (g2): Snakes & Ladders full scripted game, illegal roll rejected, disconnect/reconnect` |
| Online Ludo | **VERIFIED LIVE** | `test:live`: `PASS (g3): Ludo full scripted game, illegal move rejected, disconnect/reconnect` |
| Mystery Rooms (`2am-club`) | **VERIFIED LIVE** | `test:live`: `PASS (h): Mystery Rooms (2am-club join, message, leave) verified live` |
| Android Device Sign-In Flow | **PARTIAL** (Not checked on device) | `flutter devices` had no Android emulator/phone attached; verified via headless Firebase REST + backend + Flutter unit/widget tests (`519 passed, 0 failed, 1 skipped`) |

---

## 3. Fixes Made & Files Changed
- [lib/main.dart](file:///c:/Users/panka/Downloads/HOMIES-PARTY-main/lib/main.dart) — Pass `options: DefaultFirebaseOptions.currentPlatform` to `Firebase.initializeApp`.
- [android/app/src/debug/AndroidManifest.xml](file:///c:/Users/panka/Downloads/HOMIES-PARTY-main/android/app/src/debug/AndroidManifest.xml) — Enable `android:usesCleartextTraffic="true"` for debug builds only.
- [server/scripts/test-rooms.ts](file:///c:/Users/panka/Downloads/HOMIES-PARTY-main/server/scripts/test-rooms.ts) & [server/scripts/test-realtime.ts](file:///c:/Users/panka/Downloads/HOMIES-PARTY-main/server/scripts/test-realtime.ts) — Record `18plus` consent (`POST /v1/me/consent`) after guest registration so room creation passes age-gate (`CONSENT_REQUIRED`).
- [server/scripts/test-live.ts](file:///c:/Users/panka/Downloads/HOMIES-PARTY-main/server/scripts/test-live.ts) & [server/package.json](file:///c:/Users/panka/Downloads/HOMIES-PARTY-main/server/package.json) — Added re-runnable `npm run test:live` E2E suite using real Firebase guest accounts + PostgreSQL + Socket.IO.
- `PHASE1_REPORT.md` & `IMPLEMENTATION_STATUS.md` — Updated with final live verification evidence.

---

## 4. Manual Phone Check Still Needed
- Run the Flutter app on a physical Android phone (`flutter run --dart-define=BACKEND_URL=http://<YOUR_LAN_IP>:3000`) or Android emulator (`http://10.0.2.2:3000`) with the backend running to verify on-device Firebase anonymous sign-in and UI lobby transitions.
