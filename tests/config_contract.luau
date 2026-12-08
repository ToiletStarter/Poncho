return function(Config, context)
    local suffix = tostring(math.floor(os.clock() * 1000000))
    local folder = "ConfigContract_" .. suffix

    local function makeConfig(overrides)
        local options = {
            Folder = folder,
            Namespace = "contract",
            Profile = "default",
        }
        for key, value in pairs(overrides or {}) do
            options[key] = value
        end
        return Config.new(options)
    end

    local function count(items, target)
        local total = 0
        for _, value in ipairs(items) do
            if value == target then
                total = total + 1
            end
        end
        return total
    end

    context.test("saves v2 envelope and round trips metadata", function()
        local config = makeConfig()
        assert(next(config:GetMetadata()) == nil)
        assert(config:SetMetadata({Source = "contract", Enabled = false}) == true)
        local values = {Enabled = false, Zero = 0, Title = "saved"}
        local saved, path = config:Save(values, "roundtrip")
        assert(saved == true)
        assert(type(path) == "string")
        local envelope = config:Decode(readfile(path))
        assert(type(envelope) == "table")
        assert(envelope.SchemaVersion == 2)
        assert(envelope.Values.Enabled == false)
        assert(envelope.Values.Zero == 0)
        assert(envelope.Metadata.Source == "contract")
        assert(envelope.Metadata.Enabled == false)
        local loaded, loadedOk, loadedPath = config:Load("roundtrip")
        assert(loadedOk == true)
        assert(loadedPath == path)
        assert(loaded.Enabled == false)
        assert(loaded.Zero == 0)
        assert(config:GetMetadata().Source == "contract")
    end)

    context.test("rejects unsafe folders namespaces and profiles without normalization", function()
        local config = makeConfig()
        assert(config:Path("safe_name-1") ~= nil)
        assert(config:Path("bad/name") == nil)
        assert(type(config.LastError) == "string")
        assert(config.LastError:find("bad/name", 1, true) == nil)
        assert(config:Path("CON") == nil)
        assert(config:Path("LPT1") == nil)
        assert(config:Path(string.rep("a", 49)) == nil)
        assert(config:Path({}) == nil)
        assert(makeConfig({Profile = "bad/name"}):Path() == nil)
        assert(makeConfig({Namespace = "CON"}):Path("safe") == nil)
        assert(makeConfig({Folder = "/absolute"}):Path("safe") == nil)
        assert(makeConfig({Folder = folder .. "/../escape"}):Path("safe") == nil)
        assert(makeConfig({Folder = folder .. "/bad\0name"}):Path("safe") == nil)
        assert(makeConfig({Folder = folder .. "/nested", Namespace = "safe"}):Path("safe") ~= nil)
    end)

    context.test("encodes JSON values and permits scalar value pastes only in value context", function()
        local config = makeConfig()
        assert(config:Decode(config:Encode(false)) == false)
        assert(config:Decode(config:Encode(0)) == 0)
        assert(config:Decode(config:Encode("text")) == "text")
        local tableValue = config:Decode(config:Encode({Enabled = false, Zero = 0, Nested = {Name = "value"}}))
        assert(tableValue.Enabled == false)
        assert(tableValue.Zero == 0)
        assert(tableValue.Nested.Name == "value")
        setclipboard("false")
        assert(config:PasteValue() == false)
        setclipboard("0")
        assert(config:PasteValue() == 0)
        setclipboard("\"widget\"")
        assert(config:PasteValue() == "widget")
        setclipboard("false")
        local pasted, detail = config:PasteClipboard()
        assert(pasted == nil)
        assert(type(detail) == "string")
        assert(config:CopyClipboard({Enabled = false, Zero = 0}) == true)
        local copied = config:PasteClipboard()
        assert(copied.Enabled == false)
        assert(copied.Zero == 0)
    end)

    context.test("rejects cyclic deep and oversized data", function()
        local config = makeConfig()
        local cyclic = {}
        cyclic.Self = cyclic
        assert(config:Validate(cyclic) == false)
        assert(config:Save(cyclic, "cycle") == false)
        local deep = {}
        local cursor = deep
        for _ = 1, 40 do
            cursor.Next = {}
            cursor = cursor.Next
        end
        assert(config:Validate(deep) == false)
        assert(config:Validate({Text = string.rep("x", 262145)}) == false)
        local oversizedPath = config:Path("oversized")
        writefile(oversizedPath, string.rep("x", 262145))
        local _, loaded = config:Load("oversized")
        assert(loaded == false)
    end)

    context.test("migrates legacy and version one envelopes and rejects invalid versions", function()
        local config = makeConfig()
        writefile(config:Path("legacy"), config:Encode({Enabled = false, Zero = 0}))
        local legacy, legacyOk = config:Load("legacy")
        assert(legacyOk == true)
        assert(legacy.Enabled == false)
        assert(legacy.Zero == 0)
        assert(config.LastMigration == "legacy->2")
        assert(next(config:GetMetadata()) == nil)
        writefile(config:Path("legacycollision"), config:Encode({SchemaVersion = 2, Enabled = false}))
        local collision, collisionOk = config:Load("legacycollision")
        assert(collisionOk == true)
        assert(collision.SchemaVersion == 2)
        assert(collision.Enabled == false)
        assert(config.LastMigration == "legacy->2")
        writefile(config:Path("versionone"), config:Encode({SchemaVersion = 1, Values = {Title = "old", Zero = 0}}))
        local versionOne, versionOneOk = config:Load("versionone")
        assert(versionOneOk == true)
        assert(versionOne.Title == "old")
        assert(versionOne.Zero == 0)
        assert(config.LastMigration == "1->2")
        writefile(config:Path("future"), config:Encode({SchemaVersion = 3, Values = {}, Metadata = {}}))
        local _, futureOk = config:Load("future")
        assert(futureOk == false)
        assert(type(config.LastError) == "string")
        writefile(config:Path("corrupt"), "{")
        local _, corruptOk = config:Load("corrupt")
        assert(corruptOk == false)
    end)

    context.test("verifies writes, duplicates safely, lists deterministically and keeps deletion explicit", function()
        local config = makeConfig()
        local sourcePath = config:Path("source")
        writefile(sourcePath, "old")
        assert(config:Save({Source = "saved"}, "source") == true)
        local sourceEnvelope = config:Decode(readfile(sourcePath))
        assert(sourceEnvelope.SchemaVersion == 2)
        assert(config:Delete() == false)
        local source, sourceOk = config:Load("source")
        assert(sourceOk == true)
        assert(source.Source == "saved")
        assert(config:Duplicate("source", "copy") == true)
        local copied, copiedOk = config:Load("copy")
        assert(copiedOk == true)
        assert(copied.Source == "saved")
        assert(config:Reset() == true)
        local resetPersisted, resetOk = config:Load("source")
        assert(resetOk == true)
        assert(resetPersisted.Source == "saved")
        assert(config:Save({}, "beta") == true)
        assert(config:Save({}, "alpha") == true)
        writefile(config.Folder .. "/CON.json", config:Encode({}))
        local profiles = config:List()
        for index = 2, #profiles do
            assert(profiles[index - 1] <= profiles[index])
        end
        assert(count(profiles, "alpha") == 1)
        assert(count(profiles, "beta") == 1)
        assert(count(profiles, "CON") == 0)
        assert(config:SetAutoload("source") == true)
        assert(config:GetAutoload() == "source")
        writefile(config.AutoloadFile, "source\n")
        assert(config:GetAutoload() == nil)
        assert(config:SetAutoload("source") == true)
        assert(config:ClearAutoload() == true)
        assert(config:GetAutoload() == nil)
        assert(config:Delete("copy") == true)
        local _, deleted = config:Load("copy")
        assert(deleted == false)
    end)
end
