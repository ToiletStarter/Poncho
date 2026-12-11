# Components and public facades

This page describes the public library facade implemented by `src/Core.luau` and the optional owned UI helpers implemented by `src/Extras.luau`. It is an API map, not proof that every feature has passed native-input or visual acceptance; see [testing and evidence](TESTING.md) and [development status](STATUS.md).

## Library facade

Create a library with `Poncho.new(options)`. A library owns its GUI, windows, widgets, runtime jobs, input bindings, popups, and extras. Calling `Unload()` tears down that ownership scope; it is the supported cleanup path.

| Facade | Purpose |
| --- | --- |
| `CreateWindow(options)` / `CreateSubWindow(options)` | Create an owned window. Windows expose tabs and sections through their returned handles. |
| `SetVisible(boolean)` | Shows or hides owned windows and notification UI. Hiding also closes owned popups and cancels captures and drags. |
| `SetToggleKey(binding)` | Replaces the library visibility binding after parsing it through Poncho input handling. |
| `GetWidget(flag)` | Returns the live widget for a registered flag, or nil when it is not currently registered. |
| `GetFlag(flag)` | Returns the live widget value when registered; otherwise it returns a copy of cached loaded/config state when present, which may be nil for an unknown flag. |
| `SetFlag(flag, value, silent)` | Requires a live registered widget and returns `false, reason` for an unknown/destroyed flag or rejected value. |
| `OnFlagChanged(flag, callback)` | Returns an owned subscription scoped to changes with the requested flag. It may be connected before a widget registers that flag. |
| `CreateScope()` / `OnUnload(callback)` | Attach consumer-owned handles, tasks, or cleanup to the library lifetime. |
| `RegisterWidget(name, constructor)` | Registers a custom widget factory. The factory must return a real handle; construction failure rolls back adopted owned resources. |
| `RegisterContextAction(name, callback, options)` | Adds an owned context action and returns an idempotent removal token. |
| `Notify(options)`, `Confirm(options)`, `Warn(options)` | Create owned toast and confirmation UI. |
| `SetTheme(values)`, `SetAppearance(name)`, `SetStyle(values)` | Change the palette, appearance preset, and bounded style values. |
| `SaveConfig`, `LoadConfig`, `SetAutoload`, `ClearAutoload`, `CopyConfig`, `ImportConfig` | Persist and restore validated UI values and metadata through the configured executor adapter. |
| `Animate`, `Sequence`, `Spring`, `Parallax`, `Orbit` | Create UI or viewport-owned animation controllers. Cancel or destroy returned controllers when their lifetime should end early. |
| `Capabilities()`, `Asset(path)`, `Snapshot()` | Report adapter capabilities, resolve a permitted local asset, or return bounded library diagnostics. |

`Poncho.new` replaces the prior session only when its configured `SessionKey` names one. `SessionKey = false` intentionally disables that replacement. The facade does not grant ownership over unrelated game UI, remotes, movement, cameras, or anti-cheat state.

## Owned extras

Core exposes extras through small wrappers so callers do not need to require `Extras` directly. Each successful extra is owned by the library and returns a handle with `Destroy()`; destroying the library destroys the extra as well.

| Core wrapper | Handle role | Useful handle methods |
| --- | --- | --- |
| `SetCursor(options)` | Custom cursor across the screen while the library is visible. Calling it again replaces the previous cursor; `SetCursor(false)` removes it. | `Update(point)`, `SetVisible(boolean)`, `Destroy()` |
| `CreateWatermark(options)` | Positionable text watermark. | `SetText`, `SetBrand`, `SetVersion`, `SetPosition`, `SetVisible`, `Refresh`, `Destroy` |
| `CreateKeybindList(options)` | Live list of eligible Poncho toggle/keybind widgets. | `Snapshot`, `Refresh`, `SetVisible`, `Destroy` |
| `CreateDevTools(tab, options)` | A Poncho tab/subtab section for bounded diagnostics and owned-UI inspection. | `Refresh`, `SetInspect`, `Destroy` |
| `CreateImage(parent, options)` | Image preview under an owned parent. | `SetSource` / `Load`, `SetVisible`, `Refresh`, `Destroy` |
| `CreateAudio(options)` | Owned `Sound` preview. | `Load` / `SetSource`, `Play`, `Stop`, `SetVolume`, `SetLooped`, `Destroy` |
| `CreateViewport(parent, options)` | Sanitized clone preview in an owned `ViewportFrame`. | `Load` / `Import`, `Clear`, `Fit`, `SetCamera`, `SetOrbit`, `SetLighting`, `AddPrimitive`, `ClearPrimitives`, `Destroy` |

