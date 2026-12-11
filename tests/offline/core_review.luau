local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Mock = require("./mock_ui")

local environment, warnings, _, heartbeat = Mock.environment()
local files = {}
local denyMarkerWrites = false
local denyConfigWrites = false
local pauseConfigWrite = false
local pauseMarkerWrite = false
local pauseConfigRead = false
local getService = environment.game.GetService
function environment.game:GetService(name)
    if name == "HttpService" then
        return {
            JSONEncode = function(_, value) return Serde.encode("json", value) end,
            JSONDecode = function(_, value) return Serde.decode("json", value) end,
        }
    end
    return getService(self, name)
end
environment.isfile = function(path) return files[path] ~= nil end
environment.readfile = function(path)
    if pauseConfigRead and path:sub(-7) == "/B.json" then
        pauseConfigRead = false
        coroutine.yield("read paused")
    end
    assert(files[path], "fixture file not found")
    return files[path]
end
environment.writefile = function(path, value)
    assert(not (denyMarkerWrites and path:find("autoload.txt", 1, true)), "intentional marker write denial")
    assert(not (denyConfigWrites and path:sub(-5) == ".json"), "intentional config write denial")
    if pauseConfigWrite and path:sub(-5) == ".json" then
        pauseConfigWrite = false
        coroutine.yield("write paused")
    end
    if pauseMarkerWrite and path:find("autoload.txt", 1, true) then
        pauseMarkerWrite = false
        coroutine.yield("marker write paused")
    end
    files[path] = value
end
environment.delfile = function(path) files[path] = nil end
environment.makefolder = function() end
local modules = {}
local function loadModule(name)
    if not modules[name] then
        modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})()
    end
    return modules[name]
end
environment.require = loadModule
local Poncho = loadModule("Core")
local Config = loadModule("Config")
local Ownership = loadModule("Ownership")
local Runtime = loadModule("Runtime")
local passed, failed = 0, 0

local function test(name, callback)
    table.clear(files)
    table.clear(warnings)
    denyMarkerWrites = false
    denyConfigWrites = false
    pauseConfigWrite = false
    pauseMarkerWrite = false
    pauseConfigRead = false
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok and #warnings > 0 then ok = false; detail = table.concat(warnings, "\n") end
    if ok then passed += 1 else failed += 1 end
    print(ok and "CORE_REVIEW_PASS" or "CORE_REVIEW_FAIL", name, ok and "" or detail)
end

local function withSession(callback)
    local ui = setmetatable({Widgets = {}, Windows = {}, Loaded = {}, Errors = {}, Style = {}, Flags = {}, AutoloadEnabled = true, AutoSave = true}, Poncho)
    ui.Owner = Ownership.new()
    ui.Runtime = ui.Owner:Give(Runtime.new(heartbeat))
    ui.Theme = {Preset = "Mono", Presets = {}, Serialize = function() return {} end}
    ui.Input = {Label = function() return "RightShift" end, Parse = function(_, value) return value end, CancelCapture = function() end, CancelDrag = function() end}
    ui.Popup = {Close = function() end}
    ui.Config = Config.new({Folder = "PonchoContract", Namespace = "core_review", Profile = "A"})
    assert(ui.Config:Save({value = 1}, "A"))
    assert(ui.Config:Save({value = 2}, "B"))
    local _, loaded = ui.Config:Load("A")
    assert(loaded)
    local ok, detail = xpcall(function() callback(ui) end, function(detail) return debug.traceback(tostring(detail), 2) end)
    ui.Owner:Destroy()
    assert(ok, detail)
end

test("manual save preserves a separately selected startup profile", function()
    withSession(function(ui)
        assert(ui:SetAutoload("B"))
        assert(ui:SaveConfig())
        assert(ui.Config.Profile == "A", "save changed the active editing profile")
        assert(ui.Config:GetAutoload() == "B", "save replaced startup profile B with editing profile A")
    end)
end)

test("debounced autosave preserves the selected startup profile", function()
    withSession(function(ui)
        assert(ui:SetAutoload("B"))
        ui:_QueueSave()
        ui.Runtime:Step(0.5)
        assert(ui.PendingSave == nil, "autosave did not execute")
        assert(ui.Config:GetAutoload() == "B", "autosave replaced the startup profile")
    end)
end)

test("failed autosave remains pending work and blocks a profile switch", function()
    withSession(function(ui)
        ui.Loaded = {value = 9}
        ui:_QueueSave()
        denyConfigWrites = true
        ui.Runtime:Step(0.5)
        local loaded, reason = ui:LoadConfig("B")
        assert(loaded == false and type(reason) == "string" and reason:find("pending save failed", 1, true), "failed autosave allowed a profile switch")
        denyConfigWrites = false
        assert(ui:SaveConfig())
        assert(ui:LoadConfig("B"))
    end)
end)

