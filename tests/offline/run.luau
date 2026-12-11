local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Roblox = require("@lune/roblox")
local Mock = require("./mock_ui")

local environment, warnings, service, heartbeat = Mock.environment()
local nativeType = type
local strictInputs = setmetatable({}, {__mode = "k"})
local mockInput = Mock.input
Mock.input = function(...)
    local input, setPoint = mockInput(...)
    strictInputs[input] = true
    return input, setPoint
end
environment.type = function(value)
    if strictInputs[value] then return "userdata" end
    return nativeType(value)
end
local modules = {}
local function loadModule(name)
    if modules[name] then return modules[name] end
    local source = FS.readFile("src/" .. name .. ".luau")
    local chunk = Luau.load(source, {environment = environment})
    local value = chunk()
    modules[name] = value
    return value
end
environment.require = loadModule
local Util = loadModule("Util")
local Ownership = loadModule("Ownership")
local Runtime = loadModule("Runtime")
local Input = loadModule("Input")
local Signal = loadModule("Signal")
local Window = loadModule("Window")
local Widgets = loadModule("Widgets")
local Extras = loadModule("Extras")
local V2, V3, U2, Enum = Roblox.Vector2, Roblox.Vector3, Roblox.UDim2, Roblox.Enum
local passed, failed = 0, 0

local function keyboard(code)
    local values = {UserInputType = Enum.UserInputType.Keyboard, UserInputState = Enum.UserInputState.Begin, KeyCode = code, Position = V3.new(0, 0, 0), Delta = V3.new(0, 0, 0)}
    local input = setmetatable({}, {__index = function(_, key)
        if values[key] == nil then error(tostring(key) .. " is not a valid keyboard InputObject member", 2) end
        return values[key]
    end})
    strictInputs[input] = true
    return input
end

local function test(name, callback)
    table.clear(warnings)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok and #warnings > 0 then ok = false; detail = table.concat(warnings, "\n") end
    if ok then passed += 1 else failed += 1 end
    print(ok and "OFFLINE_PASS" or "OFFLINE_FAIL", name, ok and "" or detail)
end

