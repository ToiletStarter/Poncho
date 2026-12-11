local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Roblox = require("@lune/roblox")
local Serde = require("@lune/serde")
local Mock = require("./mock_ui")

local environment, warnings = Mock.environment()
local original = environment.game.GetService
local shared, files, clipboard = {}, {}, ""
local parent = Mock.instance("Folder")
environment.getgenv = function() return shared end
environment.gethui = function() return parent end
environment.makefolder = function() end
environment.isfolder = function() return true end
environment.readfile = function(path) assert(files[path], "missing fixture file"); return files[path] end
environment.writefile = function(path, value) files[path] = value end
environment.isfile = function(path) return files[path] ~= nil end
environment.delfile = function(path) files[path] = nil end
environment.listfiles = function(folder) local result = {}; for path in pairs(files) do if path:sub(1, #folder + 1) == folder .. "/" then result[#result + 1] = path end end; return result end
environment.setclipboard = function(value) clipboard = value end
environment.getclipboard = function() return clipboard end
environment.game.PlaceId = 0
function environment.game:GetService(name)
    if name == "TextService" then return {GetTextBoundsAsync = function(_, params) local height, widest = 0, 0; for line in (params.Text .. "\n"):gmatch("(.-)\n") do local width = #line * params.Size * 0.5; local available = math.max(1, params.Width); height += math.max(1, math.ceil(width / available)) * params.Size * 1.3; widest = math.max(widest, math.min(available, width)) end; return Roblox.Vector2.new(widest, height) end} end
    if name == "HttpService" then return {JSONEncode = function(_, value) return Serde.encode("json", value) end, JSONDecode = function(_, value) return Serde.decode("json", value) end} end
    return original(self, name)
end
environment.TweenInfo = {new = function(...) return {...} end}

local modules = {}
local function loadModule(name)
    if modules[name] then
        return modules[name]
    end
    local source = FS.readFile("src/" .. name .. ".luau")
    local chunk = Luau.load(source, {environment = environment})
    local value = chunk()
    modules[name] = value
    return value
end

environment.require = loadModule

local Util = loadModule("Util")
local Ownership = loadModule("Ownership")
local Signal = loadModule("Signal")
local Popup = loadModule("Popup")
local V2 = Roblox.Vector2
local U2 = Roblox.UDim2

local passed = 0
local failed = 0

local function test(name, callback)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok then
        passed += 1
    else
        failed += 1
    end
    print(ok and "POPUP_REVIEW_PASS" or "POPUP_REVIEW_FAIL", name, ok and "" or detail)
end

local function near(actual, expected, label)
    assert(math.abs(actual - expected) < 0.001, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeLibrary()
    local library = {
        Scope = Ownership.new(),
        Style = {Scale = 1, CornerRadius = 10},
        Flags = {DisableAnimations = false, AnimationSpeed = 1},
        Errors = {},
    }
    library.Layer = Util.Create("Frame", {Name = "Layer", Size = U2.fromOffset(1000, 900)})
    library.PopupLayer = Util.Create("Frame", {Name = "PopupLayer", BackgroundTransparency = 1, Size = U2.fromScale(1, 1)}, library.Layer)
    library.Input = {Began = Signal.new()}
    library.Theme = {
        Get = function()
            return Roblox.Color3.fromRGB(30, 30, 30)
        end,
        Bind = function()
        end,
    }
    library.Layout = {}
    function library.Layout:Round(instance, radius)
        return Util.Create("UICorner", {CornerRadius = Roblox.UDim.new(0, radius or 10)}, instance)
    end
    function library.Layout:Stroke(instance)
        return Util.Create("UIStroke", {Transparency = 0.2}, instance)
    end
    library.Animation = {Tweens = {}}
    function library.Animation:Tween(target, duration, goals)
        self.Tweens[#self.Tweens + 1] = {Target = target, Duration = duration, Goals = goals}
        for property, value in pairs(goals) do
            target[property] = value
        end
    end
    function library.Animation:Cancel()
        return true
    end
    library.Runtime = {Delays = {}}
    function library.Runtime:Delay(seconds, callback, scope)
        local handle = {Active = true}
        function handle:Destroy()
            self.Active = false
        end
        handle.Disconnect = handle.Destroy
        handle.Cancel = handle.Destroy
        self.Delays[#self.Delays + 1] = {Handle = handle, Callback = callback, Seconds = seconds}
        if scope then
            scope:Give(handle)
        end
        return handle
    end
    function library.Runtime:Flush()
        local delays = table.clone(self.Delays)
        table.clear(self.Delays)
        for _, record in ipairs(delays) do
            if record.Handle.Active then
                record.Handle.Active = false
                record.Callback()
            end
        end
    end
    function library.Runtime:ActiveCount()
        local count = 0
        for _, record in ipairs(self.Delays) do
            if record.Handle.Active then
                count += 1
            end
        end
        return count
    end
    function library:_DisposeTree(root)
        root:Destroy()
    end
    function library:_Error(detail)
        self.Errors[#self.Errors + 1] = tostring(detail)
    end
    library.Popup = library.Scope:Give(Popup.new(library))
    function library:Destroy()
        self.Scope:Destroy()
        self.Input.Began:Destroy()
        self.Layer:Destroy()
    end
    return library
end

local function makeOwner(library)
    return {Scope = library.Scope:Give(Ownership.new())}
end

local function scaleFor(viewport, size, styleScale)
    return math.min(styleScale, math.max(0.1, (viewport.X - 12) / size.X), math.max(0.1, (viewport.Y - 12) / size.Y))
end

test("reflow and resize recompute effective scale while preserving requested size", function()
    local library = makeLibrary()
    local owner = makeOwner(library)
    local anchor = Util.Create("Frame", {Position = U2.fromOffset(960, 840), Size = U2.fromOffset(20, 20)}, library.Layer)
    local record = library.Popup:Open(owner, anchor, V2.new(300, 200), function()
    end)
    assert(record ~= nil, "popup did not open")
    local scale = record.Root:FindFirstChildOfClass("UIScale")

    library.Layer.Size = U2.fromOffset(250, 170)
    library.Style.Scale = 1.5
    library.Popup:Reflow()

    local shrunk = scaleFor(V2.new(250, 170), V2.new(300, 200), 1.5)
    near(record.BaseScale, shrunk, "reflow base scale")
    near(scale.Scale, shrunk, "reflow UIScale")
    assert(record.Root.Size.X.Offset == 300 and record.Root.Size.Y.Offset == 200, "reflow changed requested logical size")
    assert(record.Root.Position.X.Offset == 7 and record.Root.Position.Y.Offset == 6, "reflow did not clamp the anchor position")
    assert(record.Root.AbsoluteSize.X <= 238 and record.Root.AbsoluteSize.Y <= 158, "reflow did not fit the popup to the shrunken layer")

    library.Layer.Size = U2.fromOffset(600, 500)
    library.Style.Scale = 1.25
    library.Popup:Reflow()

    local grown = scaleFor(V2.new(600, 500), V2.new(300, 200), 1.25)
    near(record.BaseScale, grown, "grown base scale")
    near(scale.Scale, grown, "grown UIScale")
    assert(record.Root.Position.X.Offset == 219 and record.Root.Position.Y.Offset == 244, "grown layer position was not clamped")

    record:Resize(V2.new(800, 700))

    local resized = scaleFor(V2.new(600, 500), V2.new(800, 700), 1.25)
    near(record.BaseScale, resized, "resize base scale")
    near(scale.Scale, resized, "resize UIScale")
    assert(record.Root.Size.X.Offset == 800 and record.Root.Size.Y.Offset == 700, "resize changed requested logical size")
    assert(record.Root.AbsoluteSize.X <= 588.001 and record.Root.AbsoluteSize.Y <= 488.001, "resize did not fit the popup to the current layer")

    record:Close(false)
    local exitTween = library.Animation.Tweens[#library.Animation.Tweens]
    near(exitTween.Goals.Scale, resized * 0.98, "exit animation used stale scale")
    library.Runtime:Flush()
    assert(record.Destroyed and library.Popup.Active == nil and #library.Popup.Entries == 0, "exit cleanup did not complete")
    assert(owner.Scope:Count() == 0 and library.Runtime:ActiveCount() == 0, "popup ownership or runtime work leaked")
    library:Destroy()
end)

test("modal backdrop tracks its center target during reflow", function()
    local library = makeLibrary()
    local owner = makeOwner(library)
    local target = Util.Create("Frame", {Position = U2.fromOffset(100, 120), Size = U2.fromOffset(300, 200)}, library.Layer)
    local record = library.Popup:Open(owner, nil, V2.new(180, 120), function()
    end, {Modal = true, Center = true, CenterTarget = target})
    assert(record and record.Backdrop, "modal popup did not create a backdrop")
    assert(record.Backdrop.Position == U2.fromOffset(100, 120) and record.Backdrop.Size == U2.fromOffset(300, 200), "modal backdrop did not use initial target bounds")
    target.Position = U2.fromOffset(240, 260)
    target.Size = U2.fromOffset(320, 220)
    library.Popup:Reflow()
    assert(record.Backdrop.Position == U2.fromOffset(240, 260) and record.Backdrop.Size == U2.fromOffset(320, 220), "modal backdrop did not follow its moved center target")
    library:Destroy()
end)

local function errorCount(errors, needle)
    local count = 0
    for _, detail in ipairs(errors) do
        if string.find(detail, needle, 1, true) then
            count += 1
        end
    end
    return count
end

test("throwing close callbacks cannot block popup cleanup", function()
    local library = makeLibrary()
    local owner = makeOwner(library)
    local firstCalls = 0
    local first = library.Popup:Open(owner, nil, V2.new(180, 120), function()
    end, {
        OnClose = function()
            firstCalls += 1
            error("first close callback")
        end,
    })
    assert(first ~= nil, "first popup did not open")

    local reopened = library.Popup:Open(owner, nil, V2.new(180, 120), function()
    end)
    assert(reopened ~= nil and library.Popup.Active == reopened, "throwing close callback blocked reopening")
    assert(first.Destroyed and firstCalls == 1, "first close callback was not isolated exactly once")
    assert(errorCount(library.Errors, "first close callback") == 1, "first close callback error was not reported exactly once")

    library.Popup:Close(true)
    assert(reopened.Destroyed and library.Popup.Active == nil and #library.Popup.Entries == 0, "normal close did not continue after callback failure")

    local released = false
    local failedCalls = 0
    local failed = library.Popup:Open(owner, nil, V2.new(180, 120), function(_, scope)
        scope:Give(function()
            released = true
        end)
        error("popup builder failure")
    end, {
        OnClose = function()
            failedCalls += 1
            error("failed builder close callback")
        end,
    })
    assert(failed == nil, "failed builder returned a popup")
    assert(released and failedCalls == 1, "failed builder cleanup did not complete")
    assert(errorCount(library.Errors, "failed builder close callback") == 1, "failed builder close callback error was not reported exactly once")
    assert(errorCount(library.Errors, "popup builder failure") == 1, "builder error was not reported exactly once")
    assert(library.Popup.Active == nil and #library.Popup.Entries == 0 and owner.Scope:Count() == 0, "failed builder leaked popup ownership")

    local destroyCalls = 0
    local final = library.Popup:Open(owner, nil, V2.new(180, 120), function()
    end, {
        OnClose = function()
            destroyCalls += 1
            error("destroy close callback")
        end,
    })
    assert(final ~= nil, "final popup did not open")
    library.Popup:Destroy()
    assert(final.Destroyed and destroyCalls == 1, "popup destroy did not finish after close callback failure")
    assert(errorCount(library.Errors, "destroy close callback") == 1, "destroy close callback error was not reported exactly once")
    assert(library.Popup.Active == nil and #library.Popup.Entries == 0 and owner.Scope:Count() == 0 and library.Runtime:ActiveCount() == 0, "global popup cleanup leaked ownership or runtime work")
    library:Destroy()
end)

test("reentrant closing destroys a popup once", function()
    local library = makeLibrary()
    local owner = makeOwner(library)
    local closed = 0
    local record
    record = library.Popup:Open(owner, nil, V2.new(180, 120), function()
    end, {
        OnClosing = function()
            record:Destroy()
        end,
        OnClose = function()
            closed += 1
        end,
    })
    assert(record ~= nil, "reentrant popup did not open")
    record:Destroy()
    assert(record.Destroyed and closed == 1 and library.Popup.Active == nil and #library.Popup.Entries == 0, "reentrant destruction finalized the popup more than once")
    library:Destroy()
end)

test("destroyed owners reject popup construction", function()
    local library = makeLibrary()
    local owner = makeOwner(library)
    owner.Scope:Destroy()
    local opened, record = pcall(function()
        return library.Popup:Open(owner, nil, V2.new(180, 120), function()
        end)
    end)
    assert(opened and record == nil and library.Popup.Active == nil and #library.Popup.Entries == 0, "popup construction through a destroyed owner escaped its lifecycle guard")
    library:Destroy()
end)

test("replacement reopening revalidates lifecycle after close callbacks", function()
    local library = makeLibrary()
    local owner = makeOwner(library)
    local ownerFirst = library.Popup:Open(owner, nil, V2.new(180, 120), function()
    end, {
        OnClosing = function()
            owner.Scope:Destroy()
        end,
    })
    local ownerBuilderCalls = 0
    local ownerOpened, ownerReplacement = pcall(function()
        return library.Popup:Open(owner, nil, V2.new(180, 120), function()
            ownerBuilderCalls += 1
        end)
    end)
    assert(ownerOpened and ownerReplacement == nil and ownerBuilderCalls == 0, "replacement built after a close callback destroyed its owner")
    assert(ownerFirst.Destroyed and library.Popup.Active == nil and #library.Popup.Entries == 0, "owner teardown left a replacement popup registered")
    library:Destroy()

    local managerLibrary = makeLibrary()
    local managerOwner = makeOwner(managerLibrary)
    local managerFirst = managerLibrary.Popup:Open(managerOwner, nil, V2.new(180, 120), function()
    end, {
        OnClosing = function()
            managerLibrary.Popup:Destroy()
        end,
    })
    local managerBuilderCalls = 0
    local managerOpened, managerReplacement = pcall(function()
        return managerLibrary.Popup:Open(managerOwner, nil, V2.new(180, 120), function()
            managerBuilderCalls += 1
        end)
    end)
    assert(managerOpened and managerReplacement == nil and managerBuilderCalls == 0, "replacement built after a close callback destroyed its manager")
    assert(managerFirst.Destroyed and managerLibrary.Popup.Active == nil and #managerLibrary.Popup.Entries == 0, "manager teardown left a replacement popup registered")
    managerLibrary:Destroy()
end)

test("fixture signals enforce blocked window interaction gates", function()
    local Core = loadModule("Core")
    local ui = Core.new({Name = "PopupReviewWindow", ConfigNamespace = "popup_review_window", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true, SessionKey = false})
    ui.Layer.Size = U2.fromOffset(1000, 900)
    local window = ui:CreateWindow({Id = "fixture-window", Title = "Fixture window", Size = U2.fromOffset(500, 360)})
    local checks = 0
    local focused = false
    ui.CanInteract = function()
        checks += 1
        return false
    end
    ui._FocusWindow = function()
        focused = true
    end
    local press = {UserInputType = Roblox.Enum.UserInputType.MouseButton1, KeyCode = nil, Position = Roblox.Vector3.new(24, 24, 0)}
    window.Titlebar.InputBegan:Fire(press)
    assert(not window.Dragging, "blocked fixture menu started a titlebar drag")
    window.ResizeHandle.InputBegan:Fire(press)
    assert(not window.Resizing, "blocked fixture menu started a resize")
    window.Root.InputBegan:Fire(press)
    assert(not focused and checks >= 3, "blocked fixture menu still focused the window")
    ui:Unload()
end)

print("POPUP_REVIEW_RESULT", passed, failed)
assert(failed == 0, "popup review regressions failed")
