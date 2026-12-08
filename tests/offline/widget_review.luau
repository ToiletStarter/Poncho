local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Roblox = require("@lune/roblox")
local Mock = require("./mock_ui")

local environment, warnings, _, heartbeat = Mock.environment()
local modules = {}
local function loadModule(name)
    if not modules[name] then modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})() end
    return modules[name]
end
environment.require = loadModule
local Poncho = loadModule("Core")
local Ownership = loadModule("Ownership")
local Runtime = loadModule("Runtime")
local Input = loadModule("Input")
local Theme = loadModule("Theme")
local Layout = loadModule("Layout")
local Window = loadModule("Window")
local Util = loadModule("Util")
local Signal = loadModule("Signal")
local passed, failed = 0, 0

local function withSection(callback)
    local library = setmetatable({Widgets = {}, WidgetSet = {}, FlagWidgets = {}, SearchEntries = {}, SearchIndex = {}, Loaded = {}, Errors = {}, Pinned = {}, Windows = {}, RegisteredWidgets = {}, LoadedWindows = {}, Style = {Scale = 1, CornerRadius = 10, BorderIntensity = 0.8}, Flags = {DisableAnimations = true, AnimationSpeed = 1}, AutoSave = false}, Poncho)
    library.Owner = Ownership.new()
    library.Scope = library.Owner
    library.StyleChanged = library.Owner:Give(Signal.new())
    library.Runtime = library.Owner:Give(Runtime.new(heartbeat))
    library.Input = library.Owner:Give(Input.new(library.Runtime))
    library.Animation = {Cancel = function() end, CancelTree = function() end, Tween = function(_, target, _, goals) for key, value in pairs(goals) do target[key] = value end end}
    library.Theme = library.Owner:Give(Theme.new(library.Animation))
    library.Layout = library.Owner:Give(Layout.new(library))
    library.Layout.Measure = function(_, text, size) return #text * (size or 13) * 0.5 end
    library.Layer = Util.Create("Frame", {Size = Roblox.UDim2.fromOffset(1000, 900)})
    library.WindowLayer = library.Layer
    library.Popup = {Close = function() end, CloseOwner = function() end}
    local window = Window.new(library, {Title = "Widget contract"})
    library:_RegisterWindow(window)
    local section = window:Tab({Name = "Contract"}):Section({Name = "Custom widgets"})
    local ok, detail = xpcall(function() callback(library, section, window) end, function(detail) return debug.traceback(tostring(detail), 2) end)
    library.Owner:Destroy()
    library.Layer:Destroy()
    assert(ok, detail)
end

