# Avalonia UI and multi-head clients

These rules cover Avalonia desktop, browser (WASM), and Android/mobile heads.
Cross-device API integration, secure token storage, offline queues, background
services, localhost bridges, and in-app updates live in [clients.md](clients.md).

```xml
<!-- Good (illustrative): Directory.Build.props / Avalonia projects -->
<PropertyGroup>
  <AvaloniaUseCompiledBindingsByDefault>true</AvaloniaUseCompiledBindingsByDefault>
</PropertyGroup>
```

## Multi-head solution layout

- **Split shared UI from thin platform heads**:
  - `<App>.Contracts` (`net10.0`): shared wire DTOs and records with no UI or
    ASP.NET Core dependency.
  - `<App>.App.Core` (or `<App>.Views`, `net10.0`): all shared Avalonia views,
    styles, design tokens, ViewModels, and platform-neutral client services.
  - `<App>.App` (`net10.0`, `WinExe`, `Avalonia.Desktop`): thin desktop host
    calling `StartWithClassicDesktopLifetime(args)`.
  - `<App>.Browser` (`net10.0-browser`, `Avalonia.Browser`): optional WebAssembly
    head when using the Desktop + Web/WASM shape.
  - `<App>.App.Android` (`net10.0-android`, `Avalonia.Android`,
    `EmbedAssembliesIntoApk=true`): optional Android head when using the native
    Desktop + Mobile shape.
- **Keep `<App>.App.Android` out of the main `.slnx`** and set
  `<RestorePackagesWithLockFile>false</RestorePackagesWithLockFile>` on it.
  Standard `dotnet build` and `dotnet test` then stay green on workstations and
  CI runners without the `.NET Android` workload installed, while Android builds
  and tests run in their dedicated job or script.
- **Handle both application lifetimes in one `Application` subclass**:
  `IClassicDesktopStyleApplicationLifetime` (`MainWindow` + `ShutdownRequested`
  disposal) and `ISingleViewApplicationLifetime` (`MainView` +
  `AttachedToVisualTree` / `DetachedFromVisualTree` lifecycle).
- **Keep compiled bindings pinned globally**: Avalonia 12 enables
  `<AvaloniaUseCompiledBindingsByDefault>true</AvaloniaUseCompiledBindingsByDefault>`
  by default; still pin it explicitly in `Directory.Build.props` (to prevent
  accidental opt-out) and declare `x:DataType` on every view and data template
  so binding typos fail the build instead of silently showing blank controls at
  run time.

## MVVM, composition, and UI-thread discipline

- **Default to `CommunityToolkit.Mvvm`** (`[ObservableProperty]`,
  `[RelayCommand]`, source-generated change hooks). Split screens or tabs into
  focused feature ViewModels behind a thin shell ViewModel rather than growing a
  single multi-thousand-line root ViewModel.
- **Custom-canvas and document apps may use pure models + code-behind** behind an
  immutable platform seam record (for example `ViewPlatform`) instead of an MVVM
  toolkit. Record that choice in repository `AGENTS.md` or an ADR.
- **Wire platform adapters once at the host composition root** (constructor
  injection or an immutable platform record). Do not scatter mutable static
  factory properties across `Application` or views once a second head exists.
- **Ban `Avalonia.Threading.Dispatcher.UIThread` in shared views via
  `BannedSymbols.txt`** (`P:Avalonia.Threading.Dispatcher.UIThread`) using
  `Microsoft.CodeAnalysis.BannedApiAnalyzers`. Capture the dispatcher on the UI
  thread at startup or control construction and pass it explicitly; calling
  `Dispatcher.UIThread` from background or finalizer threads can spin up a bogus
  dispatcher or deadlock tests.
- **Cancel stale asynchronous loads on selection or navigation change**: track a
  per-slot `CancellationTokenSource` (cancel and replace before starting the next
  load). Never fire unawaited `_ = LoadAsync()` from a property-change hook.

## Shared-view portability guards

- **Enforce view portability with an architecture test suite (`ViewsTests`)** in
  `<App>.Architecture.Tests`:
  - Forbid `Task.Run`, `Window`, `ShowDialog`, `TryGetLocalPath`, and path-based
    `System.IO.File` / `System.IO.Directory` calls inside `<App>.App.Core` /
    `<App>.Views`.
  - Pass file seams as `(Stream, string fileName)` so Desktop, WASM, and Mobile
    share 100% of view logic.
  - Allowlist project-to-project references and per-project NuGet packages in
    `ProjectGraphTests` so platform or backend packages cannot leak into shared
    views.
