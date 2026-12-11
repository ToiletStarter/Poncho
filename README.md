# Poncho

## Quick start: one-line demo

For the full numbered component catalogue, copy `dist/Poncho.luau` and `examples/Model.luau` into the Potassium workspace folder `PonchoDemo-Polish-v3/` as `Poncho.luau` and `Model.luau`. Run this single line in Potassium:

```lua
local e=getgenv(); e.__PONCHO_MODEL_BUNDLE_PATH="PonchoDemo-Polish-v3/Poncho.luau"; e.__PONCHO_MODEL_BUNDLE_HASH="e127a4fbdefb0275a38d70fffc413b000c6c31d334a2530e1874d929be9d690d"; loadstring(readfile("PonchoDemo-Polish-v3/Model.luau"))()
```

The demo opens on Catalogue and keeps the UI available for browsing. To build your own interface, import the library in one line and use the builder API:

```lua
local Poncho = loadstring(readfile("PonchoDemo-Polish/Poncho.luau"))()
local ui = Poncho.new({Name = "My UI", RequirePotassium = true})
local window = ui:CreateWindow({Title = "My UI"})
local section = window:Tab({Name = "Main"}):Section({Name = "Controls"})
section:Toggle({Name = "Enabled", Default = false})
```

The current source bundle hash is `e127a4fbdefb0275a38d70fffc413b000c6c31d334a2530e1874d929be9d690d`. The last verified live preview was the earlier `PonchoDemo-Polish-v2` generation (92 samples, 145 widgets, 21 palette tokens) on the approved baseplate; its layout readback showed the floating panels clear of the main window and the cursor above Poncho-owned UI. The current bundle has passed local CI but was not staged or executed: the attached Potassium client had switched away from the approved baseplate, so live work stopped. Screenshot capture on the prior preview failed with `no window for process RobloxPlayerBeta`; current-generation pixels and physical input remain unverified. PR #1 remains open; no release or LICENSE is published.

## 2.1 release-candidate architecture

Poncho is a Potassium-oriented Luau UI library with 20 modular source modules and a deterministic one-file distribution. Develop in `src/`; distribute only `dist/Poncho.luau`. PR #1 remains open and unmerged. Local, remote, native and visual acceptance are tracked separately in [development status](docs/STATUS.md) and [verification](VERIFICATION.md).

