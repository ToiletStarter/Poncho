local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Mock = require("./mock_ui")

local environment = Mock.environment()
local service = environment.game.GetService
function environment.game:GetService(name)
    if name == "HttpService" then
        return {
            JSONEncode = function(_, value) return Serde.encode("json", value) end,
            JSONDecode = function(_, value) return Serde.decode("json", value) end,
        }
    end
    return service(self, name)
end

local transportFiles = {}
local transportClipboard = ""
environment.readfile = function(path)
    assert(transportFiles[path] ~= nil, "fixture file not found")
    return transportFiles[path]
end
environment.writefile = function(path, value)
    transportFiles[path] = value
end
environment.isfile = function(path)
    return transportFiles[path] ~= nil
end
environment.delfile = function(path)
    transportFiles[path] = nil
end
environment.makefolder = function() end
environment.listfiles = function(folder)
    local result = {}
    for path in pairs(transportFiles) do
        if path:sub(1, #folder + 1) == folder .. "/" then
            result[#result + 1] = path
        end
    end
    return result
end
environment.setclipboard = function(value)
    transportClipboard = value
end
environment.getclipboard = function()
    return transportClipboard
end

local modules = {}
local function loadModule(name)
    if not modules[name] then
        modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})()
    end
    return modules[name]
end

environment.require = loadModule
local Config = loadModule("Config")
local passed, failed = 0, 0

local function test(name, callback)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok then passed += 1 else failed += 1 end
    print(ok and "CONFIG_EDGES_PASS" or "CONFIG_EDGES_FAIL", name, ok and "" or detail)
end

local function makeConfig(functions)
    return Config.new({
        Folder = "ConfigEdges",
        Namespace = "native",
        Profile = "default",
        Adapter = {Functions = functions},
    })
end

