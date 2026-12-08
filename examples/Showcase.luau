local path = getgenv().__PONCHO_BUNDLE_PATH or "Poncho.luau"
local Poncho = loadstring(readfile(path))()
local ui = Poncho.new({Name = "Poncho", Appearance = "Graphite", ConfigNamespace = "showcase_v21", Intro = true, RequirePotassium = true})
local window = ui:CreateWindow({Id = "showcase", Title = "poncho", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 620)})
local overview = window:Tab({Name = "Overview"})
local session = overview:Section({Name = "Session", Columns = 2})
local engine = session:Label({Name = "Runtime", Text = "Potassium", Height = 66, NoConfig = true})
local resources = session:Label({Name = "Resources", Text = "Owned resources", Height = 66, NoConfig = true})
local persistence = overview:Section({Name = "Configuration"}):Label({Name = "Profile", Text = "Configuration status", Height = 62, NoConfig = true})
local libraryState = overview:Section({Name = "Library health"}):Label({Name = "Health", Text = "Bounded diagnostics", Height = 72, NoConfig = true})
local controls = window:Tab({Name = "Controls"})
local preview = controls:Section({Name = "Preview"}):Label({Name = "Preview state", Text = "Your control state appears here.", Height = 80, NoConfig = true})
local handles = {}
local state = {Held = false}
local function render()
    local enabled = handles.Enabled and handles.Enabled:Get() or false
    local amount = handles.Amount and handles.Amount:Get() or 35
    local mode = handles.Mode and handles.Mode:Get() or "Balanced"
    local text = handles.Text and handles.Text:Get() or "Make yourself comfortable."
    preview:Set(string.format("%s  /  %s  /  %d%%\n%s\nHold preview: %s", enabled and "Enabled" or "Disabled", mode, amount, text, state.Held and "active" or "idle"), true)
end
local values = controls:Section({Name = "Controls", Columns = 2})
handles.Enabled = values:Toggle({Name = "Preview enabled", Flag = "preview.enabled", Default = true, Keybind = Enum.KeyCode.F6, Tooltip = "Toggle this local preview. Right-click for binding and value actions.", Callback = render})
handles.Mode = values:Dropdown({Name = "Presentation", Flag = "preview.mode", Options = {"Minimal", "Balanced", "Detailed"}, Default = "Balanced", Search = true, Callback = render})
handles.Amount = values:Slider({Name = "Intensity", Flag = "preview.intensity", Min = 0, Max = 100, Default = 35, Suffix = "%", Callback = render})
handles.Amount:DependsOn("preview.enabled")
handles.Tags = values:Dropdown({Name = "Preview tags", Flag = "preview.tags", Options = {"Clean", "Compact", "Neutral", "Outlined"}, Default = {"Clean", "Neutral"}, Multi = true, Search = true, Callback = function(selected)
    ui:Notify({Title = "Preview tags", Text = #selected > 0 and table.concat(selected, ", ") or "No tags selected", Duration = 2})
end})
handles.Color = values:ColorPicker({Name = "Accent", Flag = "preview.accent", Default = "#ECEEF2", Callback = function(value) ui:SetTheme({Accent = Color3.new(value.R, value.G, value.B)}) end})
handles.Hold = values:Keybind({Name = "Hold preview", Flag = "preview.hold", Default = Enum.KeyCode.G, Mode = "Hold", Callback = function(active) state.Held = active; render() end})
handles.Text = values:Input({Name = "Preview text", Flag = "preview.text", Default = "Make yourself comfortable.", MaxLength = 120, Callback = render})
values:Dropdown({Name = "Navigation", Options = {"Sidebar", "Tabs"}, Default = window.Navigation, NoConfig = true, Callback = function(mode) window:SetNavigation(mode) end})
local actions = controls:Section({Name = "Actions", Columns = 2})
actions:Button({Name = "Notification", Text = "Send preview", Callback = function() ui:Notify({Title = "Poncho", Text = handles.Text:Get(), Duration = 4}) end})
actions:Button({Name = "Priority", Text = "Priority toast", Callback = function() ui:Notify({Title = "Priority notification", Text = "This entry bypasses the normal three-card cap.", Duration = 4, Priority = true}) end})
actions:Button({Name = "Click behavior", Text = "Single / double", Callback = function() ui:Notify({Title = "Single action", Text = "Only the single-click callback ran.", Duration = 2}) end, DoubleAction = {Window = 0.28, Callback = function() ui:Notify({Title = "Double action", Text = "Only the double-click callback ran.", Duration = 2}) end}})
actions:Button({Name = "Find a control", Text = "Search  Ctrl+P", Callback = function() ui:OpenCommandPalette() end})
local motion = window:Tab({Name = "Motion"})
local movement = motion:Section({Name = "Motion preview"})
local motionLabel = movement:Label({Name = "Motion target", Text = "poncho", Height = 74, NoConfig = true})
movement:Button({Name = "Sequence", Text = "Play sequence", Callback = function()
    ui:Sequence({{Target = motionLabel.Control, Goals = {Rotation = 2}, Duration = 0.14}, {Target = motionLabel.Control, Goals = {Rotation = -2}, Duration = 0.14}, {Target = motionLabel.Control, Goals = {Rotation = 0}, Duration = 0.18}})
end})
movement:Button({Name = "Loader", Text = "Preview intro", Callback = function() ui:PlayIntro() end})
movement:Label({Name = "Motion policy", Text = "One owned motion clock. Speed and reduced motion are available in Settings.", Height = 48, NoConfig = true})
local settings = window:Tab({Name = "Settings"})
local settingsHandles = ui:CreateSettings(settings)
settings:Section({Name = "Session lifetime"}):Button({Name = "Unload library", Text = "Hold to unload", HoldDuration = 0.5, Callback = function() ui:Unload(); print("PONCHO_SHOWCASE_UNLOADED") end})
controls:Select(true)
local function updateStatus()
    if ui.Unloading then return end
    if window.Visible and not window.Minimized and overview.Page.Visible then
        local snapshot = ui:Snapshot()
        local native = ui:Capabilities()
        engine:Set(native.Executor .. "  " .. native.Version .. "\nPoncho " .. Poncho.Version, true)
        resources:Set(string.format("%d controls  /  %d bindings\n%d runtime jobs  /  %d popups", snapshot.Widgets, snapshot.Bindings, snapshot.Runtime.Jobs, snapshot.Popups), true)
        persistence:Set("Active: " .. ui.Config.Profile .. "\n" .. ui.Config.Folder .. "\nStartup: " .. tostring(ui.Config:GetAutoload() or "disabled"), true)
        libraryState:Set(string.format("%d retained errors\n%d theme bindings\nNo gameplay hooks or remote calls", #snapshot.Errors, snapshot.ThemeBindings), true)
    end
    ui.Runtime:Delay(0.5, updateStatus, ui.Owner)
end
render()
updateStatus()
local color = handles.Color:GetColor()
ui:SetTheme({Accent = color})
local saved, detail = ui:SaveConfig()
if not saved then ui:Notify({Title = "Configuration unavailable", Text = tostring(detail), Type = "Warning"}) end
getgenv().__PONCHO_SHOWCASE = {UI = ui, Window = window, Preview = preview, Controls = controls, Overview = overview, Settings = settings, Handles = handles, SettingsHandles = settingsHandles}
ui:Notify({Title = "Poncho", Text = "RightShift toggles. Ctrl+P searches. Right-click controls for actions.", Duration = 4})
print("PONCHO_SHOWCASE_READY", ui:Snapshot().Windows, ui:Snapshot().Widgets, window.EffectiveNavigation)
