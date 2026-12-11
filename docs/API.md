# Public API reference

This reference is limited to the implemented `src/` modules. `dist/Poncho.luau` is the single-file runtime distribution; regenerate it with `python tools/bundle.py` after source changes. Full Potassium capability limits live in [POTASSIUM.md](POTASSIUM.md), component/lifecycle details in [COMPONENTS.md](COMPONENTS.md), and evidence levels in [TESTING.md](TESTING.md).

## Initialize and own a session

```lua
local Poncho = loadstring(readfile("Poncho.luau"))()
local ui = Poncho.new({
    Name = "My interface",
    Appearance = "Poncho",
    RequirePotassium = true,
    ConfigFolder = "MyInterface",
    ConfigNamespace = "my_interface",
    Profile = "default",
    AutoLoad = true,
    AutoSave = true,
    ToggleKey = Enum.KeyCode.RightShift,
    SessionKey = "__MY_INTERFACE",
})
```

| Option | Meaning |
| --- | --- |
| `Name` | Owned ScreenGui and diagnostic name. |
| `Adapter` | Optional injected runtime adapter, primarily for integration tests/advanced embedding. |
| `RequirePotassium` | Reject construction unless the captured adapter identifies as Potassium. |
| `SessionKey` | Environment key used to unload a prior matching instance; defaults to `__PONCHO`. Use a unique key per library, or `false` for isolated ownership without singleton replacement. |
| `ConfigFolder`, `ConfigNamespace`, `Profile` | Validated workspace-relative config folder, namespace and startup profile. |
| `AutoLoad`, `AutoSave` | Set either to `false` to disable that automatic config behavior. |
| `ToggleKey` | Global visibility binding. Defaults to RightShift. `ui:SetToggleKey(binding)` changes it later. |
| `Appearance`, `Theme`, `Preset`, `Style` | Initial semantic appearance, token patch, preset, and bounded layout/motion customization. |
| `Rain`, `RainOptions` | Legacy constructor compatibility fields. Rain is not used by the current intro presentation. |
| `Intro` | Intro presentation behavior; set false in embedded/test consumers that should not show startup UI. |
| `DisableAnimations` | Manual motion override at construction; `true` forces animations off regardless of platform preference. |
| `RespectReducedMotion` | Defaults to `true`; follows `GuiService.ReducedMotionEnabled` when available. Set `false` to opt out of that system preference. |

Normal construction may replace a previous instance at the same session key. It never deletes an arbitrary GUI or owns unrelated game state. `ui:Unload()` is the normal, idempotent teardown.

## Build a window and content tree

```lua
local window = ui:CreateWindow({
    Id = "main",
    Title = "My interface",
    Size = UDim2.fromOffset(760, 620),
    Navigation = "Sidebar",
})
local tab = window:Tab({Name = "Controls"})
local section = tab:Section({Name = "General", Columns = 2, Collapsible = true})
local child = tab:SubTab({Name = "Advanced"})
local childSection = child:Section({Name = "Options"})
```

`CreateSubWindow(options)` creates another library-owned window. `CreateWindow` and subwindow options include:

- `Id` (stable persistence/identity key), `Name`, `Title`.
- `Size` and `Position` (`UDim2`); omitting Position allows safe initial placement.
- `MinimumSize` (`Vector2`), `Navigation = "Sidebar" | "Tabs"`, `SidebarWidth`.
- `Visible`, `ToggleKey`, `WindowControls = "TrafficLights"` (optional legacy dots).
- `BackgroundTransparency`, `AvoidGui`, `AvoidPadding` for backing opacity/cooperating-layout placement.
- `ConfirmClose`, `CloseBehavior`, `OnClose`, and `ShowExpand` (also accepts `Maximize`/`Expand`).

Sidebar layout connects child tabs with a tree stem/branches and separate text-sized selection pills. Narrow widths fall back to tabs. `window:SetNavigation(mode)`, `window:SetVisible(visible, instant)`, `window:SetMinimized(minimized, instant)`, `window:RestoreMinimized(instant)`, `window:SetExpanded(expanded)`, `window:SetBackgroundTransparency(value)`, `window:Fit()`, `window:Focus()`, `window:Serialize()`, `window:Restore(record)` and `window:Destroy()` manage the actual window state.

Section options: `Name`, `Columns` (1–3, capped by available width), `Collapsible`. A widget may also request a `Column`; placement adapts if the available width cannot support the requested columns. Use one-column sections for long text/input and component galleries.

## Shared widget options and handle contract

Every widget accepts the applicable subset of:

- `Name`, unique optional `Flag`, `Default`, `NoConfig`, `Disabled`, `Tooltip`, `Callback`, `Height`, `ControlWidth`.
- `Tooltip` text is revealed only from the explicit information `i`; `SetTooltip(text)` updates it. Ordinary row hover never opens the description.
- Value widgets call `Callback(value, handle)` and each `handle:OnChanged(callback)` subscriber with committed values. `Set(value, true)` updates value/flag state silently and calls neither notification path.
- Button and Keybind callbacks intentionally use different contracts; see their sections below.
- Most value handles expose `Get()`, `Set(value, silent)`, `Serialize()`, `Validate(value)`, `OnChanged(callback)`, `SetVisible(boolean)`, `IsVisible()`, `SetEnabled(boolean)`, `SetTooltip(text)`, `Refresh(width)`, and `Destroy()`. Specialized controls add methods below. `Set` returns `true` or `false, reason` when validation rejects a value.
- `DependsOn(flag, expected)` hides/disables eligibility based on exact values or a predicate; omit expected for `true`. `ClearDependencies()` removes those observers.
- `NoConfig = true` excludes transient presentation state from profile serialization.

### Toggle

`section:Toggle({Name, Flag, Default, Keybind, Binding, Mode, Tooltip, Callback, ...})`

`Default` is boolean. The optional key/mode changes the toggle via the shared dispatcher. Use `SetKeybind(binding)`, `SetMode(mode)`, `GetBinding()`, `GetMode()`, and `Capture()` to manage bindings. Supported Toggle/Keybind widget modes are `Toggle`, `Hold`, `Always`, and `Disabled`; the lower-level dispatcher also has `Press` mode.

### Button

`section:Button({Name, Text, Callback, HoldDuration, DoubleAction, ...})`

`HoldDuration` adds a timed progress wash; release/cancel does not invoke the callback early. `DoubleAction = {Window = seconds, Callback = fn}` opts into a two-click action window; otherwise clicks perform the single callback. Buttons are action-only: a completed action calls `Callback(handle)`, and a completed double action calls `DoubleAction.Callback(handle)`, not `Callback(value, handle)`. `handle:Activate(elapsed)` is the programmatic activation seam and is independent of pointer occlusion; `Set(..., silent)` does not activate the button. Pointer-triggered actions still check frontmost eligibility.

### Slider

`section:Slider({Name, Flag, Min, Max, Step, Decimals, Suffix, Percent, Default, ...})`

Aliases `Minimum`/`Maximum` are accepted. `Min`/`Max` default to 0/100, `Step` defaults to 1, decimal display is derived from the step unless `Decimals` is set, and `Percent = true` supplies `%` unless an explicit `Suffix` is given. `Set(number, silent)`, `SetFromPosition(point)`, and `GetAlpha()` are useful programmatic seams. Values update synchronously; drag visuals grow only while captured.

### Dropdown

`section:Dropdown({Name, Flag, Options, Default, Multi, Search, ...})`

Use `Multi = true` (alias `MultiSelect`) for a list of selected values; every value must occur in `Options`. `Search = true` explicitly adds a filter field. Plain dropdowns unfold directly from their field without a separate header/search shell. Runtime option updates use `SetOptions(values)`, `Add(value)`, and `Remove(value)`; `Open()`/`Close()` control the owned popup.

### ColorPicker

`section:ColorPicker({Name, Flag, Default, ...})`

Accepts Roblox `Color3`, `#RGB`/`#RRGGBB`, or normalized `{R, G, B, A}` channel tables (alpha defaults to 1). The standard UI is the radial HSV wheel with saturation/value/alpha adjustment and a visible hex field; the RGB channel and alpha editors are expandable. `GetColor()` returns Roblox `Color3`; `Get()` returns the normalized RGBA record. `SetHSV(hue, saturation, value, alpha?, silent?)` and `SetWheelPoint(screenPoint, silent?)` are available for programmatic picker control; the wheel-point method requires the popup to be open.

### Keybind

`section:Keybind({Name, Flag, Default, Binding, Mode, Callback, ...})`

Accepts keys, supported mouse buttons, and modifier chords through the common parser. `Capture()` listens for a replacement binding; Escape/focus loss/timeout cancels without losing the previous binding, and Backspace clears. `Callback(active)` receives the boolean active state from dispatcher input, while `handle:OnChanged(callback)` reports committed binding/mode edits as `(canonicalBindingLabel, handle)`. `Set`, `SetKeybind`, and `SetMode` accept `silent`; when true, their programmatic binding updates suppress those change notifications. `GetBinding()`, `BindingSpec()`, `GetMode()`, `SetKeybind(value)`, `SetMode(mode)`, and `Clear()` are the supported methods. Never serialize a display label in place of the canonical binding.

### Input, Label, Warning

