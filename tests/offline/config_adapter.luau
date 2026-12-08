local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Mock = require("./mock_ui")
local environment = Mock.environment()
local service = environment.game.GetService
function environment.game:GetService(name)
    if name == "HttpService" then return {JSONEncode = function(_, value) return Serde.encode("json", value) end, JSONDecode = function(_, value) return Serde.decode("json", value) end} end
    return service(self, name)
end
local modules = {}
local function loadModule(name)
    if not modules[name] then modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})() end
    return modules[name]
end
environment.require = loadModule
local Config = loadModule("Config")
local Adapter = loadModule("RuntimeAdapter")
local files = {}
local native = Adapter.new({readfile = function(path) assert(files[path], "missing"); return files[path] end, writefile = function(path, value) files[path] = value end, makefolder = function() end, isfile = function(path) return files[path] ~= nil end})
local config = Config.new({Folder = "PonchoContract", Namespace = "adapter", Adapter = native})
assert(config:Save({Enabled = false, Amount = 0}, "native"), "Config ignored its explicit executor adapter")
local values, ok = config:Load("native")
assert(ok and values.Enabled == false and values.Amount == 0)
print("PONCHO_CONFIG_ADAPTER_PASS", "explicit captured native transport saved and read back false and zero")
