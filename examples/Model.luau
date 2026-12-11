local environment = getgenv()
local bundlePath = environment.__PONCHO_MODEL_BUNDLE_PATH or "poncho-model/Poncho.luau"
local Poncho = loadstring(readfile(bundlePath))()
local previous = environment.__PONCHO_MODEL
local priorGeometry = previous and previous.Window and not previous.Window.Destroyed and previous.Window:Serialize()
local priorValues = {}
if previous and previous.UI and not previous.UI.Unloading then
    for flag, widget in pairs(previous.UI.FlagWidgets) do
        if not widget.NoConfig and type(widget.Serialize) == "function" then
            local ok, value = pcall(widget.Serialize, widget)
            if ok then priorValues[flag] = value end
        end
    end
end
if previous and previous.Unload then previous:Unload() end
local ui = Poncho.new({Name = "Poncho Component Model", Appearance = "Poncho", RequirePotassium = true, ConfigNamespace = "component_model", AutoLoad = false, AutoSave = false, Intro = false})
local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 900)
local sideRail = 344
local windowSize = Vector2.new(math.min(900, math.max(320, viewport.X - sideRail * 2)), math.min(900, viewport.Y - 48))
local windowPosition
if viewport.X < windowSize.X + sideRail * 2 then windowPosition = UDim2.fromOffset(12 + windowSize.X * 0.5, viewport.Y * 0.5) end
local window = ui:CreateWindow({Id = "component_model", Title = "poncho  /  component model", Navigation = "Sidebar", Size = UDim2.fromOffset(windowSize.X, windowSize.Y), Position = windowPosition})
local catalogue = window:Tab({Name = "Catalogue"})
local navigation = window:Tab({Name = "Navigation"})
local palettes = window:Tab({Name = "Palette tokens"})
local settingsTab = window:Tab({Name = "Settings"})
local notesTab = window:Tab({Name = "Critique notes"})
local controlsPage = catalogue:SubTab({Name = "Controls"})
local motionPage = catalogue:SubTab({Name = "Motion"})
local notificationsPage = catalogue:SubTab({Name = "Notifications"})
local tokenPage = palettes:SubTab({Name = "Tokens"})
local variantPage = palettes:SubTab({Name = "Variants"})
local preferencesPage = settingsTab:SubTab({Name = "Preferences"})
local feedbackPage = notesTab:SubTab({Name = "Your feedback"})
local checklistPage = notesTab:SubTab({Name = "Review checklist"})
local mediaTab = window:Tab({Name = "Media & 3D"})
local imagePage = mediaTab:SubTab({Name = "Images"})
local audioPage = mediaTab:SubTab({Name = "Audio"})
local worldPage = mediaTab:SubTab({Name = "3D previews"})
local developerTab = window:Tab({Name = "Developer"})
local samples, coverage, groups, handles = {}, {}, {}, {}
local counter = 0
local actionLabel
local function describe(value)
    if type(value) == "table" then
        local ok, text = pcall(game:GetService("HttpService").JSONEncode, game:GetService("HttpService"), value)
        return ok and text or tostring(value)
    end
    return tostring(value)
end
local function log(text)
    if actionLabel and not actionLabel.Destroyed then actionLabel:Set("Last action: " .. tostring(text), true) end
