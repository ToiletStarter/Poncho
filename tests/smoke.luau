local bundlePath = getgenv().__PONCHO_SMOKE_BUNDLE_PATH or "Poncho.luau"
local Poncho = loadstring(readfile(bundlePath))()
local runSource = getgenv().__PONCHO_TEST_RUN
if type(runSource) ~= "string" or runSource == "" then runSource = string.format("%.0f", os.clock() * 1000000) end
local runKey = ("r" .. runSource:gsub("[^%w_%-]", "-")):sub(1, 32)
local smokeName = "Poncho Smoke " .. runKey
local reloadName = "Poncho Reload " .. runKey
local configFolder = "PonchoSmoke_" .. runKey
local previous = getgenv().__PONCHO_SMOKE
if previous then previous:Unload() end
getgenv().__PONCHO_SMOKE = nil
local function clearRoots()
    local parent = gethui and gethui() or game:GetService("CoreGui")
    for _, name in ipairs({smokeName, reloadName}) do
        for _, child in ipairs(parent:GetChildren()) do
            if child.Name == name then
                child:Destroy()
            end
        end
    end

end
clearRoots()
local function rootCount(name)
    local parent = gethui and gethui() or game:GetService("CoreGui")
    local count = 0
    for _, child in ipairs(parent:GetChildren()) do
        if child.Name == name then
            count += 1
        end
    end
    return count
end
local function waitUntil(predicate, timeout)
    local deadline = os.clock() + timeout
    while os.clock() < deadline do
        if predicate() then return true end
        task.wait()
    end
    return predicate()