local function makeLibrary()
    local library = {Scope = Ownership.new(), Widgets = {}, Style = {Scale = 1, CornerRadius = 10}, Flags = {DisableAnimations = true, AnimationSpeed = 1}, LoadedWindows = {}, Windows = {}}
    library.Owner = library.Scope
    library.Runtime = library.Scope:Give(Runtime.new(heartbeat, function(message) warnings[#warnings + 1] = tostring(message) end))
    library.Input = library.Scope:Give(Input.new(library.Runtime))
    library.Input:Start()
    library.Layer = Util.Create("Frame", {Size = U2.fromOffset(1000, 900)})
    library.WindowLayer = library.Layer
    library.Theme = {Changed = Signal.new(), Get = function() return Roblox.Color3.fromRGB(200, 200, 200) end, Bind = function() end}
    library.Layout = {}
    function library.Layout:Tokens() return {Font = 13, Row = 38, Control = 28, Gap = 8, Padding = 14, Header = 34} end
    function library.Layout:Round(instance, radius) return Util.Create("UICorner", {CornerRadius = Roblox.UDim.new(0, radius or 10)}, instance) end
    function library.Layout:Stroke(instance) return Util.Create("UIStroke", {Transparency = 0.5}, instance) end
    function library.Layout:Measure(text, size) return #text * (size or 13) * 0.5 end
    function library.Layout:Text(parent, text, options)
        options = options or {}
        return Util.Create(options.Class or "TextLabel", {Text = text, Size = options.Bounds or U2.fromScale(1, 1), Name = options.Name or "Text", BackgroundTransparency = 1}, parent)
    end
    function library.Layout:Button(parent, text, scope, options)
        local button = self:Text(parent, text, {Class = "TextButton", Name = options and options.Name or "Button"})
        return button, self:Stroke(button), Util.Create("UIPadding", {}, button)
    end
    library.Context = {Attach = function() return {Destroy = function() end} end}
    library.Popup = {CloseOwner = function() end}
    function library.Popup:Open(owner, anchor, size, builder)
        local scope = Ownership.new()
        local root = Util.Create("Frame", {Size = U2.fromOffset(size.X, size.Y)}, library.Layer)
        local content = Util.Create("Frame", {Size = U2.new(1, -16, 1, -16), Position = U2.fromOffset(8, 8)}, root)
        local record = {Root = root, Content = content, Scope = scope, Opened = true, RequestedSize = V2.new(size.X, size.Y)}
        function record:Resize(nextSize)
            self.RequestedSize = V2.new(math.max(80, nextSize.X), math.max(self.Attached and 24 or 80, nextSize.Y))
            self.Root.Size = U2.fromOffset(self.RequestedSize.X, self.RequestedSize.Y)
        end
        function record:Destroy() if self.Destroyed then return end; self.Destroyed = true; scope:Destroy(); root:Destroy() end
        record.Close = record.Destroy
        owner.Scope:Give(record)
        builder(content, scope, record)
        return record
    end
    library.Animation = {Cancel = function() end, CancelTree = function() end, Tween = function(_, target, _, goals) for key, value in pairs(goals) do target[key] = value end end, Spring = function(_, target, property, goal) target[property] = goal end}
    function library:_RegisterWidget(widget) self.Widgets[#self.Widgets + 1] = widget end
    function library:_UnregisterWidget(widget) Util.Remove(self.Widgets, widget) end
    function library:_SetFlag() end
    function library:_ClosePopups() end
    function library:_FocusWindow() end
    function library:_QueueSave() end
    function library:_HideTooltip() end
    function library:_ShowTooltip() end
    function library:_UpdatePinned() end
    function library:_Error(detail) warnings[#warnings + 1] = tostring(detail) end
    function library:_DisposeTree(root) root:Destroy() end
    function library:Notify() end
    local section = {Scope = library.Scope:Give(Ownership.new()), Widgets = {}, Refresh = function() end}
    local container = Util.Create("Frame", {Size = U2.fromOffset(400, 500), Position = U2.fromOffset(10, 10)}, library.Layer)
    local context = {Library = library, Container = container, Section = section}
    function library:Destroy()
        self.Scope:Destroy()
        self.Theme.Changed:Destroy()
        self.Layer:Destroy()
    end
    return library, context
end

local function makeWindow(library)
    local root = Util.Create("Frame", {Position = U2.fromOffset(40, 40), Size = U2.fromOffset(440, 500)}, library.Layer)
    local window = setmetatable({Library = library, Scope = library.Scope:Give(Ownership.new()), Root = root, Scale = {Scale = 1}, MinimumSize = V2.new(320, 240), LogicalSize = V2.new(440, 500), NormalSize = V2.new(440, 500), Destroyed = false}, Window)
    function window:Refresh() self.Root.Size = U2.fromOffset(self.LogicalSize.X, self.LogicalSize.Y) end
    return window
end

test("strict native-like input does not require invented pointer properties", function()
    local library = makeLibrary()
    local input = Mock.input(Enum.UserInputType.MouseButton1, V3.new(10, 10, 0))
    assert(not pcall(function() return input.Name end), "strict fixture exposed an invented InputObject property")
    local token = library.Input:Drag({}, input, function() end)
    assert(token.Drag.Active)
    token:Cancel()
    library:Destroy()
end)

test("keybind overlay follows dispatcher state and excludes unbound controls", function()
    local library, context = makeLibrary()
    local toggle = Widgets.Toggle(context, {Name = "Toggle action", Default = false, Keybind = Enum.KeyCode.G, Mode = "Toggle"})
    Widgets.Keybind(context, {Name = "Always action", Default = Enum.KeyCode.H, Mode = "Always"})
    Widgets.Keybind(context, {Name = "Unbound action", Default = "None", Mode = "Toggle"})
    local overlay = Extras.KeybindList(library, {})
    local rows = overlay:Snapshot()
    assert(#rows == 2, "overlay included an unbound action")
    service.InputBegan:Fire(keyboard(Enum.KeyCode.G), false)
    overlay:Refresh(false)
    local byName = {}
    for _, row in ipairs(overlay:Snapshot()) do byName[row.Name] = row end
    assert(toggle:Get() == true and byName["Toggle action"].Active == true, "overlay did not reflect dispatcher toggle state")
    assert(byName["Toggle action"].Key == "G" and byName["Toggle action"].Mode == "Toggle")
    assert(byName["Always action"].Key == "H" and byName["Always action"].Mode == "Always" and byName["Always action"].Active)
    local toggleRow = overlay.Body:FindFirstChild("Toggle action")
    assert(toggleRow:FindFirstChild("Key").Text == "G" and toggleRow:FindFirstChild("Mode").Text == "TOGGLE" and toggleRow:FindFirstChild("State").Text == "ON")
    overlay:Destroy()
    library:Destroy()
end)

test("custom cursor covers UI space and restores native icon across focus transitions", function()
    local library = makeLibrary()
    local previousIcon = service.MouseIconEnabled
    service.MouseIconEnabled = true
    service.WindowFocused = Mock.signal()
    local cursor = Extras.Cursor(library, {})
    local point = V2.new(900, 800)
    assert(cursor:Update(point) and cursor.Root.Visible and service.MouseIconEnabled == false, "cursor failed outside controls")
    service.WindowFocusReleased:Fire()
    assert(not cursor.Root.Visible and service.MouseIconEnabled == true, "focus release did not restore native icon")
    service.WindowFocused:Fire()
    assert(cursor.Root.Visible and service.MouseIconEnabled == false, "focus regain did not restore custom cursor")
    library.Visible = false
    cursor:Update(point)
    assert(not cursor.Root.Visible and service.MouseIconEnabled == true, "hidden UI left custom cursor active")
    cursor:Destroy()
    library:Destroy()
    service.MouseIconEnabled = previousIcon
    service.WindowFocused = nil
end)

test("dispatcher movement drives actual window resize consumer", function()
    local library = makeLibrary()
    local window = makeWindow(library)
    window:BeginResize(Mock.input(Enum.UserInputType.MouseButton1, V3.new(200, 200, 0)))
    service.InputChanged:Fire(Mock.input(Enum.UserInputType.MouseMovement, V3.new(250, 240, 0)), false)
    assert(window.LogicalSize == V2.new(490, 540), "dispatcher-to-resize callback did not apply pointer delta")
    service.InputEnded:Fire(Mock.input(Enum.UserInputType.MouseButton1, V3.new(250, 240, 0)), false)
    assert(not window.Resizing)
    library:Destroy()
end)

test("dispatcher movement drives actual window drag consumer", function()
    local library = makeLibrary()
    local window = makeWindow(library)
    window:BeginDrag(Mock.input(Enum.UserInputType.MouseButton1, V3.new(60, 60, 0)))
    service.InputChanged:Fire(Mock.input(Enum.UserInputType.MouseMovement, V3.new(90, 80, 0)), false)
    library.Runtime:Step(1 / 30)
    assert(window.Root.Position.X.Offset > 65 and window.Root.Position.Y.Offset > 55, "drag consumer did not follow dispatched coordinates")
    library:Destroy()
end)

test("slider uses moved coordinates beyond the initial press", function()
    local library, context = makeLibrary()
    local slider = Widgets.Slider(context, {Name = "Slider", Min = 0, Max = 100, Default = 0})
    slider:Refresh(400)
    local hit = slider.Root:FindFirstChild("SliderHitbox", true)
    local bar = hit.Parent
    local origin, size = bar.AbsolutePosition, bar.AbsoluteSize
    hit.InputBegan:Fire(Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + size.X * 0.2, origin.Y, 0)))
    service.InputChanged:Fire(Mock.input(Enum.UserInputType.MouseMovement, V3.new(origin.X + size.X * 0.8, origin.Y, 0)), false)
    assert(slider:Get() == 80, "slider remained at the press value")
    library:Destroy()
end)

test("radial color picker drag consumes dispatched coordinate values", function()
    local library, context = makeLibrary()
    local color = Widgets.ColorPicker(context, {Name = "Color", Default = "#FF0000"})
    color:Refresh(400)
    local popup = color:Open()
    assert(popup.RequestedSize == V2.new(272, 304) and popup.Root.Size.X.Offset == 272 and popup.Root.Size.Y.Offset == 304, "color popup resize fixture did not apply the requested geometry")
    local wheel = popup.Content:FindFirstChild("HueWheel")
    local hit
    for _, child in ipairs(wheel:GetChildren()) do if child:IsA("TextButton") then hit = child end end
    assert(hit, "radial picker has no pointer hit target")
    local origin, size = wheel.AbsolutePosition, wheel.AbsoluteSize
    hit.InputBegan:Fire(Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + size.X * 0.5, origin.Y + size.Y * 0.5, 0)))
    service.InputChanged:Fire(Mock.input(Enum.UserInputType.MouseMovement, V3.new(origin.X + size.X * 0.5, origin.Y, 0)), false)
    local value = color:GetColor()
    assert(value.R > 0.45 and value.G < 0.05 and value.B > 0.99, "radial hue-wheel drag did not consume dispatched coordinates")
    library:Destroy()
end)

test("hold buttons activate on real release but never on cancellation", function()
    local library, context = makeLibrary()
    local calls = 0
    local button = Widgets.Button(context, {Name = "Hold", HoldDuration = 0, Callback = function() calls += 1 end})
    button:Refresh(400)
    local origin = button.Control.AbsolutePosition
    local point = V3.new(origin.X + 2, origin.Y + 2, 0)
    button.Control.InputBegan:Fire(Mock.input(Enum.UserInputType.MouseButton1, point))
    service.InputEnded:Fire(Mock.input(Enum.UserInputType.MouseButton1, point), false)
    assert(calls == 1, "normal hold release did not activate")
    button.Control.InputBegan:Fire(Mock.input(Enum.UserInputType.MouseButton1, point))
    library.Input:CancelDrag(button)
    assert(calls == 1, "cancelled gesture activated a hold action")
    library:Destroy()
end)

test("timed pointer holds recheck target eligibility before activation", function()
    local library, context = makeLibrary()
    local calls = 0
    local button = Widgets.Button(context, {Name = "Eligibility", HoldDuration = 0.2, Callback = function() calls += 1 end})
    button:Refresh(400)
    local origin = button.Control.AbsolutePosition
    local input = Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + 2, origin.Y + 2, 0))
    button.Control.InputBegan:Fire(input)
    assert(button.Hold ~= nil, "pointer hold did not begin from an eligible target")
    library.CanInteract = function() return false end
    library.Runtime:Step(0.2)
    assert(calls == 0 and button.Hold == nil, "ineligible timed hold still activated")
    library:Destroy()
end)