- **Use an in-window `OverlayHost` instead of OS modal windows**: one scrim and
  card layer with `KeyboardNavigationMode.Cycle` focus trapping, focus
  save/restore, Escape cancel, and `Task<T?> ShowAsync<T>(OverlayPanel)`. It
  works identically on Desktop, Browser WASM, and Mobile without pointer warping
  or missing modal support.

## Design system and theming

- **Support Dark and Light themes from day one** via semantic `ThemeDictionaries`
  (`Tokens.axaml`) and `DynamicResource` brushes. Never hardcode light-only
  `StaticResource` colors or force a single theme variant on `Application`.
- **Bundle UI fonts as Avalonia resources** (`ContentControlThemeFontFamily`) and
  use a consistent 24×24 vector icon set so Linux, macOS, Windows, WASM, and
  Android render predictably.
- **Prove design-system parity with `DesignSystemTests`**: assert that every
  semantic token exists in both `Dark` and `Light` dictionaries, vector icon
  geometry fits its viewbox, and bundled fonts resolve.

## Multi-form-factor layout, DPI, and rendering

- **Classify viewports in two dimensions** (effective width *and* height after
  `UiScale`), not width alone:
  - **Phone Portrait** (narrow): single-column cards, compact 2-column tiles,
    stacked detail views, low-noise header.
  - **Phone Landscape / Short Wide** (wide but short, e.g. `height < 520`):
    collapse to a slim single-row header, unstick filter/search toolbars to
    preserve vertical canvas, and use compact padding.
  - **Tablet / Medium Wide**: denser 3–4 column grids and side-by-side detail
    overlays.
  - **Desktop**: full multi-column grids, sticky toolbars, keyboard shortcut
    table (`FrozenDictionary` normalizing macOS `Meta` to `Control` while
    ignoring Linux Super).
- **Reparent single control instances across adaptive slots** (for example
  moving a toolbar host between sticky and inline borders, or detail hero/body
  between stacked and side-by-side grids) instead of duplicating XAML subtrees.
- **Guard safe-area and soft-keyboard insets against Avalonia 12 double-insetting**:
  subscribe to `TopLevel.InsetsManager.SafeAreaChanged` and
  `InputPane.StateChanged` on the root `MainView` (required for Android 15+ /
  targetSdk 35+ edge-to-edge enforcement), and wrap forms in `ScrollViewer` so
  soft keyboards never obscure inputs. **Critical Avalonia 12 trap**: Avalonia
  12 already insets `TopLevel` content on Android 15+ (`AutoSafeAreaPadding`),
  yet `IInsetsManager.SafeAreaPadding` still reports non-zero values and can
  report raw pixels before render scaling settles (crushing large portions of
  high-DPI phone screens into black bars). Apply `SafeAreaPadding` inside a
  custom `SafeAreaHost` only when `DisplaysEdgeToEdge == true` AND
  `SafeAreaHost.TranslatePoint(new Point(0, 0), topLevel)?.Y <= 1.0`, clamp
  vertical safe-area padding defensively relative to viewport height, and
  re-evaluate in `SizeChanged`.
- **Handle Linux Wayland/Hyprland fractional DPI and GPU fallbacks**:
  - Detect Wayland/Hyprland fractional scaling at startup (set
    `AVALONIA_SCREEN_SCALE_FACTORS` before Avalonia initializes, or scale UI
    chrome via `LayoutTransformControl` while excluding `OpenGlControlBase`
    surfaces so native GL video/canvases render at 1:1 pixels).
  - Configure explicit rendering fallbacks: `Glx`, `Egl`, `Software` on
    X11/Linux; on Windows, keep `AngleEgl` first as the recommended Avalonia
    default ahead of `Wgl` and `Software` (place `Wgl` first only when native
    WGL/OpenGL interop is specifically required, such as a SkiaSharp Vulkan
    workaround). Note that Avalonia 12 defaults macOS to Metal, which affects
    `OpenGlControlBase` surfaces unless OpenGL rendering is explicitly opted in
    on macOS.
- **Keep mobile memory and responsiveness tight**:
  - Decode thumbnails to target display width (`Bitmap.DecodeToWidth`) inside a
    bounded LRU cache with bounded decode concurrency. Skip 0-byte streams and
    catch `ArgumentException` and `NotSupportedException` around
    `Bitmap.DecodeToWidth` so SVG, HTML, or corrupt upstream thumbnail payloads
    never bubble into the global fault handler and spam error banners.
  - **Never eagerly `Dispose()` evicted bitmaps in an LRU cache**: active
    `Image` controls may still reference them mid-render, causing native crashes
    or blank draws; let GC reclaim detached bitmaps.
  - Hydrate the active tab first, clear busy indicators immediately, and warm
    inactive tabs lazily afterward.
  - Use virtualized lists/grids (`ItemsRepeater` with `UniformGridLayout` or
    virtualized `ListBox`) once collections can exceed a few dozen items.
  - Show immediate progress and error feedback right on the clicked/tapped card
    or button, not only in a distant top banner.