end
local ui = Poncho.new({Name = smokeName, ConfigFolder = configFolder, ConfigNamespace = "live", AutoLoad = false, SessionKey = false, ToggleKey = Enum.KeyCode.RightControl})
getgenv().__PONCHO_SMOKE = ui
assert(ui.RainConnection == nil, "loader must not create rain")
assert(ui.Intro ~= nil, "intro animation")
local window = ui:CreateWindow({Title = smokeName, Size = UDim2.fromOffset(440, 660), ToggleKey = Enum.KeyCode.Insert})
assert(window.Surface:FindFirstChild("ResizeHandle") ~= nil, "resize handle")
window:SetVisible(false)
assert(waitUntil(function() return not window.Root.Visible end, 2), "close animation")
window:SetVisible(true)
assert(waitUntil(function() return window.Root.Visible end, 2), "open animation")
local tab = window:Tab({Name = "Controls"})
local main = tab:Section({Name = "Core Controls", Columns = 2})
local toggle = main:Toggle({Name = "Enabled", Flag = "core.enabled", Default = false, Keybind = Enum.KeyCode.Q, Tooltip = "Toggle test state"})
local button = main:Button({Name = "Action", Text = "Run action", Callback = function() ui:Notify({Type = "Success", Text = "Action fired", Duration = 1}) end})
local slider = main:Slider({Name = "Strength", Flag = "core.strength", Min = 0, Max = 100, Step = 1, Default = 20, Suffix = "%"})
local dropdown = main:Dropdown({Name = "Mode", Flag = "core.mode", Options = {"Alpha", "Beta", "Gamma"}, Default = "Alpha", Search = true})
local multi = main:Dropdown({Name = "Tags", Flag = "core.tags", Options = {"One", "Two", "Three"}, Default = {"One"}, Multi = true})
local color = main:ColorPicker({Name = "Accent", Flag = "core.accent", Default = "#8A2BE2"})
local transientColor = main:ColorPicker({Name = "Transient", Default = "#FFFFFF"})
transientColor:Open()
local popupCount = #ui.Popups
transientColor:Destroy()
assert(#ui.Popups == popupCount - 1, "popup ownership")
local bind = main:Keybind({Name = "Bind", Flag = "core.bind", Default = Enum.KeyCode.F})
local text = main:Input({Name = "Text", Flag = "core.text", Default = "Poncho", Placeholder = "Type here"})
local label = main:Label({Name = "Status", Text = "Ready"})
local warning = main:Warning({Name = "Warning", Text = "Diagnostic warning"})
local sub = tab:SubTab({Name = "SubTab"})
local subSection = sub:Section({Name = "Sub Controls"})
local subToggle = subSection:Toggle({Name = "Sub Toggle", Flag = "sub.enabled", Default = true})
local visualWindow = ui:CreateSubWindow({Title = "Visuals", Size = UDim2.fromOffset(340, 240), Position = UDim2.fromOffset(960, 180)})
local visualTab = visualWindow:Tab({Name = "Motion"})
local visualSection = visualTab:Section({Name = "Animation"})
local visualLabel = visualSection:Label({Name = "Animation", Text = "2.5D ready"})
local changed = false
toggle:OnChanged(function(value) changed = value end)
toggle:Set(true)
assert(toggle:Get() == true and changed == true, "toggle API")
slider:Set(75)
assert(slider:Get() == 75, "slider API")
dropdown:Set("Beta")
assert(dropdown:Get() == "Beta", "dropdown API")
multi:Set({"One", "Three"})
assert(#multi:Get() == 2, "multi dropdown API")
color:Set("#FF8C00")
assert(color:GetColor() == Color3.fromRGB(255, 140, 0), "color API")
bind:Set(Enum.KeyCode.G)
assert(bind:Get() == "G", "keybind API")
bind:SetMode("Hold")
assert(bind:GetMode() == "Hold", "keybind mode")
bind:SetMode("Toggle")
assert(bind:Serialize().Mode == "Toggle", "keybind serialization")
text:Set("Smoke")
assert(text:Get() == "Smoke", "input API")
label:Set("Updated")
warning:Set("Updated warning")
subToggle:Set(false)
subToggle:SetVisible(false)
subToggle:SetVisible(true)
ui:RegisterContextAction("Notify value", function(widget)
    ui:Notify({Type = "Info", Text = widget.Name .. " = " .. tostring(widget:Get()), Duration = 1})
end)
ui:SetTheme({Accent = "#FF8C00", Surface = "#181624"})
ui:Notify({Type = "Info", Text = "Poncho loaded", Duration = 1})
assert(ui.Toast.Entries[#ui.Toast.Entries].Progress.BackgroundColor3 == ui.Theme:Get("White"), "white notification rail")
ui:Notify({Type = "Warning", Text = "Right click controls for actions", Duration = 1, Priority = true})
local sequence = ui:Sequence({{Target = visualWindow.Root, Goals = {Rotation = 1}, Duration = 0.12}, {Target = visualWindow.Root, Goals = {Rotation = -1}, Duration = 0.12}, {Target = visualWindow.Root, Goals = {Rotation = 0}, Duration = 0.12}})
local parallax = ui:Parallax(visualWindow.Root, {Range = 3, Rotation = 1})
local viewport = Instance.new("ViewportFrame")
viewport.Name = "OrbitTest"
viewport.Size = UDim2.fromOffset(120, 90)
viewport.Position = UDim2.fromOffset(190, 34)
viewport.BackgroundTransparency = 1
viewport.Parent = visualWindow.Root
local part = Instance.new("Part")
part.Size = Vector3.new(2, 2, 2)
part.Anchored = true
part.Parent = nil
local orbit = ui:Orbit(viewport, part, {Radius = 5, Speed = 1})
assert(orbit.Camera ~= nil and orbit.Model ~= nil, "3D animation API")
window:SetVisible(false)
task.wait(0.2)
window:SetVisible(true)
task.wait(0.25)
assert(window.ActiveTab == tab and tab.Page.Visible, "show hide tab state")
local saved = ui:SaveConfig("smoke")
assert(ui.Config:Duplicate("smoke", "smoke_copy"), "native profile duplicate")
assert(table.find(ui.Config:List(), "smoke_copy") ~= nil, "native profile list")
assert(ui.Config:Delete("smoke_copy"), "native profile delete")
assert(not ui.Config:IsFile(ui.Config:Path("smoke_copy")), "native profile removal")
assert(ui:ImportConfig('{"core.strength":74}'), "text config import")
assert(slider:Get() == 74, "text config import applied")
slider:Set(75, true)
ui:SaveConfig("smoke")
local loaded = ui:LoadConfig("smoke")
local snapshot = ui:Snapshot()
assert(rootCount(smokeName) == 1, "root count")
assert(snapshot.Name == smokeName, "snapshot name")
assert(snapshot.Windows == 2, "window count")
assert(snapshot.Widgets >= 12, "widget count")
assert(saved == true, "config save")
assert(loaded == true, "config load")
print("PONCHO_SMOKE_PASS", snapshot.Windows, snapshot.Widgets, sequence ~= nil, parallax ~= nil)
task.wait(1.2)
assert(ui.RainConnection == nil and ui.RainLayer == nil, "rain loader only")
orbit:Stop()
part:Destroy()
ui:Unload()
if getgenv().__PONCHO_SMOKE == ui then getgenv().__PONCHO_SMOKE = nil end
assert(ui.Runtime:Snapshot().Jobs == 0 and not ui.Runtime:Snapshot().Connected, "unload shared clock")
task.wait()
assert(rootCount(smokeName) == 0, "unload root count")
local ui2 = Poncho.new({Name = reloadName, ConfigFolder = configFolder, ConfigNamespace = "live", AutoLoad = true, SessionKey = false})
getgenv().__PONCHO_SMOKE = ui2
local reloadWindow = ui2:CreateWindow({Title = reloadName, Size = UDim2.fromOffset(320, 220)})
local reloadTab = reloadWindow:Tab({Name = "Reload"})
local reloadSection = reloadTab:Section({Name = "Config"})
local restored = reloadSection:Slider({Name = "Strength", Flag = "core.strength", Min = 0, Max = 100, Default = 0})
assert(restored:Get() == 75, "autoload restore")
local config = ui2.Config
local profilePath = config:Path("smoke")
local autoloadPath = config.AutoloadFile
ui2:Unload()
if getgenv().__PONCHO_SMOKE == ui2 then getgenv().__PONCHO_SMOKE = nil end
task.wait()
assert(rootCount(reloadName) == 0, "reload unload root count")
if type(delfile) == "function" then
    if profilePath then pcall(delfile, profilePath) end
    if autoloadPath then pcall(delfile, autoloadPath) end
end
writefile("PonchoSmokeResult-" .. runKey .. ".txt", "PONCHO_SMOKE_UNLOAD_PASS")
writefile("PonchoSmoke-" .. runKey .. ".json", game:GetService("HttpService"):JSONEncode({Run = getgenv().__PONCHO_TEST_RUN or runKey, SourceHash = getgenv().__PONCHO_TEST_SOURCE_HASH, Passed = true, Saved = saved, Loaded = loaded, Unloaded = rootCount(smokeName) == 0 and rootCount(reloadName) == 0}))
print("PONCHO_SMOKE_UNLOAD_PASS")