return function(Poncho, context)
    local Config = context.modules.Config

    local function makeConfig(functions)
        return Config.new({
            Folder = "ConfigEdges",
            Namespace = "native",
            Profile = "default",
            Adapter = {Functions = functions},
        })
    end

    context.test("config edges lists direct profiles from absolute Windows listfiles paths", function()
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
        assert(#profiles == 2)
        assert(profiles[1] == "Alpha" and profiles[2] == "beta")
    end)

    context.test("config edges reject markerless future schemas", function()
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
        assert(loaded == false and next(values) == nil)
        assert(config.LastError == "unsupported schema version")
    end)

    context.test("autoload requires an existing readable profile", function()
        local files = {}
        local config = makeConfig({makefolder = function() end, readfile = function(path) assert(files[path], "missing"); return files[path] end, writefile = function(path, value) files[path] = value end, isfile = function(path) return files[path] ~= nil end})
        local selected, reason = config:SetAutoload("missing")
        assert(not selected and type(reason) == "string" and files[config.AutoloadFile] == nil, "autoload accepted a nonexistent profile")
        assert(config:Save({Enabled = true}, "existing"))
        assert(config:SetAutoload("existing") and config:GetAutoload() == "existing")
    end)

    context.test("config edges reject Windows case aliases before duplicate writes", function()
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
        assert(duplicated == false and detail == "source and destination profiles must differ")
        assert(writes == 0)
        local values, loaded = config:Load("source")
        assert(loaded and values.Value == "original")
    end)

    context.test("config edges refuse duplicate destination overwrites", function()
        local files = {}
        local writes = 0
        local config = makeConfig({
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
        })
        assert(config:Save({Value = "source"}, "source"))
        assert(config:Save({Value = "destination"}, "destination"))
        writes = 0
        local duplicated, detail = config:Duplicate("source", "destination")
        assert(duplicated == false and detail == "destination profile already exists")
        assert(writes == 0, "duplicate overwrote an existing destination")
        local values, loaded = config:Load("destination")
        assert(loaded and values.Value == "destination")
    end)
end