local function test(name, callback)
    table.clear(warnings)
    local ok, detail = xpcall(function() withSection(callback) end, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok and #warnings > 0 then ok = false; detail = table.concat(warnings, "\n") end
    if ok then passed += 1 else failed += 1 end
    print(ok and "WIDGET_REVIEW_PASS" or "WIDGET_REVIEW_FAIL", name, ok and "" or detail)
end

test("nil factory returns roll back created roots and adopted resources", function(library, section)
    local roots, owned, released = #section.Columns[1]:GetChildren(), section.Scope:Count(), 0
    library.RegisteredWidgets.Broken = function(context)
        Util.Create("Frame", {Name = "Orphan"}, context.Container)
        context.Section.Scope:Give(function() released += 1 end)
        return nil
    end
    assert(not pcall(function() section:Widget("Broken") end), "nil widget was accepted")
    assert(#section.Columns[1]:GetChildren() == roots, "failed factory retained a root")
    assert(section.Scope:Count() == owned and released == 1, "failed factory retained adopted resources")
    assert(#library.Widgets == 0 and #section.Widgets == 0, "failed factory retained registry entries")
end)

local function customFactory(context, options)
    local root = Util.Create("Frame", {Name = options.Name or "Custom", Size = Roblox.UDim2.fromOffset(100, 28)}, context.Container)
    local widget = {Root = root, Name = options.Name, Flag = options.Flag}
    function widget:Refresh() end
    function widget:Destroy() root:Destroy() end
    return widget
end

test("section teardown unregisters conventional custom widgets and their flags", function(library, section)
    library.RegisteredWidgets.Custom = customFactory
    local custom = section:Widget("Custom", {Name = "Custom", Flag = "custom_flag"})
    assert(library.FlagWidgets.custom_flag == custom)
    section:Destroy()
    assert(#library.Widgets == 0, "section teardown retained the custom widget registry entry")
    assert(library.FlagWidgets.custom_flag == nil, "section teardown retained the custom flag")
    assert(library.WidgetSet[custom] == nil, "section teardown retained the widget index")
end)

test("initial reflow failures restore widget indexes flags and layout readiness", function(library, section)
    library.RegisteredWidgets.Custom = customFactory
    local previous = section:Widget("Custom", {Name = "Existing", Flag = "existing_flag"})
    library.Loaded.reusable_flag = 17
    local roots, owned = #section.Columns[1]:GetChildren(), section.Scope:Count()
    library.RegisteredWidgets.BadRefresh = function(context, options)
        local widget = customFactory(context, options)
        function widget:Refresh() error("intentional initial reflow failure") end
        return widget
    end
    assert(not pcall(function() section:Widget("BadRefresh", {Name = "Broken", Flag = "reusable_flag"}) end))
    assert(#library.Widgets == 1 and library.Widgets[1] == previous, "failed initial reflow retained a registry entry")
    assert(#section.Widgets == 1 and section.Widgets[1] == previous, "failed initial reflow retained a section entry")
    assert(library.FlagWidgets.reusable_flag == nil and library.FlagWidgets.existing_flag == previous, "rollback corrupted flags")
    assert(library.Loaded.reusable_flag == 17, "failed constructor discarded a pending profile value")
    assert(#section.Columns[1]:GetChildren() == roots and section.Scope:Count() == owned, "rollback leaked roots or owners")
    assert(not section.Reflowing, "failed reflow left the section layout locked")
    assert(section:Widget("Custom", {Name = "Replacement", Flag = "reusable_flag"}), "failed widget flag could not be reused")
end)

test("individual custom teardown releases the public handle without private API calls", function(library, section)
    library.RegisteredWidgets.Custom = customFactory
    local before = section.Scope:Count()
    local custom = section:Widget("Custom", {Name = "Disposable", Flag = "reuse"})
    custom:Destroy()
    assert(#library.Widgets == 0 and #section.Widgets == 0, "direct custom teardown retained a registry entry")
    assert(library.FlagWidgets.reuse == nil and section.Scope:Count() == before, "direct teardown retained its flag or owner")
    assert(custom.Destroyed and custom.Root.Parent == nil)
    custom:Destroy()
    assert(section:Widget("Custom", {Name = "Replacement", Flag = "reuse"}))
end)

test("duplicate custom flags roll back the rejected handle without damaging the prior widget", function(library, section)
    library.RegisteredWidgets.Custom = customFactory
    local existing = section:Widget("Custom", {Name = "Existing", Flag = "shared_flag"})
    local before, disposed = section.Scope:Count(), 0
    library.RegisteredWidgets.Duplicate = function(context, options)
        local widget = customFactory(context, options)
        function widget:Destroy() disposed += 1; self.Root:Destroy() end
        return widget
    end
    assert(not pcall(function() section:Widget("Duplicate", {Name = "Duplicate", Flag = "shared_flag"}) end))
    assert(disposed == 1, "registration failure did not release the completed factory handle")
    assert(#library.Widgets == 1 and #section.Widgets == 1)
    assert(library.FlagWidgets.shared_flag == existing and existing.Root.Parent ~= nil, "duplicate flag failure damaged the existing widget")
    assert(section.Scope:Count() == before)
end)

test("malformed custom handles roll back without orphan roots", function(library, section)
    local before = section.Scope:Count()
    for _, value in ipairs({false, 7, "invalid", {}, {Refresh = function() end, Destroy = function() end}}) do
        library.RegisteredWidgets.Malformed = function(context)
            Util.Create("Frame", {Name = "Malformed root"}, context.Container)
            return value
        end
        assert(not pcall(function() section:Widget("Malformed") end))
        assert(#section.Columns[1]:GetChildren() == 0 and section.Scope:Count() == before, "malformed handle leaked resources")
        assert(#library.Widgets == 0 and #section.Widgets == 0)
    end
end)

test("throwing custom teardown still unregisters disposes and reports once", function(library, section)
    local calls = 0
    library.RegisteredWidgets.Throwing = function(context, options)
        local widget = customFactory(context, options)
        function widget:Destroy() calls += 1; error("intentional custom teardown failure") end
        return widget
    end
    local widget = section:Widget("Throwing", {Name = "Throwing", Flag = "throwing_flag"})
    widget:Destroy()
    widget:Destroy()
    assert(calls == 1 and #library.Errors == 1, "custom cleanup error was lost or duplicated")
    assert(widget.Root.Parent == nil and #library.Widgets == 0 and #section.Widgets == 0)
    assert(library.FlagWidgets.throwing_flag == nil)
end)

test("repeated custom destruction restores theme layout and scope baselines", function(library, section)
    local owned, themed = section.Scope:Count(), #library.Theme.Bindings
    local function layoutCount() local count = 0; for _ in pairs(library.Layout.Bindings) do count += 1 end; return count end
    local layouts = layoutCount()
    library.RegisteredWidgets.Themed = function(context, options)
        local widget = customFactory(context, options)
        context.Library.Theme:Bind(widget.Root, "Surface", "BackgroundColor3")
        context.Library.Layout:Round(widget.Root)
        return widget
    end
    for index = 1, 20 do
        local widget = section:Widget("Themed", {Name = "Themed", Flag = "repeated_flag"})
        widget:Destroy()
        assert(section.Scope:Count() == owned and #library.Theme.Bindings == themed and layoutCount() == layouts, "custom lifetime counts drifted on cycle " .. index)
    end
    assert(#library.Widgets == 0 and #section.Widgets == 0 and library.FlagWidgets.repeated_flag == nil)
end)

test("failed factories unbind descendants before adopted cleanup destroys their hierarchy", function(library, section)
    local themes = #library.Theme.Bindings
    local layouts = 0
    for _ in pairs(library.Layout.Bindings) do layouts += 1 end
    library.RegisteredWidgets.ThemedFailure = function(context)
        local root = Util.Create("Frame", {Name = "Transient"}, context.Container)
        local child = Util.Create("Frame", {Name = "Bound child"}, root)
        context.Library.Theme:Bind(child, "Surface", "BackgroundColor3")
        context.Library.Layout:Round(root)
        context.Section.Scope:Give(function() root:Destroy() end)
        return nil
    end
    assert(not pcall(function() section:Widget("ThemedFailure") end))
    local after = 0
    for _ in pairs(library.Layout.Bindings) do after += 1 end
    assert(#library.Theme.Bindings == themes and after == layouts, "failed factory retained detached theme or layout descendants")
end)

test("failed custom factories remove new library-layer roots outside section columns", function(library, section)
    local sentinel = Util.Create("Frame", {Name = "Preexisting"}, library.Layer)
    local orphan
    library.RegisteredWidgets.Outside = function(context)
        orphan = Util.Create("Frame", {Name = "Outside"}, context.Library.Layer)
        return {Root = orphan}
    end
    assert(not pcall(function() section:Widget("Outside") end))
    assert(orphan.Parent == nil, "malformed factory retained a new root outside section columns")
    assert(sentinel.Parent == library.Layer, "rollback destroyed a preexisting library root")
    assert(#library.Widgets == 0 and #section.Widgets == 0)
end)

print("PONCHO_WIDGET_REVIEW_RESULT", passed, failed)
assert(failed == 0, "widget review regressions failed")