test("newer autosave retries after an in-flight save completes", function()
    withSession(function(ui)
        ui.Loaded = {value = 1}
        pauseConfigWrite = true
        local first = coroutine.create(function()
            return ui:SaveConfig()
        end)
        local started, reason = coroutine.resume(first)
        assert(started and reason == "write paused", "first save did not pause inside its transport")
        ui.Loaded = {value = 2}
        ui:_QueueSave()
        ui.Runtime:Step(0.5)
        assert(coroutine.resume(first))
        assert(ui.PendingSave ~= nil, "newer autosave was discarded after the older save completed")
        ui.Runtime:Step(0.5)
        local values, loaded = ui.Config:Load("A")
        assert(loaded and values.value == 2, "retried autosave did not persist the newest snapshot")
    end)
end)

test("newer failed autosave survives an older marker completion", function()
    withSession(function(ui)
        ui.Loaded = {value = 1}
        pauseMarkerWrite = true
        local first = coroutine.create(function()
            return ui:SaveConfig()
        end)
        local started, reason = coroutine.resume(first)
        assert(started and reason == "marker write paused", "first save did not pause inside its marker transport")
        ui.Loaded = {value = 2}
        ui:_QueueSave()
        denyConfigWrites = true
        ui.Runtime:Step(0.5)
        assert(ui.Dirty and ui.PendingSave == nil, "newer failed autosave did not remain dirty")
        assert(coroutine.resume(first), "older marker write did not finish")
        assert(ui.Loaded.value == 2, "older marker completion restored its stale snapshot")
        assert(ui.Dirty, "older marker completion cleared newer unsaved work")
        assert(ui.PendingSave ~= nil, "older marker completion did not retry newer unsaved work")
        local switched, switchReason = ui:LoadConfig("B")
        assert(switched == false and type(switchReason) == "string" and switchReason:find("pending save failed", 1, true), "older marker completion allowed a profile switch")
        denyConfigWrites = false
        assert(ui:SaveConfig())
    end)
end)

test("profile switches wait for the newest outgoing revision", function()
    withSession(function(ui)
        ui.Loaded = {value = 1}
        ui:_QueueSave()
        pauseConfigWrite = true
        local switch = coroutine.create(function()
            return ui:LoadConfig("B")
        end)
        local started, reason = coroutine.resume(switch)
        assert(started and reason == "write paused", "outgoing save did not pause inside its transport")
        ui.Loaded = {value = 2}
        ui:_QueueSave()
        local completed, switched, switchReason = coroutine.resume(switch)
        assert(completed, "profile switch coroutine did not finish")
        assert(switched == false and type(switchReason) == "string", "profile switch accepted a stale outgoing save")
        assert(ui.Config.Profile == "A", "profile switch changed the active profile before latest outgoing data saved")
        assert(ui.Dirty and ui.PendingSave ~= nil, "profile switch discarded the outgoing retry")
        ui.Runtime:Step(0.5)
        local values, loaded = ui.Config:Load("A")
        assert(loaded and values.value == 2, "outgoing retry did not save the newest revision to profile A")
    end)
end)

test("profile switches preserve edits made while the incoming profile read is paused", function()
    withSession(function(ui)
        ui.Loaded = {value = 1}
        ui:_QueueSave()
        pauseConfigRead = true
        local switch = coroutine.create(function()
            return ui:LoadConfig("B")
        end)
        local started, reason = coroutine.resume(switch)
        assert(started and reason == "read paused", "incoming profile read did not pause")
        ui.Loaded = {value = 9}
        ui:_QueueSave()
        local completed, switched, switchReason = coroutine.resume(switch)
        assert(completed, "profile switch coroutine did not finish")
        assert(switched == false and type(switchReason) == "string", "profile switch accepted an edit made during incoming read")
        assert(ui.Config.Profile == "A" and ui.Loaded.value == 9, "profile switch replaced outgoing state before retry")
        assert(ui.Dirty and ui.PendingSave ~= nil, "profile switch discarded the outgoing retry after incoming read")
        ui.Runtime:Step(0.5)
        local values, loaded = ui.Config:Load("A")
        assert(loaded and values.value == 9, "outgoing retry did not preserve the edit made during incoming read")
    end)
end)