test("lists direct profiles from absolute Windows listfiles paths", function()
    local config = makeConfig({
        makefolder = function() end,
        listfiles = function()
            return {
                "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\Alpha.json",
                "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\beta.json",
                "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\nested\\ignored.json",
                "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\CON.json",
            }
        end,
    })
    local profiles = config:List()
    assert(#profiles == 2, "absolute Windows entries were not recognized")
    assert(profiles[1] == "Alpha" and profiles[2] == "beta")
end)

test("rejects markerless future schemas instead of treating them as legacy values", function()
    local files = {}
    local config = makeConfig({
        makefolder = function() end,
        readfile = function(path)
            assert(files[path] ~= nil, "fixture file not found")
            return files[path]
        end,
        writefile = function(path, value)
            files[path] = value
        end,
        isfile = function(path)
            return files[path] ~= nil
        end,
    })
    local path = config:Path("future")
    local payload = config:Encode({SchemaVersion = 3, Enabled = false})
    assert(type(payload) == "string")
    files[path] = payload
    local values, loaded = config:Load("future")
    assert(loaded == false, "future schema marker was accepted as legacy data")
    assert(next(values) == nil)
    assert(config.LastError == "unsupported schema version")
end)

test("rejects Windows case aliases before duplicate can overwrite its source", function()
    local files = {}
    local writes = 0
    local function key(path)
        return string.lower(path:gsub("\\", "/"))
    end
    local config = makeConfig({
        makefolder = function() end,
        readfile = function(path)
            local value = files[key(path)]
            assert(value ~= nil, "fixture file not found")
            return value
        end,
        writefile = function(path, value)
            writes += 1
            files[key(path)] = value
        end,
        isfile = function(path)
            return files[key(path)] ~= nil
        end,
    })
    assert(config:Save({Value = "original"}, "source"))
    writes = 0
    local duplicated, detail = config:Duplicate("source", "SOURCE")
    assert(duplicated == false, "case-only aliases were allowed to duplicate")
    assert(detail == "source and destination profiles must differ")
    assert(writes == 0, "case-only duplicate wrote through the source alias")
    local values, loaded = config:Load("source")
    assert(loaded and values.Value == "original")
end)

test("save snapshots one state and rejects overlapping writes to the same profile", function()
    local files = {}
    local paused = false
    local config = makeConfig({
        makefolder = function() end,
        readfile = function(path)
            local value = files[path]
            assert(value ~= nil, "fixture file not found")
            return value
        end,
        writefile = function(path, value)
            if not paused then
                paused = true
                coroutine.yield("write paused")
            end
            files[path] = value
        end,
        isfile = function(path)
            return files[path] ~= nil
        end,
    })
    assert(config:SetMetadata({Revision = "old"}))
    local values = {Revision = "old"}
    local first = coroutine.create(function()
        return config:Save(values, "shared")
    end)
    local started, reason = coroutine.resume(first)
    assert(started and reason == "write paused", "first save did not pause inside its transport")
    values.Revision = "mutated"
    config.Metadata.Revision = "mutated"
    local overlapping, detail = config:Save({Revision = "new"}, "shared")
    assert(overlapping == false and detail == "save already in progress", "overlapping save was not rejected")
    assert(coroutine.resume(first))
    local loaded, saved = config:Load("shared")
    assert(saved and loaded.Revision == "old", "write payload drifted after encoding")
    assert(config.Values.Revision == "old" and config.Metadata.Revision == "old", "in-memory state differed from the saved snapshot")
    assert(config:Save({Revision = "new"}, "shared"), "completed save did not release its profile lock")
    loaded, saved = config:Load("shared")
    assert(saved and loaded.Revision == "new")
end)

test("save validates values and metadata before snapshotting deep tables", function()
    local files = {}
    local writes = 0
    local previousPairs = environment.pairs
    local inheritedPairs = pairs
    local sentinel = nil
    local reachedSentinel = false
    environment.pairs = function(value)
        if value == sentinel then
            reachedSentinel = true
            error("deep table was reached before validation")
        end
        return inheritedPairs(value)
    end
    local completed, detail = xpcall(function()
        local isolatedConfig = Luau.load(FS.readFile("src/Config.luau"), {environment = environment})()
        local config = isolatedConfig.new({
            Folder = "ConfigEdges",
            Namespace = "native",
            Profile = "default",
            Adapter = {
                Functions = {
                    makefolder = function() end,
                    readfile = function(path)
                        local value = files[path]
                        assert(value ~= nil, "fixture file not found")
                        return value
                    end,
                    writefile = function(path, value)
                        writes += 1
                        files[path] = value
                    end,
                    isfile = function(path)
                        return files[path] ~= nil
                    end,
                },
            },
        })
        local function deepTable()
            local root = {}
            local current = root
            for _ = 1, 33 do
                local nextValue = {}
                current.Next = nextValue
                current = nextValue
            end
            return root, current
        end
        local function assertValidatedBeforeSnapshot(values, metadata, deepSentinel)
            config.Metadata = metadata
            sentinel = deepSentinel
            reachedSentinel = false
            local saved, saveDetail = config:Save(values, "depth")
            assert(saved == false and saveDetail == "config is too deep")
            assert(config.LastError == "config is too deep")
            assert(reachedSentinel == false, "validation traversed beyond its depth boundary")
            sentinel = nil
        end
        local deepValues, valuesSentinel = deepTable()
        assertValidatedBeforeSnapshot(deepValues, {}, valuesSentinel)
        local deepMetadata, metadataSentinel = deepTable()
        assertValidatedBeforeSnapshot({}, deepMetadata, metadataSentinel)
        assert(writes == 0, "invalid input reached the file transport")
    end, debug.traceback)
    environment.pairs = previousPairs
    assert(completed, detail)
end)

local nativeContract = Luau.load(FS.readFile("tests/config_edges_contract.luau"), {environment = environment})()
nativeContract(nil, {modules = {Config = Config}, test = test})

local existingConfigContract = Luau.load(FS.readFile("tests/config_contract.luau"), {environment = environment})()
existingConfigContract(Config, {test = test})

print("PONCHO_CONFIG_EDGES_RESULT", passed, failed)
assert(failed == 0, "config edge regressions failed")