### Cursor ownership and restoration

The cursor overlay follows the pointer across the screen whenever the library is visible, not only while hovering a Poncho control. It lives in a dedicated top layer above all Poncho-owned windows, notifications, popups, tooltips, and loader UI, and does not capture pointer input. It captures the prior `UserInputService.MouseIconEnabled` value before hiding the native icon, then restores that exact value when the library hides, focus is released, the extra is disabled, or the handle/library is destroyed. Focus regain resumes the custom cursor only if the library and cursor are still enabled. This Z-order guarantee covers Poncho-owned UI, not unrelated ScreenGuis controlled by other code.

### Floating placement avoids the main window

Watermarks and keybind lists select a clear on-screen corner and reposition when a Poncho window moves, resizes, appears, or hides. They avoid visible Poncho windows, the visible restore handle of a minimized window, and one another. If a full-screen window leaves no clear rectangle, the affected extra stays hidden without discarding its handle or data, then reappears when space becomes available. Notifications use the same free-space rule, stack without colliding with other notices or floating extras, and accept `Position = "TopLeft" | "TopCenter" | "TopRight" | "Left" | "Right" | "BottomLeft" | "BottomCenter" | "BottomRight"`. The newest toasts that fit stay visible while older entries wait with their duration paused; if no single toast fits, the stack waits hidden until space opens. A popup opened from a control remains an intentional, control-owned interaction surface.

### Keybind-list state is live state

The keybind list includes enabled Toggle or Keybind widgets that have a binding or `Always` mode. Each rendered row shows the live widget name, parsed/displayed key or chord, mode, and active ON/OFF state. `Snapshot()` reports those same rows; it is not a registry of every keyboard event or a claim that an inactive toggle is active.

### Images and audio accept local assets, not remote media

`CreateImage` and `CreateAudio` accept a positive Roblox asset ID, an `rbxassetid://` value, or a workspace-relative local path resolved by the executor's local-asset API. Local paths are validated by the runtime adapter; absolute, traversal, malformed, and unavailable paths are rejected.

Direct HTTP(S) media URLs are unsupported. Audio also rejects YouTube links and HTML pages rather than simulating playback. Poncho never downloads remote images or audio on a caller's behalf. Callers must handle a returned `false, reason` or `nil, reason` result.

### Viewports copy visuals without modifying the world

A viewport source must be an explicit Player Character, `Model`, or `BasePart`. The extra creates its own `WorldModel` and `Camera` under its `ViewportFrame`, then loads a clone or a manual visual copy. Scripts are removed; copied parts are anchored and have collision, touch, and query disabled. The wrapper enforces a bounded descendant budget.

The source object is not reparented or mutated. `SetCamera` writes only the preview camera, not a world/game camera. Orbit support is scoped to the preview and its owned clone/camera. The default viewport is manually draggable (mouse/touch drag) with wheel zoom and bounding-fit framing; it does not auto-spin unless `AutoRotate = true` is explicitly requested. Unsupported source types and over-budget sources return a failure rather than a partial world mutation.

### Loader progress is caller-supplied presentation

`PlayIntro({Manual = true})` creates a manual presentation surface. `SetIntroProgress(value, status, instant)` accepts only a finite value from 0 through 1 while that intro exists; `FinishIntro()` closes it. The library does not derive a package, network, game, or executor loading percentage, so a manual progress value must not be presented as measured work.

### Diagnostics are bounded UI diagnostics

`CreateDevTools` shows Poncho snapshot data, layout data, boolean capabilities, a bounded flag view, and recent library errors. Its inspect mode only considers owned widgets that can currently interact at the clicked point. `Capabilities()` reports adapter availability, not permission guarantees, machine identity, or network identity.

## Return-value convention and limits

Most extra operations return `true` on success or `false, reason` when validation or an adapter operation fails. Constructors may return `nil, reason`. Treat a handle as invalid after `Destroy()`.

Lune fixture execution, compilation, and public API availability are separate from native Roblox/Potassium behavior. In particular, an API existing here does not prove a physical RightShift event, an executor asset capability, a rendered pixel result, or a permitted external media source.