local Util = require("Util")

return function(library, tab)
    local controls = {}
    local profiles = tab:Section({Name = "Profiles"})
    local initial = library.Config.Profile
    controls.Name = profiles:Input({Name = "Profile name", Default = initial, NoConfig = true, MaxLength = 48, Validate = function(value)
        return library.Config:NormalizeProfile(value) ~= nil, "Use a safe profile name (letters, numbers, underscore, hyphen)."
    end})
    local names = library.Config:List()
    if not table.find(names, initial) then names[#names + 1] = initial end
    controls.Profiles = profiles:Dropdown({Name = "Saved profiles", Options = names, Default = initial, Search = true, NoConfig = true})
    controls.Status = profiles:Label({Name = "Profile status", Text = "Active: " .. initial .. " • " .. library.Config.Folder, NoConfig = true, Height = 42})
    local function refresh(message)
        local available = library.Config:List()
        if #available == 0 then available = {library.Config.Profile} end
        controls.Profiles:SetOptions(available)
        controls.Status:Set(message or ("Active: " .. library.Config.Profile .. " • " .. library.Config.Folder), true)
    end
    local function report(ok, detail)
        library:Notify({Title = ok and "Configuration" or "Configuration failed", Type = ok and "Info" or "Warning", Text = tostring(detail or (ok and "Completed" or "Operation was rejected"))})
        refresh()
    end
    local function confirm(title, callback)
        return library:Confirm({Owner = controls.Status, Title = "Confirm profile action", Text = title, ConfirmText = "Confirm", Destructive = true, OnConfirm = callback})
    end
    controls.Save = profiles:Button({Name = "Save profile", Text = "Save", Callback = function() report(library:SaveConfig(controls.Name:Get())) end})
    controls.Reload = profiles:Button({Name = "Load selected", Text = "Load", Callback = function()
        local name = controls.Profiles:Get()
        local ok, detail = library:LoadConfig(name)
        if ok then controls.Name:Set(name, true) end
        report(ok, detail or (ok and "Loaded " .. name))
    end})
    controls.Duplicate = profiles:Button({Name = "Duplicate as name", Text = "Duplicate", Callback = function()
        report(library.Config:Duplicate(controls.Profiles:Get(), controls.Name:Get()))
    end})
    controls.Reset = profiles:Button({Name = "Reset controls", Text = "Reset...", Callback = function()
        confirm("Reset this profile to control defaults?", function()
            local defaults = {}
            for _, widget in ipairs(library.Widgets) do
                if widget.Flag and not widget.NoConfig then defaults[widget.Flag] = Util.Copy(widget.Default) end
            end
            local ok, detail = library:ApplyConfig(defaults)
            if ok then ok, detail = library:SaveConfig() end
            report(ok, detail)
        end)
    end})
    controls.Delete = profiles:Button({Name = "Delete selected", Text = "Delete...", Callback = function()
        local selected = controls.Profiles:Get()
        confirm("Delete profile '" .. selected .. "'?", function()
            local active = library.Config.Profile
            if string.lower(active) == string.lower(selected) then
                report(false, "Load another profile before deleting the active profile")
                return
            end
            local ok = library.Config:Delete(selected)
            if ok and library.Config:GetAutoload() == selected then
                local cleared, reason = library:ClearAutoload()
                if not cleared then report(false, "Profile deleted, but the startup marker could not be cleared: " .. tostring(reason)); return end
            end
            report(ok, ok and ("Deleted " .. selected) or "Profile deletion was not verified")
        end)
    end})
    profiles:Button({Name = "Autoload selected", Text = "Set autoload", Callback = function() local ok, detail = library:SetAutoload(controls.Profiles:Get()); report(ok, ok and "Autoload marker updated" or detail) end})
    profiles:Button({Name = "Disable autoload", Text = "Clear marker", Callback = function() local ok, detail = library:ClearAutoload(); report(ok, ok and "Autoload marker cleared" or detail) end})
    if library.Native:Has("setclipboard") then profiles:Button({Name = "Export profile", Text = "Copy config", Callback = function() local ok, detail = library:CopyConfig(); report(ok, ok and "Configuration copied" or detail) end}) end
    controls.Import = profiles:Button({Name = "Import profile", Text = "Import JSON...", Callback = function()
        library.Popup:Open(controls.Status, controls.Import.Root, Vector2.new(330, 220), function(content, scope, record)
            local title = library.Layout:Text(content, "Paste configuration JSON", {Role = "TextStrong", Weight = Enum.FontWeight.SemiBold})
            title.Size = UDim2.new(1, 0, 0, 26)
            local input = library.Layout:Text(content, "", {Class = "TextBox", Name = "ImportJSON", Role = "TextStrong", Wrap = true})
            input.MultiLine = true; input.TextYAlignment = Enum.TextYAlignment.Top
            input.Position = UDim2.fromOffset(0, 34); input.Size = UDim2.new(1, 0, 0, 112)
            local errorText = library.Layout:Text(content, "", {Role = "Error", Size = 11})
            errorText.Position = UDim2.fromOffset(0, 150); errorText.Size = UDim2.new(1, 0, 0, 20)
            local apply = library.Layout:Button(content, "Validate and import", scope)
            apply.Position = UDim2.fromOffset(0, 174); apply.Size = UDim2.new(1, 0, 0, 28)
            scope:Give(apply.Activated:Connect(function()
                local ok, detail = library:ImportConfig(input.Text)
                if ok then record:Close(true); report(true, "Configuration imported") else errorText.Text = tostring(detail) end
            end))
            input:CaptureFocus()
        end, {Name = "ImportConfig"})
    end})
    local appearance = tab:Section({Name = "Appearance"})
    local palettes = {}
    for name in pairs(library.Theme.Presets) do palettes[#palettes + 1] = name end
    table.sort(palettes)
    controls.Preset = appearance:Dropdown({Name = "Palette", Options = palettes, Search = true, Default = library.Theme.Preset or "Poncho", NoConfig = true, Callback = function(value)
        library.Theme:SetPreset(value); library:_QueueSave()
    end})
    controls.Density = appearance:Dropdown({Name = "Density", Options = {"Comfortable", "Compact"}, Default = library.Style.Density, NoConfig = true, Callback = function(value) library:SetStyle({Density = value}) end})
    controls.Radius = appearance:Slider({Name = "Corner radius", Min = 0, Max = 16, Default = library.Style.CornerRadius, NoConfig = true, Callback = function(value) library:SetStyle({CornerRadius = value}) end})
    controls.Borders = appearance:Slider({Name = "Border intensity", Min = 0, Max = 1, Step = 0.05, Decimals = 2, Default = library.Style.BorderIntensity, NoConfig = true, Callback = function(value) library:SetStyle({BorderIntensity = value}) end})
    controls.ControlBorders = appearance:Toggle({Name = "Control outlines", Default = library.Style.ControlBorders == true, NoConfig = true, Callback = function(value) library:SetStyle({ControlBorders = value}) end})
    controls.Scale = appearance:Slider({Name = "Interface scale", Min = 0.65, Max = 1.5, Step = 0.05, Decimals = 2, Default = library.Style.Scale, NoConfig = true, Callback = function(value) library:SetStyle({Scale = value}) end})
    controls.Transparency = appearance:Slider({Name = "Background transparency", Min = 0, Max = 0.9, Step = 0.05, Decimals = 2, Default = library.Style.BackgroundTransparency or 0, NoConfig = true, Callback = function(value) library:SetStyle({BackgroundTransparency = value}) end})
    controls.Accent = appearance:ColorPicker({Name = "Accent color", Default = library.Theme:Get("Accent"), NoConfig = true, Callback = function(value) library.Theme:Set("Accent", Color3.new(value.R, value.G, value.B), true) end})
    controls.Background = appearance:ColorPicker({Name = "Window color", Default = library.Theme:Get("Window"), NoConfig = true, Callback = function(value) library.Theme:Set("Window", Color3.new(value.R, value.G, value.B), true) end})
    local input = tab:Section({Name = "Input and motion"})
    controls.MenuKey = input:Keybind({Name = "Menu key", Default = library.ToggleKey, NoConfig = true})
    controls.MenuKey:OnChanged(function() library:SetToggleKey(controls.MenuKey:GetBinding()) end)
    controls.Speed = input:Slider({Name = "Motion speed", Min = 0.25, Max = 3, Step = 0.05, Decimals = 2, Default = library.Flags.AnimationSpeed, NoConfig = true, Callback = function(value) library:SetStyle({AnimationSpeed = value}) end})
    controls.RespectReducedMotion = input:Toggle({Name = "Respect Roblox reduced motion", Default = library.Flags.RespectReducedMotion ~= false, NoConfig = true, Callback = function(value) library:SetStyle({RespectReducedMotion = value}) end})
    controls.ReducedMotion = input:Toggle({Name = "Reduced motion", Default = library.ManualDisableAnimations == true, NoConfig = true, Callback = function(value) library:SetStyle({DisableAnimations = value}) end})
    input:Button({Name = "Find any control", Text = "Search...", Callback = function() library:OpenCommandPalette() end})
    local diagnostics = tab:Section({Name = "Diagnostics"})
    controls.Diagnostics = diagnostics:Label({Name = "Resources", Text = "Resource counters", Height = 60})
    local scope = controls.Diagnostics.Scope
    local function updateDiagnostics()
        scope:Clean("diagnostic-refresh")
        if controls.Diagnostics.Destroyed or not controls.Diagnostics:IsVisible() then return end
        local snapshot = library:Snapshot()
        local text = string.format("%d windows • %d controls • %d bindings\n%d clock jobs • %d popups • %d errors\nVersion %s", snapshot.Windows, snapshot.Widgets, snapshot.Bindings, snapshot.Runtime.Jobs, snapshot.Popups, #snapshot.Errors, snapshot.Version)
        if controls.Diagnostics:Get() ~= text then controls.Diagnostics:Set(text, true) end
        scope:Give(library.Runtime:Delay(0.5, updateDiagnostics, scope), "diagnostic-refresh")
    end
    local visibility = {tab.Page, tab.Window.Root, tab.Window.Body, diagnostics.Body, controls.Diagnostics.Root}
    if tab.Tab then visibility[#visibility + 1] = tab.Tab.Page end
    for _, instance in ipairs(visibility) do scope:Give(instance:GetPropertyChangedSignal("Visible"):Connect(updateDiagnostics)) end
    updateDiagnostics()
    scope:Give(library.Signals.ToggleKeyChanged:Connect(function(binding)
        controls.MenuKey:SetKeybind(binding, true)
    end))
    scope:Give(library.Theme.Changed:Connect(function()
        controls.Preset:Set(library.Theme.Preset, true)
        controls.Accent:Set(library.Theme:Get("Accent"), true)
        controls.Background:Set(library.Theme:Get("Window"), true)
    end))
    scope:Give(library.StyleChanged:Connect(function()
        controls.Density:Set(library.Style.Density, true)
        controls.Radius:Set(library.Style.CornerRadius, true)
        controls.Borders:Set(library.Style.BorderIntensity, true)
        controls.ControlBorders:Set(library.Style.ControlBorders == true, true)
        controls.Scale:Set(library.Style.Scale, true)
        controls.Transparency:Set(library.Style.BackgroundTransparency or 0, true)
        controls.Speed:Set(library.Flags.AnimationSpeed, true)
        controls.RespectReducedMotion:Set(library.Flags.RespectReducedMotion ~= false, true)
        controls.ReducedMotion:Set(library.ManualDisableAnimations == true, true)
    end))
    return controls
end