test("timed pointer holds recheck target eligibility on release", function()
    local library, context = makeLibrary()
    local calls = 0
    local button = Widgets.Button(context, {Name = "Release eligibility", HoldDuration = 0, Callback = function() calls += 1 end})
    button:Refresh(400)
    local origin = button.Control.AbsolutePosition
    local input = Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + 2, origin.Y + 2, 0))
    button.Control.InputBegan:Fire(input)
    assert(button.Hold ~= nil, "zero-duration pointer hold did not begin")
    library.CanInteract = function() return false end
    service.InputEnded:Fire(input, false)
    assert(calls == 0 and button.Hold == nil, "ineligible zero-duration release still activated")
    library:Destroy()
end)

test("replaced timed hold drags cannot cancel their successor", function()
    local library, context = makeLibrary()
    local calls = 0
    local button = Widgets.Button(context, {Name = "Replacement", HoldDuration = 0.2, Callback = function() calls += 1 end})
    button:Refresh(400)
    local origin = button.Control.AbsolutePosition
    local function press()
        return (Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + 2, origin.Y + 2, 0)))
    end
    button.Control.InputBegan:Fire(press())
    local first = button.Hold
    assert(first ~= nil, "initial hold did not start")
    button.Control.InputBegan:Fire(press())
    assert(button.Hold ~= nil and button.Hold ~= first, "old drag callback cancelled the replacement hold")
    library.Runtime:Step(0.2)
    assert(calls == 1, "replacement hold did not complete exactly once")
    library.Input:CancelDrag(button)
    library:Destroy()