test("profile switches reject an external save already in progress", function()
    withSession(function(ui)
        ui.Loaded = {value = 1}
        pauseConfigWrite = true
        local save = coroutine.create(function()
            return ui:SaveConfig()
        end)
        local started, reason = coroutine.resume(save)
        assert(started and reason == "write paused", "external save did not pause inside its transport")
        local switched, switchReason = ui:LoadConfig("B")
        assert(switched == false and type(switchReason) == "string", "profile switch ran while another save was in progress")
        assert(ui.Config.Profile == "A", "profile switch changed the active profile during another save")
        assert(coroutine.resume(save), "external save did not finish")
        assert(ui.Config.Profile == "A" and ui.Loaded.value == 1, "external save did not finish on the outgoing profile")
    end)
end)

test("profile switches recheck saves started during an incoming read", function()
    withSession(function(ui)
        pauseConfigRead = true
        local load = coroutine.create(function()
            return ui:LoadConfig("B")
        end)
        local started, reason = coroutine.resume(load)
        assert(started and reason == "read paused", "incoming profile read did not pause")
        pauseConfigWrite = true
        local save = coroutine.create(function()
            return ui:SaveConfig()
        end)
        local saving, saveReason = coroutine.resume(save)
        assert(saving and saveReason == "write paused", "external save did not pause inside its transport")
        local completed, switched, switchReason = coroutine.resume(load)
        assert(completed, "profile switch coroutine did not finish")
        assert(switched == false and type(switchReason) == "string", "profile switch ignored a save started during its incoming read")
        assert(ui.Config.Profile == "A" and ui.Saving, "profile switch changed state while the external save was active")
        assert(coroutine.resume(save), "external save did not finish")
        assert(ui.Config.Profile == "A" and not ui.Saving, "external save did not finish on the outgoing profile")
    end)
end)

test("first save creates an autoload marker when none exists", function()
    withSession(function(ui)
        assert(ui.Config:GetAutoload() == nil)
        assert(ui:SaveConfig())
        assert(ui.Config:GetAutoload() == "A", "first save did not establish the default marker")
    end)
end)

test("cleared autoload remains disabled across manual and automatic saves", function()
    withSession(function(ui)
        assert(ui:SetAutoload("B"))
        assert(ui:ClearAutoload())
        assert(ui:SaveConfig())
        ui:_QueueSave()
        ui.Runtime:Step(0.5)
        assert(ui.Config:GetAutoload() == nil, "save recreated an explicitly disabled marker")
    end)
end)

test("save as changes the editing profile without replacing the startup profile", function()
    withSession(function(ui)
        assert(ui:SetAutoload("B"))
        assert(ui:SaveConfig("C"))
        assert(ui.Config.Profile == "C")
        assert(ui.Config:GetAutoload() == "B", "save as replaced the startup profile")
    end)
end)

test("an existing startup marker survives configuration reconstruction", function()
    withSession(function(ui)
        assert(ui:SetAutoload("B"))
        ui.Config = Config.new({Folder = "PonchoContract", Namespace = "core_review", Profile = "A"})
        assert(ui:SaveConfig())
        assert(ui.Config:GetAutoload() == "B", "reconstructed session overwrote the stored startup marker")
    end)
end)

test("saving repairs an autoload marker whose selected profile was deleted", function()
    withSession(function(ui)
        assert(ui:SetAutoload("B"))
        assert(ui.Config:Delete("B"))
        assert(ui:SaveConfig())
        assert(ui.Config:GetAutoload() == "A", "save retained a marker pointing to a deleted profile")
        local _, loaded = ui.Config:Load(ui.Config:GetAutoload())
        assert(loaded, "repaired startup marker is not loadable")
    end)
end)

test("save reports partial failure when the required startup marker cannot be written", function()
    withSession(function(ui)
        denyMarkerWrites = true
        local returned, ok, detail = pcall(ui.SaveConfig, ui)
        denyMarkerWrites = false
        assert(returned, "marker failure escaped the save API")
        assert(ok == false, "save claimed success despite failing to create its required marker")
        assert(type(detail) == "string" and detail:find("autoload", 1, true), "save did not explain the partial failure")
        assert(ui.Config:IsFile(ui.Config:Path("A")), "partial failure hid a successfully written profile")
        assert(ui.Config:GetAutoload() == nil and #ui.Errors == 1)
    end)
end)

test("partial marker failures retain dirty work and block profile switching", function()
    withSession(function(ui)
        ui.Loaded = {value = 9}
        ui:_QueueSave()
        denyMarkerWrites = true
        ui.Runtime:Step(0.5)
        local loaded, reason = ui:LoadConfig("B")
        assert(loaded == false and type(reason) == "string" and reason:find("pending save failed", 1, true), "partial marker failure allowed a profile switch")
        denyMarkerWrites = false
        assert(ui:SaveConfig())
        assert(ui:LoadConfig("B"))
    end)
end)

print("PONCHO_CORE_REVIEW_RESULT", passed, failed)
assert(failed == 0, "core review regressions failed")