The default is a 440 × 660 portrait window with neutral near-black surfaces, off-white text, Builder Sans medium/semibold typography, restrained borders, rounded controls and compact monochrome window controls. All 14 palettes are listed under [Appearance](docs/API.md#style-and-appearance). RightShift is the default visibility binding and Ctrl+P opens titlebar control search. Physical RightShift acceptance remains a separate final gate; dispatcher-only checks do not certify it.

## Load one file

```lua
local Poncho = loadstring(readfile("Poncho.luau"))()
local ui = Poncho.new({Name = "Poncho", ConfigNamespace = "my_interface"})
local window = ui:CreateWindow({Id = "main", Title = "Poncho"})
local main = window:Tab({Name = "Main"})
local section = main:Section({Name = "Controls", Columns = 2})

section:Toggle({Name = "Enabled", Flag = "enabled", Default = false, Callback = function(value)
    print("Enabled", value)
end})
section:Slider({Name = "Amount", Flag = "amount", Min = 0, Max = 100, Default = 35, Suffix = "%"})
section:Dropdown({Name = "Mode", Flag = "mode", Options = {"Balanced", "Minimal", "Detailed"}, Default = "Balanced", Search = true})
section:ColorPicker({Name = "Accent", Flag = "accent", Default = "#F2F2F5"})
section:Button({Name = "Notification", Text = "Send", Callback = function()
    ui:Notify({Title = "Poncho", Text = "The callback ran.", Duration = 4})
end})
ui:CreateSettings(window:Tab({Name = "Settings"}))
```

Use the one-argument `loadstring` form above. No remote loader, asset pack, external package, or module folder is needed by the recipient.

## Lifetime and ownership

One library owns its services and windows. Windows own tabs, tabs own sections, sections own widgets, and widgets own their input bindings, captures, popups, and connections. Registries are indexes, not competing destruction owners.

`ui:Unload()`, `window:Destroy()`, `tab:Destroy()`, `section:Destroy()`, and `widget:Destroy()` are idempotent. Re-executing `Poncho.new()` unloads the previous `getgenv().__PONCHO` session. Use these APIs instead of deleting arbitrary GUI descendants.

Motion and timers share one on-demand Heartbeat runtime. It disconnects when no jobs remain. Callback dispatch and Roblox's native tween service are separate from that motion clock. The library does not alter the camera used for gameplay, world geometry, combat, remotes, or anti-cheat state.

## Controls

Handles expose `Set(value, silent)`, `Get()`, `OnChanged(callback)`, `SetVisible(bool)`, `SetEnabled(bool)`, `SetTooltip(text)`, and `Destroy()`. Setters return `false, reason` on invalid input. `silent = true` suppresses the control's change notification/callback, while still updating its value and configuration state. Flags must be unique within the library.

- Toggle: boolean state, optional `Keybind`, editable keybind/mode through right-click.
- Button: `Callback`, optional `HoldDuration`, or `DoubleAction = {Window = 0.28, Callback = ...}`. The single action waits for the double-click window; both actions do not fire together. `Activate()` exercises the same action logic programmatically.
- Slider: `Min`, `Max`, positive `Step`, `Decimals`, `Suffix`, and numeric entry. Values are finite, snapped and clamped. Equal endpoints are supported.
- Dropdown: `Options`, `Default`, `Search`, and `Multi`. `Open()`, `Close()`, `SetOptions(list)`, `Add(value)`, and `Remove(value)` are available. Invalid selections are rejected and multi-values are deduplicated.
- ColorPicker: radial HSV wheel, saturation/value/alpha tracks, an immediately visible hex entry, expandable RGB/alpha controls, selection markers and preview. Accepts `Color3`, `#RGB`, `#RRGGBB`, or `{R, G, B, A}` with normalized channels. `Get()` returns the normalized record; `GetColor()` returns `Color3`.
- Keybind: activation semantics described below.
- Input: `Placeholder`, `MultiLine`, `MaxLength`, and `Validate(text) -> valid, reason`.
- Label / Warning: wrapping text with status/error roles; not duplicate labels over a second title.

`Columns` is an upper limit. Sections collapse to fewer columns when the measured width cannot accommodate controls. Labels and value containers are independent; narrow fields stack instead of spilling outside the section. Long values truncate deliberately rather than drawing over adjacent controls.

## Custom widgets

Register a factory with `ui:RegisterWidget(name, factory)` and construct it with `section:Widget(name, options)`. The factory receives `{Library, Container, Section}` and must return a table with a GUI `Root`, `Refresh(width)`, and `Destroy()` methods. Return the actual handle, not nil or a raw Instance.

Factory execution, handle validation, registration, and initial layout form one transaction. On failure, adopted section resources and newly created roots inside the library-owned Layer are cleaned up, registry entries are rolled back, and pending profile values are preserved. Custom-construction rollback covers roots elsewhere in that Layer as well as section columns, without deleting preexisting siblings. It does not scan or roll back unrelated game UI. Adopt external resources into an ownership scope before operations that can fail; arbitrary untracked connections cannot be recovered automatically.

Poncho wraps custom teardown so direct or section destruction unregisters the handle and flag without calling private methods. The factory's destructor must still release its own non-GUI resources. Stateful custom widgets must implement the normal value/validation/serialization APIs; use `NoConfig = true` for handles without persistent values.

## Keybinds

```lua
local bind = section:Keybind({
    Name = "Preview hold",
    Flag = "preview_binding",
    Default = Enum.KeyCode.G,
    Mode = "Hold",
    Callback = function(active)
        print("Active", active)
    end,
})
bind:SetKeybind({Key = Enum.KeyCode.K, Modifiers = {Enum.KeyCode.LeftControl}})
bind:SetMode("Toggle")
```

`Toggle` changes state on a genuine press. `Hold` activates on press and releases on key-up, focus loss, disabling, rebinding, or destruction. `Always` is active without needing a key; `Disabled` never activates. Processed input and text focus suppress normal activation without swallowing a required hold release. `ui:CreateKeybindList()` shows each eligible binding's name, chord/key, mode, and live ON/OFF state in an owned overlay.

- Left-click a keybind field to capture; right-click for capture, mode, clear, and value actions.
- Escape cancels capture. Backspace/Delete clears it. A capture times out after eight seconds.
- Modifier keys can form chords; ordinary shortcuts are suppressed during capture.
- `Get()` returns a display label; `GetBinding()` returns the parsed Enum/chord. Use `Serialize()` / `BindingSpec()` for configuration, not a hand-built display string.
- `OnChanged` reports binding edits; the construction `Callback` reports activation state.
- Conflicts are reported, not silently reassigned.
- `ui:SetToggleKey(binding)` changes the actual global visibility key. The settings menu-key control is wired to that API.

## Windows, navigation, and popups

Windows have `Tab`, `CreateSubWindow`, `SetVisible`, `SetMinimized`, `SetExpanded`, `Focus`, `Serialize`, `Restore`, and `Destroy`. `Id` provides a stable persistence key; otherwise Name/Title is used. Startup `Position` follows the original centered-position convention; saved geometry stores the resolved top-left position.

The triangle grip has a larger transparent hit area. Resizing keeps the top-left corner fixed and converts pointer delta by the effective UI scale. Dragging owns one input gesture and interpolates toward one target instead of creating a tween per mouse movement. Release outside the control or focus loss ends the gesture. Minimize hides the entire window, preserves geometry and offers an owned restore handle; it does not leave a rolled-up titlebar.

`tab:SubTab({Name = ...})` creates an independently owned subsection. Direct tab sections and the selected subtab are laid out without overlapping navigation. Tabs use measured widths, horizontal overflow and one shared active indicator. Focus changes do not flatten descendant ZIndex values.

Only one popup is active. It flips/clamps to the viewport, closes on outside-click/Escape, and is destroyed with its owner. Tab changes, hiding, profile switches, and unload close owned popups. Search results and pins navigate to the actual owning window/tab/section/control.

## Appearance and motion

```lua
ui.Theme:SetPreset("Sky")
ui:SetTheme({Accent = "#85D6FF", TextStrong = "#F8F8FB"})
ui:SetStyle({Density = "Compact", CornerRadius = 10, BorderIntensity = 0.8, Scale = 1.1, AnimationSpeed = 1, DisableAnimations = false})
```

Style bounds: scale 0.65–1.5, radius 0–16, border intensity 0–1, motion speed 0.25–3. Viewport containment can lower the effective window/popup scale on constrained displays. Popups, notifications and tooltip sizing use the master scale as well as windows.

```lua
ui:Animate(frame, {Rotation = 1}, 0.2)
local spring = ui:Spring(frame, "Rotation", 0, {Stiffness = 180, Damping = 24})
local sequence = ui:Sequence({
    {Target = frame, Goals = {Rotation = 2}, Duration = 0.12},
    {Wait = 0.1},
    {Target = frame, Goals = {Rotation = 0}, Duration = 0.16},
})
sequence:Cancel()
local parallax = ui:Parallax(frame, {Range = 4, Rotation = 1})
parallax:Disconnect()
local orbit = ui:Orbit(viewportFrame, model, {Distance = 4})
orbit:Stop()
```

Springs support scalar, Vector2, Vector3, Color3 and UDim2 values. Each native tween owns its complete goal set: an overlapping replacement cancels that composite tween as a unit. Use separate `Animate` calls for properties that need independent cancellation; springs are property-scoped. External replacement cancels an owning sequence. Sequences cancel their current waits/tweens and do not run later callbacks after cancellation; callback failure cancels the sequence, records `controller.Error`, and reaches the runtime error sink. Parallax restores its owned position/rotation; Orbit preserves caller-owned models/cameras and removes only its created camera/clone. `ui:Orbit` is manual by default: drag the preview to rotate and use the wheel to zoom; set `AutoRotate = true` only when continuous rotation is wanted.

The centered loader is rain-free, with a dark textured progress track, white fill and simulated 2D light spill. Duration mode is presentation, not fabricated measured work. Use `PlayIntro({Manual = true})`, `SetIntroProgress(value, text, instant)` and `FinishIntro()` for actual progress; reduced motion is supported.

Notifications use a black surface, inset white duration rail, and a fixed red dismiss button. Normal entries are capped at three; priority entries bypass that cap. `Duration = 0` makes a notification persistent until dismissed. Toast height follows its text rather than clipping every message into a fixed-height card. Toasts choose a clear viewport position around visible Poncho windows, minimized-window restore handles and floating extras. When the stack exceeds available space, the newest fitting entries are shown and older entries wait with their duration paused; when no toast fits at all, the whole stack waits until space opens.

## Configuration and settings

Profiles live under `<ConfigFolder>/<ConfigNamespace>/<profile>.json`; defaults are `Poncho/<placeId>/default.json`. Profile/namespace/folder validation rejects unsafe paths and Windows reserved names rather than silently rewriting them.

Files use `{SchemaVersion = 2, Values = {...}, Metadata = {...}}`. Legacy plain-value tables and v1 envelopes are accepted; malformed/future-schema/oversized/deep/cyclic data is rejected. Saving verifies the exact read-back, not just file existence. Widget validation and serialization are protected before application; post-set serialization/getter failures use the same rollback path as rejected setters and never leave the library stuck in `Applying`. Save/export likewise return explicit serialization failures. If a custom setter itself rejects restoration, application explicitly reports incomplete rollback and reads back surviving state instead of claiming atomic restoration. A failed pending save prevents profile switching.

- `ui:SaveConfig(name)` saves and selects a profile.
- `ui:LoadConfig(name)` validates then applies it.
- `ui:SetAutoload(name)` selects the startup marker independently of the active editing profile. Later saves preserve that choice while its profile exists; if it was deleted, the next successful save repairs the marker to the newly saved active profile. No marker is created after an explicit autoload disable.
- If the profile write succeeds but a required autoload-marker update fails, `ui:SaveConfig` returns `false` with an explicit partial-save reason. The already written profile is retained rather than claiming the whole operation succeeded.
- `ui:ClearAutoload()` clears the marker and prevents later saves in the same session from re-enabling it.
- A fresh execution still follows its `AutoLoad` constructor option; `AutoLoad = false` skips initial loading.
- `ui:CopyConfig()` exports the current flat values as JSON.
- `ui:ImportConfig(jsonText)` imports flat value JSON without needing a clipboard-read global. Calling it without text uses clipboard read when available.
- `ui.Config:Duplicate(source, destination)`, `List()`, and explicit `Delete(name)` are available.

`ui:CreateSettings(tab)` builds real save/load/duplicate/reset/delete-confirmation/autoload/import/export controls plus palette, density, radius, borders, scale, motion, keybind, search and resource diagnostics. Import uses an actual JSON entry dialog, so missing executor clipboard-read support is not presented as a working paste operation. Context actions likewise provide a validated value editor when direct paste is unavailable.

`ui:Capabilities()` reports clipboard/file/parenting capabilities. `ui:Snapshot()` reports owned windows/widgets/flags/pins/popups/bindings/theme bindings, shared runtime counts and bounded errors. Neither method reports machine/network identifiers.

## Development and verification

```text
python tools/bundle.py
python tools/verify_bundle.py
python -m unittest discover -s tests -p test_bundle.py
python tools/build_tests.py
```

Compile every source/test and both generated files with a native Luau compiler, for example `lc.exe --null <absolute-native-path>` on this Windows development host. This is a syntax/bytecode gate, not a claim that Roblox strict typechecking passed.

Stage `dist/Poncho.luau`, `dist/PonchoContracts.luau`, `tests/smoke.luau`, and `tests/visual.luau` into the Potassium workspace. Set a unique `getgenv().__PONCHO_TEST_RUN`, run through `xpcall(..., debug.traceback)`, and read that run's JSON result file. A dispatch exit code, old marker file, or empty console is not a test pass.

- Contract suites exercise the real Luau modules and real Roblox UI/value/tween instances. Config transport is an explicitly isolated in-memory filesystem/clipboard fixture.
- The separate native smoke exercises actual executor file writes/read-back, autoload, reload, multiple windows, animations, root counts and shared-clock teardown.
- The showcase is a UI-only interactive consumer; its controls change its preview, styles, state or verified persistence actions, not gameplay.
- Programmatic input/resize harness checks are not physical-pointer E2E evidence.
- Pixel-level acceptance requires a captured Roblox window. If host capture reports no window, visual acceptance remains blocked; source/geometry tests cannot turn that into a visual pass.

See `TODO.md` for the acceptance checklist and `VERIFICATION.md` for the latest verified generation and remaining release gates. A numerical design score is not substituted for those gates.

## 2.1 developer API

```lua
local ui = Poncho.new({Name = "Poncho", Appearance = "Graphite", RequirePotassium = true, SessionKey = "__MY_INTERFACE"})
local window = ui:CreateWindow({Id = "main", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 620)})
local section = window:Tab({Name = "Controls"}):Section({Name = "Values", Columns = 2})
section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
local amount = section:Slider({Name = "Amount", Flag = "amount", Min = 0, Max = 100, Default = 35})
amount:DependsOn("enabled")
ui:SetFlag("enabled", true)
local current = ui:GetFlag("amount")
local subscription = ui:OnFlagChanged("amount", function(value)
    print(value)
end)
subscription:Disconnect()
```

- `GetWidget(flag)` returns the live handle or nil; `GetFlag(flag)` returns a live value or cached loaded/config value (possibly nil); `OnFlagChanged(flag, callback)` may subscribe before registration; `SetFlag(flag, value, silent)` requires a live registered widget and rejects unknown flags. Getters preserve the widget's live value type, not a Toggle's persisted keybind envelope.
- `DependsOn(flag, expected)` accepts an exact value or predicate, defaults to `true`, and ANDs multiple dependencies. Internal updates include silent setters and profile commits. Destroying a source flag reevaluates dependents. `ClearDependencies()` removes the observer and restores the caller's explicit visibility choice.
- `CreateScope()` creates a child cleanup scope. Give it connections, tasks or handles; manual destruction and library unload both release it. `OnUnload(callback)` registers owned cleanup and returns its scope.
- `SessionKey` defaults to `__PONCHO`; distinct keys isolate independent consumers. `SessionKey = false` explicitly disables singleton replacement. Do not delete arbitrary GUI roots instead of unloading their owners.
- `RegisterContextAction(name, callback, {AppliesTo = predicate})` returns an idempotent removal token. Adopt it into a scope. Unregistration closes the stale popup, and callback/filter errors reach library diagnostics.
- `SetAppearance` selects a coherent palette/density/radius/border preset from Poncho, Mono, Graphite, Slate, Sky, Warm, Obsidian, Paper, Nord, Rose, Crimson, Forest, Amber or Violet (`Classic` aliases compact Mono). `SetTheme` and `SetStyle` remain individually available. Theme imports validate the entire patch, skip unchanged values and deliver one `Theme.Changed` notification per batch; a batch notification has no single role name.
- `window:SetNavigation("Sidebar" | "Tabs")` reuses the same tabs/pages and preserves selection. Sidebars fall back to tabs at narrow widths. Navigation is included in window persistence.
- `WindowControls = "TrafficLights"` opts into the older colored dots; compact monochrome controls are the default.
- Labels and warnings without an explicit `Height` use wrapped text measurement. `SetTooltip` refreshes the current tooltip immediately.
- `ui:Asset("Poncho/icons/logo.png")` returns `ok, contentIdOrReason` through Potassium's local asset API. Remote, absolute and traversal paths are rejected; assets are not downloaded implicitly.
- `Capabilities()` reports executor/version and optional UI-related capabilities. Existence does not imply that a particular operation is permitted. Missing clipboard read uses a real text editor rather than a fake paste button.
- `Layout:Snapshot()` exposes bounded measurement-cache work. Preset changes batch observer work; this is not an FPS claim.

Run `examples/Showcase.luau` with `Poncho.luau` in the executor workspace. It demonstrates real UI state, profiles, search, navigation, bindings, conditional controls, notifications and motion without gameplay mutations. For full visual critique, `examples/Model.luau` is the single-column numbered component catalogue with Palette tokens, Navigation, Settings and Critique notes pages. The Model reads `getgenv().__PONCHO_MODEL_BUNDLE_PATH` (default `poncho-model/Poncho.luau`); the one-line Potassium demo command and staging layout are at the top of this README.

## Current QoL components

Descriptions are information-i-only; normal option/row/control hover does not open them. Hover changes contrast without moving buttons. Sliders grow the drag thumb, timed buttons use a warm sandy hold wash with a readable progress caption, and dropdowns unfold by clipped height from the field. Sidebar selection uses separate text-sized parent/child pills with tree connectors, never an enclosing group bubble.

All palettes are available through Settings and `SetAppearance`: Poncho, Mono, Graphite, Slate, Sky, Warm, Obsidian, Paper, Nord, Rose, Crimson, Forest, Amber and Violet. Settings also edits background transparency, accent/window colors, density, radius, border intensity, scale and motion. `Classic` remains a compact appearance alias.

Owned extras are available through `SetCursor`, `CreateWatermark`, `CreateKeybindList`, `CreateDevTools`, `CreateImage`, `CreateAudio` and `CreateViewport`. Image/Viewport also support `section:Widget("Image" | "Viewport", options)`. The component model enables the black/white cursor and demonstrates every extra.

Images/audio accept permitted Roblox IDs and workspace-local files. Direct HTTP/YouTube/HTML links fail explicitly; no media scraping or fake playback is provided. Audio stops on hide, failed reload and destruction. Preview imports clone explicit player Characters/Models/BaseParts, strip scripts, cap descendants and sanitize physics without changing source/world/gameplay cameras.

Confirmation centers on its owner GUI with owner-sized dimming and rounded red/green hoverable buttons. `Warn(options)` requires explicit acceptance before its callback. Notifications use separated rounded bubbles and semantic warning/caution icons. `BackgroundTransparency` controls the window backing. Watermarks and keybind lists avoid visible Poncho windows, minimized restore handles and one another, adapting to window movement and resize; toasts follow the same unobstructed-area policy. When no safe area exists, floating panels or toasts wait hidden and return when space opens. Window placement only avoids cooperating rectangles or explicit `AvoidGui`, not arbitrary script hooks.

Read the [detailed API reference](docs/API.md), [theming and tokens](docs/THEMING.md), [component APIs and limits](docs/COMPONENTS.md), [Potassium adapter compatibility](docs/POTASSIUM.md), [portable CI and evidence levels](docs/TESTING.md), and [current acceptance status](docs/STATUS.md).

## Reproducible local gate

```text
python tools/bundle.py
python tools/build_tests.py
python tools/ci.py --require-compiler
```

Both builders support read-only `--check`. The verifier checks exact generated body equality, not only module names. Missing requested contract files and unknown suite names fail closed. `check.py` runs offline behavior, bundle-tool tests, source-boundary scans and native compilation, writes a per-generation JSON report, and fails if the source changed during the run. Live acceptance remains a separate step with a fresh run ID and matching staged hashes.