end)

test("stale timed hold moves cannot cancel a replacement hold", function()
    local library, context = makeLibrary()
    local button = Widgets.Button(context, {Name = "Move replacement", HoldDuration = 0.2})
    button:Refresh(400)
    local origin = button.Control.AbsolutePosition
    local firstInput = Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + 2, origin.Y + 2, 0))
    local replacementInput = Mock.input(Enum.UserInputType.MouseButton1, V3.new(origin.X + 3, origin.Y + 3, 0))
    button.Control.InputBegan:Fire(firstInput)
    local first = button.Hold
    local replaced = false
    library.CanInteract = function()
        if not replaced then
            replaced = true
            button:_BeginHold(replacementInput)
        end
        return false
    end
    service.InputChanged:Fire(Mock.input(Enum.UserInputType.MouseMovement, V3.new(origin.X + 4, origin.Y + 4, 0)), false)
    assert(replaced and button.Hold ~= nil and button.Hold ~= first, "stale move callback cancelled the replacement hold")
    library.Input:CancelDrag(button)
    library:Destroy()
end)

test("timed pointer holds recheck current bounds after reflow", function()
    local library, context = makeLibrary()
    local calls = 0
    local button = Widgets.Button(context, {Name = "Reflow eligibility", HoldDuration = 0.2, Callback = function() calls += 1 end})
    button:Refresh(400)
    local origin = button.Control.AbsolutePosition
    local point = V3.new(origin.X + 2, origin.Y + 2, 0)
    button.Control.InputBegan:Fire(Mock.input(Enum.UserInputType.MouseButton1, point))
    assert(button.Hold ~= nil, "pointer hold did not begin before reflow")
    button:Refresh(160)
    assert(not Util.Contains(button.Control, point), "fixture reflow did not move the control away from the held pointer")
    library.Runtime:Step(0.2)
    assert(calls == 0 and button.Hold == nil, "timed hold activated after reflow moved its control away from the pointer")
    library:Destroy()
end)

print("PONCHO_OFFLINE_RESULT", passed, failed)
assert(failed == 0, "offline integration regressions failed")