- `Input` accepts `Default`, `Placeholder`, `MultiLine`, `MaxLength` (default 2048), and optional `Validate(text) -> boolean [, reason]`. The validator decides whether the submitted string is accepted; it does not transform it.
- `Label`: `Text`, optional wrapping `Height`; labels can use `Tooltip` without making the whole row hover-triggered.
- `Warning`: the label-style warning surface with semantic warning treatment.

## Style and appearance

```lua
ui:SetAppearance("Nord")
ui:SetTheme({Accent = "#8FB9E8"})
ui:SetStyle({
    Density = "Comfortable",
    CornerRadius = 14,
    BorderIntensity = 0.65,
    ControlBorders = false,
    BackgroundTransparency = 0.15,
    Scale = 1,
    AnimationSpeed = 1,
    RespectReducedMotion = true,
    DisableAnimations = false,
})
local palette = ui:GetTheme()
```

Appearance presets: Poncho, Mono, Graphite, Slate, Sky, Warm, Obsidian, Paper, Nord, Rose, Crimson, Forest, Amber and Violet; `Classic` is a compact Mono-style alias. Style bounds are validated/clamped: density Compact/Comfortable, radius 0–16, border intensity 0–1, opacity 0–1, scale 0.65–1.5, animation speed 0.25–3. `RespectReducedMotion` controls opt-in platform preference tracking; `DisableAnimations` is the manual override. `SetTheme` imports semantic token patches atomically; `GetTheme` returns the exported semantic palette. Settings exposes the same appearance, geometry, opacity, color and motion controls.

## Profiles and metadata

- `SaveConfig(profile?)`, `LoadConfig(profile?)`, `ApplyConfig(values)`, `SetAutoload(profile)`, `ClearAutoload()`, `CopyConfig()`, and `ImportConfig(text)` operate on the configured workspace profile store.
- Config writes are validated/read back; profiles use a versioned bounded JSON envelope. Names/paths are not arbitrary filesystem paths.
- `ImportConfig` validates values before applying them and attempts to restore previously applied widgets after a later failure. Restoration is not guaranteed for custom widgets: if one rejects its old value, the failure reason includes `rollback incomplete` and live values may need inspection.
- `GetFlag(flag)` returns a live widget value or cached loaded value when available. `GetWidget(flag)` can be nil if not registered. `SetFlag(flag, value, silent)` requires a live widget and validates through it. `OnFlagChanged(flag, callback)` can be subscribed before registration and returns a disconnectable handle.
- Window geometry, theme/appearance and supported library metadata are serialized with values. Custom persistent widgets must implement the documented `Get`/`Set`/`Validate`/serialization behavior; use `NoConfig = true` for stateless previews.

## Search, notices, scopes, diagnostics and motion

- `Search(query)` returns ranked matching widgets; `OpenCommandPalette(options)` opens titlebar-origin search and routes selection to the owning page/control.
- `Notify(options)` creates status-colored notification cards. `Position` accepts `TopLeft`, `TopCenter`, `TopRight`, `Left`, `Right`, `BottomLeft`, `BottomCenter`, or `BottomRight`; placement avoids visible library windows, minimized restore handles, and floating extras. The newest fitting entries remain visible while overflow entries wait with their duration paused; when no toast fits, the whole stack waits until a clear region opens. `Confirm(options)` and `Warn(options)` are owner-centered choice surfaces; `Warn` calls its continuation only on explicit confirm.
- `CreateScope()` and `OnUnload(callback)` attach caller-owned resources to deterministic teardown.
- `RegisterWidget(name, constructor)` enables a custom factory. `section:Widget(name, options)` constructs it; return a handle with `Root`, `Refresh(width)`, and `Destroy()`. Construction failure rolls back the failed widget's owned resources.
- `RegisterContextAction(name, callback, {AppliesTo = predicate})` returns an idempotent unregister handle.
- `Capabilities()`, `Snapshot()`, and `Layout:Snapshot()` provide bounded diagnostics. They do not include executor environment dumps or private network identity.
- Motion APIs: `Animate(target, goals, duration, options)`, `Sequence(steps)`, `Spring(target, property, value, options)`, `Parallax(target, options)`, and `Orbit(viewport, model, options)`. Viewport orbit is manual by default (pointer drag and wheel zoom); continuous rotation requires `AutoRotate = true`. Returned handles expose cancellation/stop cleanup; do not write competing direct-motion loops on top.
- Extras: `SetCursor`, `CreateWatermark`, `CreateKeybindList`, `CreateDevTools`, `CreateImage`, `CreateAudio`, `CreateViewport`; see [COMPONENTS.md](COMPONENTS.md) for ownership, import limits and exact methods.

## Not part of this API

No remote execution, game remotes, combat automation, script hooks, input synthesis, arbitrary code evaluation, remote media scraping, or world mutation. The API is a UI/persistence/presentation layer. Unsupported executor features return an explicit reason.