- **Avoid Android `MediaPlayer` / NuPlayer hardware traps** when shipping a
  native Android video player:
  - Never set `PlaybackParams` inside `OnPrepared()` at default `1.0x`: it
    implicitly starts NuPlayer, and pausing before `SeekTo`/`Start` stalls
    hardware decoders.
  - Always wire `MediaPlayer.IOnInfoListener` (`BufferingStart`,
    `BufferingEnd`, `VideoRenderingStart`) to a visible loading/buffering
    spinner so large 4K seeks do not look like a frozen black screen.
  - Ensure HLS stream URLs end with `.m3u8` so Android NuPlayer engages
    `HTTPLiveSource` instead of `GenericSource`, and ignore stale follow-up
    `OnError(-38, 0)` callbacks from a superseded `MediaPlayer` instance when
    switching streams inside `OnError`.

## Global fault handling and client tests

- **Install one deduplicated global fault handler per host**: wire
  `Dispatcher.UIThread.UnhandledException`,
  `TaskScheduler.UnobservedTaskException`, and (on Android)
  `AndroidEnvironment.UnhandledExceptionRaiser` through a
  `ConditionalWeakTable<Exception, object?>` deduplicator (Avalonia can
  re-surface dispatcher faults as unobserved tasks). Log once to the local
  diagnostic ring buffer and show an in-window error banner without losing open
  user work.
- **Run TUnit + `Avalonia.Headless` tests in `scripts/gate.sh` and CI**, never
  only on demand:
  - Share one `HeadlessUnitTestSession`, cap test concurrency with
    `[assembly: ParallelLimiter<…>]` (for example 4), and set
    `System.GC.ConserveMemory=9` in the test project.
  - Track every opened `Window` via `Window.WindowOpenedEvent.AddClassHandler` in
    an `AsyncLocal` test context and force-dispose `window.PlatformImpl?.Dispose()`
    in `[AfterEvery(Test)]` so headless runs do not leak platform windows or OOM.
  - Use `UseSkia()` + `CaptureRenderedFrame()` when verifying custom rendering or
    canvas parity.
- **Support a `--smoke-exit-ms=<N>` flag** on the desktop binary so scripts can
  verify real GUI boot and clean shutdown automatically.
- **Tier headless clean-snapshot Windows VM verification by cost and risk**
  whenever a product ships Windows desktop binaries or installers:
  - **Every PR and routine patch release**: do not block on a Windows VM; rely
    on fast `Avalonia.Headless`, TUnit, and Linux `--smoke-exit-ms=<N>` checks.
  - **Targeted pre-release gate**: require a clean-snapshot Windows VM smoke
    before promoting a release whenever Windows-specific surface changes
    (installer or packager scripts, bundled native DLLs, Windows OS hooks such
    as Credential Manager/DPAPI, custom protocol handlers, autostart, or
    notifications, rendering/DPI configuration, or .NET/Avalonia upgrades).
  - **Scheduled overnight or weekly regression**: run an unattended off-peak VM
    batch against the latest published Windows artefacts across desktop apps and
    open a tracked issue on failure.
  - **What each Windows VM run verifies**: reset to a known-clean base snapshot,
    install silently (for example NSIS `/S` or MSIX `Add-AppxPackage`) or
    extract the portable `.zip` archive, run `--smoke-exit-ms=<N>` to confirm
    exit code `0` with no missing native DLLs or runtime dependencies, launch
    inside the interactive desktop session and capture a headless framebuffer
    screenshot verifying window rendering, DPI scaling, and theme sanity with
    zero crash dialogs, run the uninstaller for native installers, and shut down
    the VM.
  - Where a team shares one test VM, serialize access through a single VM owner
    or delegation channel so concurrent release sessions cannot clobber
    snapshots.
- **When an Android head ships, verify on real hardware or a headless Android
  emulator**: headless Avalonia and unit tests cannot catch JNI peer casts,
  Android 15+ inset double-padding, or hardware `MediaCodec`/NuPlayer races.
  Verify against a local stub API: deep-link pairing, zero header clipping,
  actual scroll movement, zero `ANR` or unhandled exceptions in `logcat`, and a
  total `PSS` memory ceiling via `dumpsys meminfo`. Any PR touching Android
  Keystore, `SafeAreaHost`, or native media playback also requires a Release-APK
  cold-restart (`am force-stop` and relaunch), layout-bounds, and playback
  check.
