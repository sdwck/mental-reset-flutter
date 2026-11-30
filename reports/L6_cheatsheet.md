# L6 defense cheat sheet (Mental Reset, final project)

**In one sentence:** the journal works without a network. `CachedSessionRepository` is a decorator over the L5 `HttpSessionRepository`: online it saves server responses to a local cache (`shared_preferences`); offline it reads from the cache and puts changes into a queue (outbox) that is sent when the connection comes back. Screens and `SessionsModel` only know the `SessionRepository` interface, so `main.dart` changed by one line. On top of that: 20 tests, a release APK, a custom design and icon, and an English-only UI.

## Preparation (at home, in advance)
1. Install `uni_sem7\PAM\MentalReset_1.0.0_arm64.apk` on the phone (allow installs from unknown sources).
2. Network: share a hotspot from the phone and connect the laptop to it. University Wi-Fi may block the phone from reaching the laptop.
3. Run the backend on `0.0.0.0` once and click "Allow" for dotnet in the Windows Firewall dialog (private networks).
4. Check that you can sign in from the phone. If not, check the IP and the firewall first.

## In class: start-up (1 minute)
1. Backend: `cd C:\Users\sdwck\Documents\career\pam\backend\src; dotnet run --urls http://0.0.0.0:5080`
2. Demo data: `& C:\Users\sdwck\Documents\career\pam\reports\l6_demo_seed.ps1 -Reset` (account `demo.l6@pam.md`, 5 sessions).
3. Laptop IP: `ipconfig`, the IPv4 line.
4. On the phone, login screen: **Server: …** → `http://<IP>:5080` → Save.

## Demo script (5–7 minutes)
1. **Sign in** → "JWT from my own ASP.NET backend, the token is stored in shared_preferences."
2. **Home**: weekly stats, practice tiles. Tap **Breathe** → the form opens with the practice preselected → create a session.
3. **Journal**: details, edit (pencil), delete by swiping left.
4. **Offline (the core of L6)**: Profile → **Offline mode** → the Journal shows "No connection to the server". Create a session: it gets a cloud icon, and the banner says "waiting to sync: 1".
5. **Real outage**: Ctrl+C in the backend window, fully close the app, open it again → the data and the queue are still there.
6. **Connection back**: start the backend again, turn Offline mode off, tap **Sync now** (⟳) in the Journal → "Synced: 1", the banner disappears.
7. **Code and tests**: show `cached_session_repository.dart`, run `flutter test` → 20 passed.

## Questions
**1. Why a decorator?** The offline layer wraps the HTTP repository and implements the same interface. Screens and the model were not touched; `main.dart` now says `CachedSessionRepository(HttpSessionRepository(api), store)`. That is open/closed: new behavior without changing old code.

**2. How do you tell "no network" from a server error?** `Err` has an `offline` flag. `ApiClient` sets it only for a connection failure or a timeout (8 s). 404/400/500 responses come back as a normal `Err` and are not replaced by cached data: showing old data instead of "not found" would be lying.

**3. Why shared_preferences and not SQLite?** The data is small (dozens of sessions). JSON in a key-value store is enough, and the package was already in the project for the JWT. On Android it is SharedPreferences, in the browser localStorage. With thousands of records and real queries I would use sqflite/drift.

**4. What is stored?** Three keys: `cache_sessions_v1` (list snapshot), `cache_sessions_saved_at` (snapshot time), `outbox_v1` (the queue). Plus `jwt_token` and `api_url`.

**5. What is the outbox?** A list of `create/update/delete` operations made offline. It is sent in order on the next list load or with the Sync now button.

**6. How is a record created offline?** It gets a local id `local-<microseconds>` and goes into the cache and the queue. After sending, the server assigns a real id, and the local id in the cache is replaced with it.

**7. Tricky queue cases?**
- Created and deleted offline → the pending create is just removed from the queue; nothing goes to the server.
- Created and then edited offline → the body of the pending create is updated.
- Several edits of one record → collapsed into the last one.
- Deleted a record that has queued edits → the edits are dropped, only the delete stays.

**8. Conflicts?** Last write wins. If the server rejects an operation (for example, the record was already deleted on another device, 404), it is removed from the queue and counted as `dropped`, so the queue never gets stuck.

**9. Connection lost in the middle of a sync?** Sending stops, the rest of the queue is kept and goes out next time.

**10. Offline with no cache?** An honest error, "Cannot reach the server", not an empty list. An empty list would look like "you have no sessions".

**11. Sign out?** The cache and the queue are cleared, so one user's data never reaches the next one.

**12. Why only the first page is cached?** The journal shows the first page (20 records), so that is what we save. Offline search and paging work locally on the cache.

**13. What is Offline mode in the profile?** With the switch on, `ApiClient` answers exactly as on a real outage (`Err(offline: true)`). It lets me show offline behavior without stopping the server. A real outage works too (step 5 of the script).

**14. Tests?** 20 in total:
- `cached_repository_test` (14) — unit tests against a fake server `FakeRemote` with an outage flag;
- `journal_offline_widget_test` (2) — the banner and the icon in the journal;
- `session_time_test` (3) — server time parsing;
- `http_repository_test` (1) — the L5 integration test; skips itself if the backend is not running.

**15. Release build?** `flutter build apk --release`, version 1.0.0. `INTERNET` was added to the main manifest: Flutter adds it automatically only in debug, and without it the release APK could not reach the network. `usesCleartextTraffic` because the lab server uses plain HTTP. The arm64 APK is 17.7 MB, the universal one 50 MB.

**16. How does the phone find the server?** The default address is set at build time (`--dart-define=API_URL`), and it can be changed on the login screen without rebuilding (Server: …). It is stored in prefs.

**17. The time bug?** The server stores UTC, but SQLite loses the time zone marker, so the API returns `2026-11-30T19:02:04` without `Z`. The client treated it as local time and showed it 2 hours early. Now a string without a zone is read as UTC (`MindfulSession.parseServerTime`), with tests.

**18. What changed in the UI?** A shared theme in `lib/ui/theme.dart` (palette, a color and an icon per practice), a custom lotus icon and splash screen, a home screen with stats and practice tiles, practice picker tiles in the form, cards in the journal, all text in English.

**19. Why no automatic sync when the network comes back?** Sync runs on list load and on the button. Automatic sync could be added with `connectivity_plus` and a network change subscription. I chose not to: fewer dependencies and predictable behavior.

**20. Security?** Lab configuration: the JWT and the cache are in prefs without encryption, plain HTTP. In production: `flutter_secure_storage`, HTTPS, the JWT secret from an environment variable.

## If something goes wrong
- The phone cannot see the server → check the hotspot, the IP and the firewall. Fallback: the web version on the laptop, `cd C:\Users\sdwck\Documents\career\pam\mental_reset; flutter run -d chrome` (same code, same offline mode).
- No network at all → offline mode still works on cached data; only signing in is impossible.

## Files
- `lib/data/cached_session_repository.dart` — cache, queue, sync
- `lib/data/local_session_store.dart` — storage in shared_preferences
- `lib/core/result.dart` (`Err.offline`), `lib/data/api_client.dart` (`ServerConfig`, simulated offline)
- `lib/state/sessions_model.dart` (`isOffline`, `pendingCount`, `syncNow`), `lib/widgets/state_views.dart` (`OfflineBanner`)
- `lib/ui/theme.dart` — theme and practice styles
- `test/` — 20 tests; `reports/PAM_L6_BobeicoVladislav.pdf` — the report
