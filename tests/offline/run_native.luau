local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Task = require("@lune/task")
local Process = require("@lune/process")
local Roblox = require("@lune/roblox")
local Mock = require("./mock_ui")
local environment, warnings = Mock.environment()
local original = environment.game.GetService
local shared, files, clipboard = {}, {}, ""
local parent = Mock.instance("Folder")
local guiServiceSignal = Mock.signal()
local selectedObject = nil
local readOnlyGuiService = setmetatable({}, {
    __index = function(_, property)
        if property == "ReducedMotionEnabled" then return false end
        if property == "GetPropertyChangedSignal" then
            return function(_, changed)
                assert(changed == "ReducedMotionEnabled")
                return guiServiceSignal
            end
        end
        if property == "SelectedObject" then return selectedObject end
        return nil
    end,
    __newindex = function(_, property, value)
        if property == "SelectedObject" then
            selectedObject = value
            return
        end
        error("GuiService fixture is read-only")
    end,
})
environment.getgenv = function() return shared end
environment.gethui = function() return parent end
environment.makefolder = function() end
environment.readfile = function(path) assert(files[path], "missing fixture file"); return files[path] end
environment.writefile = function(path, value) files[path] = value end
environment.isfile = function(path) return files[path] ~= nil end
environment.delfile = function(path) files[path] = nil end
environment.listfiles = function(folder) local result = {}; for path in pairs(files) do if path:sub(1, #folder + 1) == folder .. "/" then result[#result + 1] = path end end; return result end
environment.setclipboard = function(value) clipboard = value end
environment.getclipboard = function() return clipboard end
function environment.game:GetService(name)
    if name == "TextService" then return {GetTextBoundsAsync = function(_, params) local height, widest = 0, 0; for line in (params.Text .. "\n"):gmatch("(.-)\n") do local width = #line * params.Size * 0.5; local available = math.max(1, params.Width); height += math.max(1, math.ceil(width / available)) * params.Size * 1.3; widest = math.max(widest, math.min(available, width)) end; return Roblox.Vector2.new(widest, height) end} end
    if name == "HttpService" then return {JSONEncode = function(_, value) return Serde.encode("json", value) end, JSONDecode = function(_, value) return Serde.decode("json", value) end} end
    if name == "GuiService" then return readOnlyGuiService end
    return original(self, name)
end
local modules = {}
local function loadModule(name)
    if not modules[name] then modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})() end
    return modules[name]
end
environment.require = loadModule
local passed, failed = 0, 0
local context = {modules = modules, prepare = function(ui) ui.Layer.Size = Roblox.UDim2.fromOffset(1000, 900) end}
environment.TweenInfo = {new = function(time) return {Time = time} end}
function context.prepareAnimation(animation)
    animation._services.TweenService = {Create = function()
        local tween = {Completed = Mock.signal()}
        function tween:Play() self.Played = true end
        function tween:Cancel() self.Cancelled = true; self.Completed:Fire() end
        return tween
    end}
end
for _, module in ipairs({"Core", "Layout", "Theme", "Input", "Config", "Ownership", "Runtime", "Widgets"}) do loadModule(module) end
function context.test(name, callback)
    table.clear(warnings)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    Task.wait()
    if ok and #warnings > 0 then ok = false; detail = table.concat(warnings, "\n") end
    if ok then passed += 1 else failed += 1 end
    print(ok and "LOCAL_CONTRACT_PASS" or "LOCAL_CONTRACT_FAIL", name, ok and "" or detail)
end
local names = #Process.args > 0 and Process.args or {"window", "core_edges"}
for _, name in ipairs(names) do
    assert(name:match("^[%w_]+$"), "invalid suite name")
    local suite = Luau.load(FS.readFile("tests/" .. name .. "_contract.luau"), {environment = environment})()
    suite(loadModule("Core"), context)
end
parent:Destroy()
print("PONCHO_LOCAL_CONTRACT_RESULT", passed, failed)
assert(failed == 0, "local native-contract fixtures failed")
