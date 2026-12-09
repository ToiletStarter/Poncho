# Themes, tokens and visual customization

Poncho separates semantic colors from layout/motion style. Change a semantic role through `SetTheme` rather than recoloring individual library-owned descendants. Custom widget code can bind its own GUI node and scope cleanup to the library.

## Presets and application

```lua
ui:SetAppearance("Graphite")
ui:SetTheme({Accent = "#D8BAFF", AccentSoft = "#382D48"})
ui:SetStyle({
    Density = "Comfortable",
    CornerRadius = 12,
    BorderIntensity = 0.7,
    ControlBorders = true,
    BackgroundTransparency = 0.12,
    Scale = 1,
    AnimationSpeed = 0.85,
    RespectReducedMotion = true,
    DisableAnimations = false,
})
local tokenColors = ui:GetTheme()
```

Presets: Poncho, Mono, Graphite, Slate, Sky, Warm, Obsidian, Paper, Nord, Rose, Crimson, Forest, Amber, Violet. `Classic` selects compact Mono-style geometry. `SetAppearance` updates both a coherent palette and the preset's density/radius/border baseline; `SetTheme` then applies per-role color overrides. The settings panel includes preset selection, accent/window color editing, opacity, density, corners, borders, master scale, motion speed, a Roblox reduced-motion preference opt-out and a separate manual reduced-motion override.

`SetTheme(patch, instant?)` accepts a role-to-Color3-or-hex map. The full patch is validated before any role changes; a rejected role does not partially recolor the library. Unchanged values are skipped. Observers receive one `Theme.Changed` event after a batch: for a single role, `(roleName, color)`; for a multi-role import, `(nil, changedRoleMap)`.

## Semantic role inventory

| Role | Intended meaning |
| --- | --- |
| `Window` | Main window/backing surface |
| `Surface` | Base card/control surface |
| `SurfaceRaised` | Raised card, button or input surface |
| `SurfaceHover` | Stationary hover/secondary surface |
| `Stroke` | Low-emphasis outline |
| `StrokeStrong` | Strong boundary/selected outline |
| `Accent` | Primary selection/progress/toggle accent |
| `AccentSoft` | Soft accent fill/selected child surface |
| `AccentWarm` | Secondary warm accent |
| `Rain` | Legacy token; the current intro does not render rain |
| `Text` | Body copy |
| `TextStrong` | Heading/primary value |
| `TextMuted` | Supporting text |
| `TextDisabled` | Disabled text/control content |
| `Success` | Successful state |
| `Warning` | Caution/warning state |
| `Error` | Error/destructive state |
| `Info` | Informational state |
| `Black`, `White` | Absolute neutral utility roles |
| `Transparent` | Transparent-color utility token |

Status roles remain semantic even in grayscale appearance presets; do not use warning/error colors as decorative accents.

## Bounded style values

| Style property | Accepted values |
| --- | --- |
| `Density` | `Compact` or `Comfortable` |
| `CornerRadius` | 0–16 |
| `BorderIntensity` | 0–1 |
| `ControlBorders` | Boolean |
| `BackgroundTransparency` | 0–1 |
| `Scale` | 0.65–1.5 |
| `AnimationSpeed` | 0.25–3 |
| `DisableAnimations` | Boolean |
| `RespectReducedMotion` | Boolean; defaults to true when the Roblox preference is available |

`RespectReducedMotion` follows `GuiService.ReducedMotionEnabled` when the engine exposes it; setting it to false opts out. `DisableAnimations` remains the separate manual override. The effective reduced-motion state is the manual override OR the enabled Roblox preference; ordinary motion speed does not override that state.

Unsupported property names and invalid types are ignored by `SetStyle`; use the documented property names and read values back through `ui.Style`/`ui.Flags`. Window-specific opacity can be set with `window:SetBackgroundTransparency(value)`; the library-wide default is `ui:SetStyle({BackgroundTransparency = value})`.

## Theme-bind custom widgets

```lua
local scope = ui:CreateScope()
local tile = Instance.new("Frame")
tile.Parent = container
scope:Give(tile)
scope:Give(ui.Theme:Bind(tile, "SurfaceRaised", "BackgroundColor3"))
```

`Theme:Bind(instance, role, property, override?)` immediately applies the current token and tracks the instance/property pair. An optional override replaces the token value for that binding. `Theme:Override(instance, property, value, instant?)` changes one tracked override; `Theme:Unbind(instance)` and `UnbindTree(root)` release bindings. Owned widgets should adopt the returned connection and destroy their own roots through their handle/scope.

Do not use `Theme:Bind` on unrelated game UI or mutate the underlying game palette. Poncho only guarantees style updates for bindings it owns.

## Persisted visual state

Appearance, token colors, supported style values and window geometry are configuration metadata/value state, not executor identity or device settings. `SaveConfig`/`LoadConfig` use the configured profile store; profile import is validated and transactional. A loaded color editor's value must not overwrite a separately saved theme palette with a constructor default—initialize theme metadata first, then let the value callback represent subsequent user edits.