end
local function section(name, tab)
    local value = (tab or controlsPage):Section({Name = name, Columns = 1})
    groups[#groups + 1] = value
    return value
end
local function sample(owner, kind, options, asset)
    counter += 1
    options = options or {}
    options.Name = string.format("%02d  %s", counter, options.Name or kind)
    options.Tooltip = options.Tooltip or ("Sample " .. counter .. " / " .. (asset or kind) .. ". Right-click for supported value actions.")
    local widget = owner[kind](owner, options)
    samples[#samples + 1] = {Id = counter, Kind = asset or kind, Handle = widget}
    coverage[asset or kind] = true
    return widget
end
local function changed(name)
    return function(value) log(name .. " = " .. describe(value)) end
end
local function customSample(owner, kind, options)
    counter += 1
    options.Name = string.format("%02d  %s", counter, options.Name or kind)
    options.NoConfig = true
    local widget = owner:Widget(kind, options)
    samples[#samples + 1] = {Id = counter, Kind = kind, Handle = widget}
    coverage[kind] = true
    return widget
end
local function ownedFrame(parent, properties)
    local frame = Instance.new("Frame")
    frame.BorderSizePixel = 0
    for key, value in pairs(properties or {}) do frame[key] = value end
    frame.Parent = parent
    return frame
end
ui:RegisterWidget("ModelPreview", function(context, options)
    local root = ownedFrame(context.Container, {Name = options.Name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, options.Height or 130)})
    local scope = ui:CreateScope()
    local handle = {Root = root, Scope = scope, Name = options.Name, Kind = "Preview", NoConfig = true}
    function handle:Refresh() self.Root.Size = UDim2.new(1, 0, 0, options.Height or 130) end
    function handle:Destroy() self.Scope:Destroy(); self.Root:Destroy() end
    return handle
end)
ui:RegisterWidget("ModelSwatch", function(context, options)
    local root = ownedFrame(context.Container, {Name = options.Name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38)})
    local scope = ui:CreateScope()
    local swatch = ownedFrame(root, {Name = "Swatch", Position = UDim2.fromOffset(0, 6), Size = UDim2.fromOffset(42, 26)})
    ui.Layout:Round(swatch, 4)
    ui.Layout:Stroke(swatch, "StrokeStrong", 0.3)
    ui.Theme:Bind(swatch, options.Role, "BackgroundColor3")
    local label = ui.Layout:Text(root, "", {Role = "Text", Size = 12})
    label.Position = UDim2.fromOffset(56, 0)
    label.Size = UDim2.new(1, -56, 1, 0)
    local function render() label.Text = options.Role .. "    " .. ui.Theme:Serialize()[options.Role] end
    scope:Give(ui.Theme.Changed:Connect(render))
    render()
    local handle = {Root = root, Scope = scope, Name = options.Name, Kind = "Palette", NoConfig = true}
    function handle:Refresh() self.Root.Size = UDim2.new(1, 0, 0, 38) end
    function handle:Destroy() self.Scope:Destroy(); self.Root:Destroy() end
    return handle
end)
local start = section("Start here")
sample(start, "Label", {Name = "How to inspect", Text = "Use the sidebar to inspect Controls, Motion and Notifications. Click the magnifier and type to search. RightShift hides/shows. Samples are numbered for feedback.", NoConfig = true})
actionLabel = sample(start, "Label", {Name = "Callback output", Text = "Last action: ready for critique", NoConfig = true})

local toggles = section("01 / Toggles and state")
handles.Toggle = sample(toggles, "Toggle", {Name = "Toggle / off", Flag = "toggle.off", Default = false, Callback = changed("Toggle")})
sample(toggles, "Toggle", {Name = "Toggle / on", Flag = "toggle.on", Default = true, Callback = changed("Enabled toggle")})
sample(toggles, "Toggle", {Name = "Toggle / keybind badge", Flag = "toggle.bound", Default = false, Keybind = Enum.KeyCode.F6, Callback = changed("F6 toggle")})
sample(toggles, "Toggle", {Name = "Toggle / disabled", Default = true, Disabled = true, NoConfig = true})
handles.DependentSource = sample(toggles, "Toggle", {Name = "Show dependent input", Flag = "dependency", Default = true, Callback = changed("Dependency")})
sample(toggles, "Input", {Name = "Dependent input", Default = "Editable while enabled", ControlWidth = 210, NoConfig = true, Callback = changed("Dependent text")}):DependsOn("dependency")
local buttons = section("02 / Buttons")
sample(buttons, "Button", {Name = "Standard action", Text = "Run callback", Callback = function() log("Standard button callback ran") end})
handles.Hold = sample(buttons, "Button", {Name = "Hold action / glowing duration", Text = "Hold to complete", HoldDuration = 1.2, Callback = function() log("Hold button completed") end})
sample(buttons, "Button", {Name = "Single / double action", Text = "Click or double-click", Callback = function() log("Single action only") end, DoubleAction = {Window = 0.28, Callback = function() log("Double action only") end}})
sample(buttons, "Button", {Name = "Disabled action", Text = "Disabled", Disabled = true, Callback = function() log("Unexpected disabled activation") end})
local sliders = section("03 / Sliders and numeric entry")
handles.Slider = sample(sliders, "Slider", {Name = "Integer / percent", Flag = "slider.integer", Min = 0, Max = 100, Default = 35, Suffix = "%", Callback = changed("Integer slider")})
sample(sliders, "Slider", {Name = "Decimal / fine step", Flag = "slider.decimal", Min = 0, Max = 1, Step = 0.01, Decimals = 2, Default = 0.55, Callback = changed("Decimal slider")})
sample(sliders, "Slider", {Name = "Signed range", Flag = "slider.signed", Min = -100, Max = 100, Default = 0, Callback = changed("Signed slider")})
sample(sliders, "Slider", {Name = "Equal endpoints", Min = 5, Max = 5, Default = 5, NoConfig = true})
sample(sliders, "Slider", {Name = "Disabled slider", Min = 0, Max = 100, Default = 60, Disabled = true, NoConfig = true})
local dropdowns = section("04 / Dropdowns")
handles.Dropdown = sample(dropdowns, "Dropdown", {Name = "Single selection", Flag = "dropdown.single", Options = {"Minimal", "Balanced", "Detailed"}, Default = "Balanced", Callback = changed("Single dropdown")})
sample(dropdowns, "Dropdown", {Name = "Searchable selection", Flag = "dropdown.search", Options = {"Graphite", "Slate", "Mono", "Sky", "Warm", "Classic"}, Default = "Graphite", Search = true, Callback = changed("Search dropdown")})
sample(dropdowns, "Dropdown", {Name = "Multi selection", Flag = "dropdown.multi", Options = {"Clean", "Compact", "Outlined", "Neutral"}, Default = {"Clean", "Neutral"}, Multi = true, Search = true, Callback = changed("Multi dropdown")})
sample(dropdowns, "Dropdown", {Name = "Disabled selection", Options = {"Unavailable", "Another choice"}, Default = "Unavailable", Disabled = true, NoConfig = true})
local colors = section("05 / Radial hue, saturation and alpha")
handles.Color = sample(colors, "ColorPicker", {Name = "Color / opaque", Flag = "color.opaque", Default = "#8FB9E8", Callback = changed("Opaque color")})
sample(colors, "ColorPicker", {Name = "Color / alpha", Flag = "color.alpha", Default = {R = 0.95, G = 0.78, B = 0.42, A = 0.45}, Callback = changed("Alpha color")})
sample(colors, "ColorPicker", {Name = "Color / disabled", Default = "#ECEEF2", Disabled = true, NoConfig = true})
local binds = section("06 / Keybind capture and modes")
sample(binds, "Keybind", {Name = "Toggle mode / G", Flag = "binding.toggle", Default = Enum.KeyCode.G, Mode = "Toggle", Callback = changed("Toggle binding active")})
sample(binds, "Keybind", {Name = "Hold mode / H", Flag = "binding.hold", Default = Enum.KeyCode.H, Mode = "Hold", Callback = changed("Hold binding active")})
sample(binds, "Keybind", {Name = "Always mode", Default = "None", Mode = "Always", NoConfig = true, Callback = changed("Always binding active")})
sample(binds, "Keybind", {Name = "Disabled mode / J", Default = Enum.KeyCode.J, Mode = "Disabled", NoConfig = true, Callback = changed("Disabled binding active")})
sample(binds, "Keybind", {Name = "Modifier chord / Ctrl+K", Flag = "binding.chord", Default = {Key = Enum.KeyCode.K, Modifiers = {Enum.KeyCode.LeftControl}}, Mode = "Toggle", Callback = changed("Chord active")})
sample(binds, "Keybind", {Name = "Mouse binding / M3", Flag = "binding.mouse", Default = Enum.UserInputType.MouseButton3, Mode = "Hold", Callback = changed("Mouse binding active")})
sample(binds, "Keybind", {Name = "Unbound / capture a key", Default = "None", NoConfig = true, Callback = changed("Captured binding active")})
local inputs = section("07 / Text inputs")
sample(inputs, "Input", {Name = "Single line", Flag = "input.single", Default = "Make yourself comfortable.", MaxLength = 120, Callback = changed("Text")})
sample(inputs, "Input", {Name = "Empty / placeholder", Default = "", Placeholder = "Type something here", NoConfig = true, Callback = changed("Placeholder text")})
sample(inputs, "Input", {Name = "Validated / at least 3 characters", Default = "Valid", MaxLength = 64, NoConfig = true, Validate = function(value) return #value >= 3, "Use at least three characters." end, Callback = changed("Validated text")})
sample(inputs, "Input", {Name = "Multiline", Flag = "input.multiline", Default = "First line\nSecond line\nThird line", MultiLine = true, MaxLength = 512, Callback = changed("Multiline text")})
sample(inputs, "Input", {Name = "Disabled input", Default = "Read-only disabled field", Disabled = true, NoConfig = true})
local labels = section("08 / Labels, warnings and wrapping")
sample(labels, "Label", {Name = "Neutral label", Text = "This is the normal label surface and text treatment.", NoConfig = true})
sample(labels, "Warning", {Name = "Warning label", Text = "A real warning uses the semantic Warning role, not decorative neon.", NoConfig = true})
sample(labels, "Label", {Name = "Error label", Text = "An error-role label, shown here as a visual specimen only.", Error = true, NoConfig = true})
sample(labels, "Label", {Name = "Automatic wrapping", Text = string.rep("Long text is measured at the current section width rather than stacked over another row. ", 5), NoConfig = true})
sample(labels, "Label", {Name = "Live tooltip", Text = "Hover only the information i to read the feature description. Normal row hover stays quiet.", Tooltip = "Tooltip specimen: the popup is owned and updates with its anchor.", NoConfig = true})
local motionSection = section("09 / Motion and custom preview", motionPage)
local motion = motionSection:Widget("ModelPreview", {Name = "Motion preview stage", Height = 130, NoConfig = true})
coverage.Custom = true
coverage.Motion = true
local motionTarget = ui.Layout:Text(motion.Root, "poncho", {Role = "TextStrong", Size = 24, Weight = Enum.FontWeight.SemiBold, Align = Enum.TextXAlignment.Center})
motionTarget.AnchorPoint = Vector2.new(0.5, 0.5)
motionTarget.Position = UDim2.fromScale(0.5, 0.5)
motionTarget.Size = UDim2.fromOffset(200, 60)
local parallax
sample(motionSection, "Button", {Name = "Tween preview", Text = "Rotate once", Callback = function() ui:Animate(motionTarget, {Rotation = 7}, 0.25); log("Tween preview") end})
sample(motionSection, "Button", {Name = "Spring preview", Text = "Spring to neutral", Callback = function() ui:Spring(motionTarget, "Rotation", 0, {Stiffness = 180, Damping = 24}); log("Spring preview") end})
sample(motionSection, "Button", {Name = "Sequence preview", Text = "Play sequence", Callback = function() ui:Sequence({{Target = motionTarget, Goals = {Rotation = 6}, Duration = 0.18}, {Target = motionTarget, Goals = {Rotation = -6}, Duration = 0.18}, {Target = motionTarget, Goals = {Rotation = 0}, Duration = 0.18}}); log("Sequence preview") end})
sample(motionSection, "Toggle", {Name = "Parallax preview", Default = false, NoConfig = true, Callback = function(value)
    if parallax then parallax:Disconnect(); parallax = nil end
    if value then parallax = ui:Parallax(motionTarget, {Range = 6, Rotation = 2}) end
    log("Parallax " .. tostring(value))
end})
sample(motionSection, "Button", {Name = "White-light progress loader", Text = "Preview loader", Callback = function() ui:PlayIntro(); log("Loader preview") end})
local sceneSection = section("10 / Viewport orbit", motionPage)
local scene = sceneSection:Widget("ModelPreview", {Name = "Owned viewport specimen", Height = 170, NoConfig = true})
local sceneView = Instance.new("ViewportFrame")
sceneView.Name = "ViewportSpecimen"
sceneView.Size = UDim2.fromScale(1, 1)
sceneView.BackgroundTransparency = 1
sceneView.Ambient = Color3.fromRGB(170, 170, 180)
sceneView.LightColor = Color3.fromRGB(240, 240, 245)
sceneView.Parent = scene.Root
local cube = Instance.new("Part")
cube.Name = "OriginalPreviewCube"
cube.Size = Vector3.new(2.4, 2.4, 2.4)
cube.Color = Color3.fromRGB(170, 185, 205)
cube.Anchored = true
cube.Material = Enum.Material.SmoothPlastic
cube.Parent = sceneView
local camera = Instance.new("Camera")
camera.CFrame = CFrame.new(Vector3.new(5, 3, 5), Vector3.new(0, 0, 0))
camera.Parent = sceneView
sceneView.CurrentCamera = camera
local orbit
sample(sceneSection, "Toggle", {Name = "Orbit viewport", Default = false, NoConfig = true, Callback = function(value)
    if orbit then orbit:Stop(); orbit = nil end
    if value then orbit = ui:Orbit(sceneView, cube, {Radius = 6, Height = 2.5, Speed = 0.8}) end
    log("Viewport orbit " .. tostring(value))
end})
coverage.Viewport = true
local notifications = section("11 / Notifications and context", notificationsPage)
coverage.Notifications = true
sample(notifications, "Button", {Name = "Normal notification", Text = "Show normal", Callback = function() ui:Notify({Title = "Normal notification", Text = "Black surface, white duration rail, owned dismissal.", Duration = 4}) end})
sample(notifications, "Button", {Name = "Priority notification", Text = "Show priority", Callback = function() ui:Notify({Title = "Priority notification", Text = "This specimen bypasses the normal-entry cap.", Priority = true, Duration = 4}) end})
local persistent
sample(notifications, "Button", {Name = "Persistent notification", Text = "Toggle persistent", Callback = function()
    if persistent and not persistent.Removed then persistent:Dismiss(); persistent = nil
    else persistent = ui:Notify({Title = "Persistent notification", Text = "Dismiss using the red button, or press the catalogue action again.", Duration = 0}) end
end})
sample(notifications, "Button", {Name = "Normal cap demonstration", Text = "Send four normal entries", Callback = function() for index = 1, 4 do ui:Notify({Title = "Cap specimen " .. index, Text = "Only three normal notifications should remain.", Duration = 3}) end end})
sample(notifications, "Label", {Name = "Context / reset / copy / edit / pin", Text = "Right-click any supported control. Its real value editor, reset, binding modes and pin action share the same popup manager. Only one transient popup is allowed at once.", NoConfig = true})
sample(notifications, "Button", {Name = "Confirmation prompt", Text = "Preview confirmation", Callback = function()
    ui:Confirm({Owner = window, Title = "Confirm this sample?", Text = "This preview only records your choice. The titlebar close button separately confirms and unloads the complete script UI.", ConfirmText = "Confirm sample", OnConfirm = function() log("Confirmation accepted") end, OnCancel = function() log("Confirmation cancelled") end})
end})
local firstSub = navigation:SubTab({Name = "Subtab A"})
local secondSub = navigation:SubTab({Name = "Subtab B"})
coverage.SubTab = true
sample(section("Subtab A / navigation specimen", firstSub), "Label", {Name = "Subtab A content", Text = "This page belongs to Subtab A. Select Subtab B to inspect independent content ownership.", NoConfig = true})
sample(section("Subtab B / navigation specimen", secondSub), "Label", {Name = "Subtab B content", Text = "This is Subtab B. The navigation bar reserves its own space above this card.", NoConfig = true})
firstSub:Select()
local chrome = section("Shell and navigation", navigation)
sample(chrome, "Dropdown", {Name = "Navigation layout", Options = {"Sidebar", "Tabs"}, Default = "Sidebar", NoConfig = true, Callback = function(value) window:SetNavigation(value); log("Navigation " .. value) end})
sample(chrome, "Button", {Name = "Minimize / restore", Text = "Toggle minimize", Callback = function() window:SetMinimized(not window.Minimized) end})
sample(chrome, "Button", {Name = "Expand / restore", Text = "Toggle expansion", Callback = function() window:SetExpanded(not window.Expanded) end})
local paletteSection = section("Every semantic theme token", tokenPage)
coverage.Palette = true
local roles = {}
for role in pairs(ui.Theme:Serialize()) do roles[#roles + 1] = role end
table.sort(roles)
for _, role in ipairs(roles) do
    paletteSection:Widget("ModelSwatch", {Name = role, Role = role, NoConfig = true})
end
local paletteControls = section("Theme variants", variantPage)
local themeNames = {}
for name in pairs(ui.Theme.Presets) do themeNames[#themeNames + 1] = name end
table.sort(themeNames)
local cursor = ui:SetCursor({Visible = true})
local watermark = ui:CreateWatermark({Brand = "poncho", Version = ui.Version, Position = "BottomLeft"})
local keyList = ui:CreateKeybindList({Position = "TopRight", Title = "Keybinds"})
coverage.Cursor, coverage.Watermark, coverage.KeybindList, coverage.HoldProgress, coverage.Info = true, true, true, true, true
sample(paletteControls, "Dropdown", {Name = "All theme families", Options = themeNames, Default = "Poncho", Search = true, NoConfig = true, Callback = function(value) ui:SetAppearance(value); log("Appearance " .. value) end})
sample(paletteControls, "Slider", {Name = "Background transparency", Min = 0, Max = 0.85, Step = 0.05, Decimals = 2, Default = 0, NoConfig = true, Callback = function(value) ui:SetStyle({BackgroundTransparency = value}) end})
sample(paletteControls, "Toggle", {Name = "Custom triangular cursor", Default = true, NoConfig = true, Callback = function(value) cursor:SetVisible(value) end})
sample(paletteControls, "Toggle", {Name = "Watermark overlay", Default = true, NoConfig = true, Callback = function(value) watermark:SetVisible(value) end})
sample(paletteControls, "Toggle", {Name = "Live keybind list", Default = true, NoConfig = true, Callback = function(value) keyList:SetVisible(value) end})
sample(paletteControls, "Input", {Name = "Watermark text", Default = "poncho", NoConfig = true, Callback = function(value) watermark:SetBrand(value) end})
local images = section("Custom image import", imagePage)
sample(images, "Label", {Name = "Supported image sources", Text = "Use a Roblox image asset ID or a PNG/JPG saved in the executor workspace. Remote pages are not images and are rejected explicitly.", NoConfig = true})
local imageSource = sample(images, "Input", {Name = "Image source", Default = "", Placeholder = "Asset ID or workspace/image.png", NoConfig = true})
local imagePreview = customSample(images, "Image", {Name = "Imported image preview", Height = 180})
sample(images, "Button", {Name = "Load custom image", Text = "Load image", Callback = function() local ok, reason = imagePreview:SetSource(imageSource:Get()); log(ok and "Image source accepted" or reason) end})
sample(images, "ColorPicker", {Name = "Radial picker specimen", Default = "#D0B0EA", NoConfig = true, Callback = function(value) imagePreview.Image.ImageColor3 = Color3.new(value.R, value.G, value.B); log("Image preview tint changed") end})
local audio = ui:CreateAudio({Volume = 0.3})
local audioSection = section("Permitted local or Roblox audio", audioPage)
sample(audioSection, "Label", {Name = "Audio source policy", Text = "Load permitted Roblox audio or a local audio file. Direct YouTube/HTML links are not playable audio sources; rejected URLs never get a fake playing state.", NoConfig = true})
local audioSource = sample(audioSection, "Input", {Name = "Audio source", Default = "", Placeholder = "Audio ID or workspace/sound.mp3", NoConfig = true})
sample(audioSection, "Button", {Name = "Load audio", Text = "Load source", Callback = function() local ok, reason = audio:Load(audioSource:Get()); log(ok and "Audio accepted; playback may require asset permission" or reason) end})
sample(audioSection, "Button", {Name = "Play audio", Text = "Play", Callback = function() local ok, reason = audio:Play(); log(ok and "Playback requested" or reason) end})
sample(audioSection, "Button", {Name = "Stop audio", Text = "Stop", Callback = function() local ok, reason = audio:Stop(); log(ok and "Playback stopped" or reason) end})
sample(audioSection, "Slider", {Name = "Preview volume", Min = 0, Max = 1, Step = 0.05, Decimals = 2, Default = 0.3, NoConfig = true, Callback = function(value) audio:SetVolume(value) end})
sample(audioSection, "Toggle", {Name = "Loop preview audio", Default = false, NoConfig = true, Callback = function(value) audio:SetLooped(value) end})
coverage.Audio = true
local previewSection = section("Sanitized 3D imports and primitives", worldPage)
local imported = customSample(previewSection, "Viewport", {Name = "Owned 3D scene", Height = 240, MaxDescendants = 500})
local subject = Instance.new("Model")
subject.Name = "OriginalGeometrySpecimen"
for index, shape in ipairs({Enum.PartType.Block, Enum.PartType.Ball, Enum.PartType.Cylinder}) do
    local part = Instance.new("Part")
    part.Name = "OriginalPrimitive" .. index
    part.Shape = shape
    part.Size = Vector3.new(2, 2, 2)
    part.CFrame = CFrame.new((index - 2) * 3, 0, 0)
    part.Color = Color3.fromRGB(170 + index * 15, 175 + index * 10, 190 + index * 10)
    part.Anchored = true
    part.Parent = subject
end
assert(imported:Load(subject))
subject:Destroy()
sample(previewSection, "Toggle", {Name = "Orbit imported preview", Default = false, NoConfig = true, Callback = function(value) local ok, reason = imported:SetOrbit(value, {Radius = 11, Height = 4, Speed = 0.7}); if not ok then log(reason) end end})
sample(previewSection, "Button", {Name = "Fit preview camera", Text = "Fit model", Callback = function() imported:Fit(); log("Owned camera fitted") end})
sample(previewSection, "Button", {Name = "Import my player model", Text = "Clone avatar visually", Callback = function() local ok, reason = imported:Load(game:GetService("Players").LocalPlayer); log(ok and "Visual avatar clone imported; original untouched" or reason) end})
local worldPath = sample(previewSection, "Input", {Name = "World object path", Default = "", Placeholder = "Workspace child / nested child", NoConfig = true})
sample(previewSection, "Button", {Name = "Import world element", Text = "Clone selected path", Callback = function()
    local source = workspace
    for segment in worldPath:Get():gmatch("[^/]+") do source = source and source:FindFirstChild(segment) end
    local ok, reason = imported:Load(source)
    log(ok and "Sanitized visual world clone imported" or reason)
end})
sample(previewSection, "Dropdown", {Name = "Preview lighting", Options = {"Studio", "Soft", "Contrast"}, Default = "Studio", NoConfig = true, Callback = function(value)
    local ambient = value == "Soft" and 210 or value == "Contrast" and 80 or 150
    imported:SetLighting({Ambient = Color3.fromRGB(ambient, ambient, ambient), LightColor = Color3.new(1, 1, 1), LightDirection = value == "Contrast" and Vector3.new(1, -0.3, -1) or Vector3.new(-1, -1, -1)})
end})
sample(previewSection, "Button", {Name = "Add preview sphere", Text = "Add owned primitive", Callback = function() imported:AddPrimitive("Sphere", {Position = Vector3.new(0, 3, 0), Color = Color3.new(1, 1, 1)}); log("Added owned visual geometry") end})
sample(previewSection, "Button", {Name = "Clear added geometry", Text = "Clear primitives", Callback = function() imported:ClearPrimitives() end})
coverage.Imports3D = true
local devTools = ui:CreateDevTools(developerTab)
coverage.DevTools = true
sample(notifications, "Button", {Name = "Caution notification", Text = "Show warning", Callback = function() ui:Notify({Type = "Warning", Title = "Review this option", Text = "Caution messages identify a feature needing attention.", Duration = 5}) end})
sample(notifications, "Button", {Name = "Risky feature heads-up", Text = "Preview warning", Callback = function() ui:Warn({Owner = window, Text = "This specimen is UI-only. A consumer can require an explicit choice before enabling an advanced feature.", OnConfirm = function() log("Risk warning explicitly accepted") end}) end})
local settings = ui:CreateSettings(preferencesPage)
coverage.Settings = true
local noteSection = section("Critique by sample number", feedbackPage)
local notes = sample(noteSection, "Input", {Name = "Your critique", Flag = "critique.notes", Default = "Sample number / what feels wrong / desired change", MultiLine = true, MaxLength = 4096, Callback = changed("Critique notes")})
sample(noteSection, "Button", {Name = "Copy critique", Text = "Copy notes", Callback = function() local ok, reason = ui.Native:Copy(notes:Get()); log(ok and "Critique copied" or reason) end})
sample(noteSection, "Button", {Name = "Save model profile", Text = "Save locally", Callback = function() local ok, reason = ui:SaveConfig("model"); log(ok and "Model profile saved" or reason) end})
sample(noteSection, "Button", {Name = "Unload model", Text = "Hold to unload", HoldDuration = 0.5, Callback = function() ui:Unload(); print("PONCHO_MODEL_UNLOADED") end})
sample(section("What should fail a premium review?", checklistPage), "Label", {Name = "Visual acceptance", Text = "Reject clipped labels, inconsistent padding, oversized dead space, jittering drag, surprise keyboard navigation, unclear active tabs and disconnected controls. Test the magnifier, full minimize/RightShift restore, confirmation cancellation and every sidebar subtab. Report the sample number, not a vague quality score.", NoConfig = true})
ui.Owner:Give(ui:RegisterContextAction("Identify sample", function(widget) log(widget.Name .. " / " .. widget.Kind) end))
local model = {UI = ui, Window = window, Catalogue = catalogue, Tabs = {catalogue, navigation, palettes, settingsTab, notesTab, mediaTab, developerTab}, Samples = samples, Handles = handles, Coverage = coverage, Settings = settings, Extras = {Cursor = cursor, Watermark = watermark, KeybindList = keyList, Audio = audio, Image = imagePreview, Viewport = imported, DevTools = devTools}, BundleHash = environment.__PONCHO_MODEL_BUNDLE_HASH}
function model:Unload()
    self.UI:Unload()
    if environment.__PONCHO_MODEL == self then environment.__PONCHO_MODEL = nil end
end
function model:Snapshot()
    local overlaps, containment = {}, {}
    local sectionRows = {}
    for _, widget in ipairs(ui.Widgets) do
        local owner = widget.Section and widget.Section.Owner
        local tab = owner and (owner.Tab or owner)
        if tab and tab.Page.Visible and (not owner.Tab or owner.Page.Visible) and widget.Root.Visible and widget.Section.Body.Visible then
            local list = sectionRows[widget.Section] or {}
            sectionRows[widget.Section] = list
            list[#list + 1] = widget
            local a, size = widget.Root.AbsolutePosition, widget.Root.AbsoluteSize
            local sectionOrigin, sectionSize = widget.Section.Root.AbsolutePosition, widget.Section.Root.AbsoluteSize
            if a.X < sectionOrigin.X - 1 or a.X + size.X > sectionOrigin.X + sectionSize.X + 1 or a.Y + size.Y > sectionOrigin.Y + sectionSize.Y + 1 then containment[#containment + 1] = widget.Name end
        end
    end
    for _, list in pairs(sectionRows) do
        table.sort(list, function(a, b) return a.Root.AbsolutePosition.Y < b.Root.AbsolutePosition.Y end)
        for index = 2, #list do
            local previousRow, row = list[index - 1], list[index]
            if previousRow.Root.AbsolutePosition.Y + previousRow.Root.AbsoluteSize.Y > row.Root.AbsolutePosition.Y + 1 then overlaps[#overlaps + 1] = previousRow.Name .. " / " .. row.Name end
        end
    end
    local siblingSections = {}
    for owner in pairs(sectionRows) do
        local parent = owner.Root.Parent
        siblingSections[parent] = siblingSections[parent] or {}
        siblingSections[parent][#siblingSections[parent] + 1] = owner
    end
    for _, list in pairs(siblingSections) do
        table.sort(list, function(a, b) return a.Root.AbsolutePosition.Y < b.Root.AbsolutePosition.Y end)
        for index = 2, #list do
            local before, after = list[index - 1], list[index]
            if before.Root.AbsolutePosition.Y + before.Root.AbsoluteSize.Y > after.Root.AbsolutePosition.Y + 1 then overlaps[#overlaps + 1] = before.Name .. " / " .. after.Name end
        end
    end
    local roots = 0
    for _, child in ipairs(ui.Parent:GetChildren()) do if child.Name == ui.Name then roots += 1 end end
    local state = ui:Snapshot()
    return {Version = state.Version, BundleHash = self.BundleHash, Roots = roots, Windows = state.Windows, Widgets = state.Widgets, Samples = #samples, PaletteTokens = #roles, Coverage = coverage, OverlapCount = #overlaps, Overlaps = overlaps, ContainmentCount = #containment, Containment = containment, Errors = state.Errors, ActivePage = window.ActiveTab and window.ActiveTab.Name, Navigation = window.EffectiveNavigation, ReadOnly = true, GameplayCalls = false}
end
environment.__PONCHO_MODEL = model
if next(priorValues) then
    local applied, reason = ui:ApplyConfig(priorValues)
    if not applied then log("Prior preview values rejected: " .. tostring(reason)) end
end
if priorGeometry then window:Restore(priorGeometry) end
window:SetMinimized(false, true)
catalogue:Select(true)
controlsPage:Select()
window:SetVisible(true, true)
window:Focus()
log("Ready. Scroll Catalogue and reference the sample numbers.")
print("PONCHO_MODEL_READY", #samples, #ui.Widgets, #roles)
return model
