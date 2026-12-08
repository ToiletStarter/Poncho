# Poncho visual language

## Direction

Graphite dark-dashboard minimalism, adapted to compact interactive menus. The supplied CRM, contract, support and finance dashboards inform the neutral surface hierarchy, navigation, spacing and restrained accents. Compact game-menu references inform control density and right-click editing, not branding, assets or gameplay functionality.

This is an original visual system. It does not import proprietary Neverlose, Skeet, Bracket, Radix or Lucide assets, and it does not claim affiliation with those products.

## Rules

- Separate the window, section, control, hover and popup surfaces by luminance rather than bright colors or large shadows.
- Use medium body text, semibold section titles and muted—but readable—support text.
- Keep borders thin. Selected, focused and semantic/error states are different visual roles.
- Use one restrained accent for control state and navigation. Green/red are status and confirmation signals, not decorative window chrome.
- Keep hit areas larger than small visible marks. Compact cannot mean difficult to click.
- Use one spacing/radius/typography source; do not hand-style each control independently.
- Keep overview pages status-only. Every visible action in the showcase must do real work.
- Native GUI construction and geometry assertions are not pixel acceptance. Inspect a real captured Roblox frame before calling the appearance visually approved.

## Graphite palette

| Role | Value |
| --- | --- |
| Window | `#111214` |
| Section surface | `#191B1E` |
| Raised controls / popups | `#222429` |
| Hover | `#2C2F35` |
| Border | `#3C3F45` |
| Strong border | `#626873` |
| Accent | `#ECEEF2` |
| Selected soft fill | `#30343B` |
| Body text | `#D1D5DC` |
| Primary text | `#F4F6F8` |
| Muted text | `#A0A6B0` |
| Disabled text | `#6D737E` |

The neutral Poncho default is joined by Mono, Graphite, Slate, Sky, Warm, Obsidian, Paper, Nord, Rose, Crimson, Forest, Amber and Violet. Paper provides a complete light palette; status roles stay semantic. `Classic` appearance uses compact spacing and a smaller radius without pretending to reproduce another product.

`ui:SetAppearance("Graphite")` applies the palette, Compact density, radius 8 and restrained borders as one coherent choice. Individual colors and style values remain editable. Existing saved metadata and explicit constructor overrides follow the documented constructor/config order.

## Navigation

`Navigation = "Sidebar"` uses separate rounded highlights tightly around the active parent text and selected child text, connected by a vertical stem and horizontal branches. Never draw a bubble enclosing the whole group. Search opens from the titlebar magnifier, not a detached blank panel. Windows too narrow for sidebar plus usable content automatically use horizontal tabs. Expanding restores the requested sidebar mode without reconstructing controls. The navigation choice is serialized with window geometry.

`window:SetNavigation("Tabs")` keeps the original compact tab model. Both modes share the same tab/page objects, lifecycle, selected state, search targets and popup ownership.

Compact monochrome close/minimize/expand controls are the default. `WindowControls = "TrafficLights"` explicitly requests the older colored-dot chrome.

## Performance and motion

Theme imports validate before mutating and emit one observer update per transaction. Unchanged colors do not request redundant redraws. Text measurement uses a bounded 256-entry per-library cache keyed by content, size and weight. These are measured reductions in repeated work, not claimed FPS gains.

Drag, resize, TV pinch, page entry and popup reveal have separate owners. Hover changes color rather than translating/scaling buttons. Descriptions open only from information-i hover. Sliders enlarge on capture; holds illuminate a timed wash. Reduced motion remains available.

## Showcase

`examples/Model.luau` is the expanded numbered one-column catalogue with 92 specimens, 21 semantic tokens, enabled cursor, media/3D previews and developer tooling. Its current offline fixture passes; final live/pixel acceptance is pending. Popups are transient and open one at a time.

`examples/Showcase.luau` is an executable UI-only consumer, not a static dashboard mock. Its preview, bindings, dependent controls, search, theme, navigation, notifications, motion and persistence controls operate on real owned state. Runtime counters come from the library; no fabricated chart series or performance numbers are displayed.
