# Multi-device client integration, durability, and updates

These rules cover backend integration, authentication, offline durability,
background work, localhost hardware bridges, and self-hosted auto-updates for
.NET desktop and mobile clients. Avalonia UI and rendering mechanics live in
[avalonia.md](avalonia.md); client OpenTelemetry tracing and local diagnostics
live in `house-otel`.

## Backend and API integration

- **Keep three purpose-built `HttpClient` pools on the client**:
  1. **Standard JSON API client**: `SocketsHttpHandler` with an explicit
     `ConnectTimeout` (for example 15 s) and per-request timeout (for example
     20 s), wrapped in the W3C tracing handler (`house-otel`).
  2. **Streaming / download client**: `Timeout = Timeout.InfiniteTimeSpan` with
     `HttpCompletionOption.ResponseHeadersRead` and a per-request linked header
     deadline (for example 30 s) for SSE streams and resumable binary downloads.
  3. **Isolated telemetry client**: short timeout (for example 5 s), outside the
     tracing handler so telemetry stalls never block user traffic or recurse.
- **Never swallow upstream errors with bare `EnsureSuccessStatusCode()`**. Every
  client API call returns `ErrorOr<T>` (or a typed failure result), reads
  response bodies within an explicit byte cap, and parses RFC 7807
  `ProblemDetails` (`detail` -> `title` -> concrete `HTTP <code>` fallback) so
  the UI surfaces the actual reason.
- **Use shared `<App>.Contracts` DTOs or OpenAPI-generated clients** with
  source-generated `JsonSerializerContext` (`System.Text.Json`). Do not hand-copy
  drifting wire DTOs per client head.
- **Transition cleanly on `401 Unauthorized`**: attempt at most one silent token
  refresh when refresh tokens are used; otherwise clear the invalid session and
  move to a reconnect/re-pair state. Never retry a `401` in a loop (`house-otel`).
- **Abstract connectivity (`IConnectivityMonitor`)** exposing `IsOnline`,
  `IsUnmeteredWifi`, and `ConnectivityChanged`:
  - Android: `ConnectivityManager.RegisterDefaultNetworkCallback` checking
    `NetCapability.Internet` + `NetCapability.Validated` and
    `NetCapability.NotMetered`.
  - Desktop: `NetworkInterface.GetIsNetworkAvailable()` +
    `NetworkChange.NetworkAvailabilityChanged`.

## Device pairing and secure token storage

- **Validate pairing payloads strictly (`PairingPayloadParser`)**: accept both
  manual pairing codes and deep links (`<scheme>://pair?server=...&code=...`),
  enforce `https://` except explicit loopback IPs (`127.0.0.1`, `[::1]`), reject
  embedded userinfo/credentials in URLs, and validate the code charset.
- **Handle cold-start and warm-start deep links**: on Android use
  `LaunchMode.SingleTop`, forward both `OnCreate` and `OnNewIntent`, and buffer a
  pending deep link until the main shell ViewModel is initialized.
- **Store auth and device tokens in OS-backed secure storage**:
  - **Android**: Android Keystore / `EncryptedSharedPreferences`, plus mandatory
    `AllowBackup = false` on the Android `Application` attribute so tokens never
    leak into ADB or cloud backups. **Critical .NET for Android JNI cast trap**:
    `KeyStore.GetKey(alias, null)` returns a JNI `Java.Security.IKeyInvoker`
    peer wrapper, so C# `as ISecretKey` always evaluates to `null` at run time
    (causing writes to look healthy by generating a fresh key while reads
    silently return `null` on every cold restart and unpair the device). Keep
    `IKey` directly (`Cipher.Init` accepts `IKey` natively) or cast via
    `JavaObjectExtensions.JavaCast<ISecretKey>()`, wrap Android Keystore in a
    resilient store with atomic `0600` fallback, and verify session persistence
    across a real cold restart (`am force-stop` and relaunch).
  - **Windows**: Windows Credential Manager (`advapi32.dll`) or DPAPI.
  - **macOS**: macOS Keychain.
  - **Linux**: Freedesktop Secret Service over D-Bus (for example pure-managed
    `Tmds.DBus.Protocol`) with a bounded prompt deadline (for example 60 s).
  - **Fallback only where no keyring daemon exists** (headless Linux or minimal
    containers): atomic `0600` file storage (`*.tmp` written with restricted
    permissions -> `File.Move(overwrite: true)` inside a `0700` directory with
    symlink checks). Never write plain JSON directly with `WriteAllTextAsync`
    followed by a racy `chmod`.
- **When implementing a local privacy lock**: hash PINs with salted PBKDF2-SHA256
  (100,000+ iterations) compared via `CryptographicOperations.FixedTimeEquals`,
  pair with `BiometricPrompt` on Android, and toggle Android `FLAG_SECURE` when
  screen shielding is enabled.

## Offline persistence, queues, and resumable transfers

- **Write local state atomically**: persist lightweight client stores as
  `*.tmp` -> `File.Move(overwrite: true)` guarded by a per-store
  `SemaphoreSlim(1, 1)`. Never leave half-written JSON on process kill or battery
  loss.
- **Use an idempotent client mutation outbox for offline writes**:
  - Persist every queued mutation to disk before attempting network delivery with
    a stable client-generated UUID (`EventId` / `WireId`) that the server
    deduplicates.
  - Flush FIFO on launch, app resume, and `ConnectivityChanged`; **stop on the
    first network failure** to preserve ordering and retain unsent items on disk.
  - Never create a write-only local draft cache that is never reloaded or replayed
    on reconnect.
