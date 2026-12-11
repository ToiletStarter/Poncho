local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Task = require("@lune/task")
local Roblox = require("@lune/roblox")
local Mock = require("./mock_ui")
local environment, warnings = Mock.environment()
local original = environment.game.GetService
local shared = {}
local parent = Mock.instance("Folder")
environment.getgenv = function() return shared end
environment.gethui = function() return parent end
function environment.game:GetService(name)
    if name == "TextService" then return {GetTextBoundsAsync = function(_, params) return Roblox.Vector2.new(#params.Text * params.Size * 0.5, params.Size) end} end
    if name == "HttpService" then return {JSONEncode = function(_, value) return Serde.encode("json", value) end, JSONDecode = function(_, value) return Serde.decode("json", value) end} end
    return original(self, name)
end
local modules = {}
local function loadModule(name)
    if not modules[name] then modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})() end
    return modules[name]
end
environment.require = loadModule
local passed, failed = 0, 0
local context = {prepare = function(ui) ui.Layer.Size = Roblox.UDim2.fromOffset(1000, 900) end}
function context.test(name, callback)
    table.clear(warnings)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    Task.wait()
    if ok and #warnings > 0 then ok = false; detail = table.concat(warnings, "\n") end
    if ok then passed += 1 else failed += 1 end
    print(ok and "WINDOW_PASS" or "WINDOW_FAIL", name, ok and "" or detail)
end
local suite = Luau.load(FS.readFile("tests/window_contract.luau"), {environment = environment})()
suite(loadModule("Core"), context)
parent:Destroy()
print("PONCHO_WINDOW_RESULT", passed, failed)
assert(failed == 0, "window contracts failed")