- **For collaborative offline editing, use an append-only operation journal**:
  store `pending.jsonl` + debounced confirmed snapshot, quarantine corrupt lines
  to `pending.jsonl.bad`, verify post-sync state with a SHA-256 `DigestGuard`
  (auto-resync on first mismatch, read-only drift lock on second), and surface a
  3-way merge prompt on real overlap.
- **Harden resumable binary/media downloads**:
  - Create a `.nomedia` marker inside Android offline media directories so OS
    galleries never index private cache files.
  - Derive local filenames from `SHA256(id)` and verify every resolved path stays
    confined within the cache root.
  - Stream into `<hash>.<profile>.part`, resume with `Range: bytes=<offset>-`,
    accept `206 Partial Content`, and auto-delete + restart from byte 0 on
    `416 Range Not Satisfiable`.
  - Keep `.part` files on transient network/IO drops so resume works; track
    active `.part` paths in a `ConcurrentDictionary` so cleanup sweeps never
    delete an active transfer.
  - Distinguish user cancellation (cleanly remove `.part` and cancel server item)
    from network timeouts (preserve `.part` and re-queue).
  - Enforce both a configurable app storage budget and a physical free-space
    reserve (`StatFs` on Android, `DriveInfo` on Desktop).
  - Re-check `IsUnmeteredWifi` before *every* item in a batch when Wi-Fi-only
    mode is enabled, pausing mid-batch with an explicit cellular override action.

## Background work, lifecycle, and local hardware bridges

- **Wire suspend and resume hooks cleanly**:
  - On backgrounding: record lock timestamps and flush buffered telemetry spans.
  - On resuming: evaluate lock timeout, reconnect the shared SSE/SignalR stream,
    and flush the offline outbox.
  - On Android, guard `OnStop` / `OnResume` when launching an internal native
    sub-activity (such as a fullscreen media player) so switching activities does
    not falsely trigger background teardown or privacy lock.
- **Coalesce concurrent sync triggers** using a non-blocking gate
  (`SemaphoreSlim.WaitAsync(0)`) paired with a dirty re-run flag so bursty events
  run at most one sync at a time and always pick up trailing work.
- **Harden Android background transfers with a Foreground Service**:
  - Declare `ForegroundService.TypeDataSync` (Android 14+),
    `FOREGROUND_SERVICE_DATA_SYNC`, `WAKE_LOCK`, and `POST_NOTIFICATIONS`.
  - Start the foreground service and request `POST_NOTIFICATIONS` (API 33+)
    **immediately while the app is still in the foreground** when the user queues
    work — even if the server is still preparing the payload — to prevent Android
    12+ `ForegroundServiceStartNotAllowedException`.
  - Use a non-reference-counted, time-bounded `PARTIAL_WAKE_LOCK` (for example
    45 min, refreshed on progress) guaranteed released in stop and `OnDestroy`.
  - Throttle progress notification updates (for example 5% increments with
    `SetOnlyAlertOnce(true)` and low importance) to avoid `NotificationManager`
    rate limiting.
- **Keep live push primary, fallback bounded**: maintain one shared SSE or
  SignalR stream with capped jittered backoff (`house-architecture`); if mobile
  networks require a fallback poll during active server-side preparation, bind it
  strictly to active in-flight work and cancel it immediately when idle.
- **Harden localhost desktop-to-web hardware bridges**:
  - Bind strictly to `127.0.0.1` (never `0.0.0.0`).
  - Enforce an explicit `Origin` allowlist and a required custom request header
    (for example `X-<App>-Bridge`) on every mutating endpoint to prevent
    cross-site activation of local mics, files, or devices.
  - Support a headless `--bridge-only` CLI mode with `SIGINT`/`SIGTERM` cleanup
    so the bridge can run as a lightweight service without GUI chrome.
- **Invoke OS notifications safely**: always pass arguments via
  `ProcessStartInfo.ArgumentList` (never shell-interpolated command strings) and
  update `TrayIcon` tooltips/badges from background state changes without
  requiring a manual refresh click.

## Self-hosted automatic updates

- **Serve one canonical anonymous manifest at `GET /api/v1/downloads/apps`** (or
  `/api/downloads/apps`):
  - Confine served files strictly to the configured downloads root.
  - Prefer native installers (`.exe`, `.msix`, `.dmg`, `.pkg`, `.AppImage`,
    `.deb`, `.rpm`) over portable archives (`.zip`, `.tar.gz`) for each platform.
  - Serve binaries with HTTP Range support (`enableRangeProcessing: true`).
  - Compute SHA-256 checksums lazily and cache them keyed by
    `(Path, Length, LastWriteTimeUtc.Ticks)` so atomic file swaps auto-invalidate.
- **Verify every downloaded update before handoff**:
  - Run a quiet non-blocking SemVer + SHA-256 check on startup (suppressing
    offline network errors) plus an explicit manual check in Settings.
  - Stream to `<updatesDir>/<safeFileName>.tmp` while computing
    `IncrementalHash(HashAlgorithmName.SHA256)` on the fly; delete and abort on
    checksum mismatch before `File.Move`.
  - Clean up stale installer files from `<updatesDir>` on every app launch and
    before starting a new download, ignoring locked files.
  - **Android**: declare `REQUEST_INSTALL_PACKAGES` and a scoped `FileProvider`
    (`cache-path` to `updates/`) and launch `Intent.ActionView` with
    `application/vnd.android.package-archive`, `GrantReadUriPermission`, and
    `NewTask`.
  - **Desktop**: hand off to the OS installer launcher (`UseShellExecute = true`
    on Windows, `open` on macOS, `xdg-open` on Linux).
- **Web and WASM companions watch `/api/version`** (strict-CSP safe) and consult
  an unsaved-work hook before prompting or reloading into a new release.
