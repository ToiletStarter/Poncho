local RuntimeAdapter = require("RuntimeAdapter")

local Config = {}
Config.__index = Config

local MAX_PROFILE_LENGTH = 48
local MAX_NAMESPACE_LENGTH = 48
local MAX_FOLDER_COMPONENT_LENGTH = 64
local MAX_DEPTH = 32
local MAX_NODES = 4096
local MAX_BYTES = 262144

local ReservedNames = {
    aux = true,
    ["clock$"] = true,
    com1 = true,
    com2 = true,
    com3 = true,
    com4 = true,
    com5 = true,
    com6 = true,
    com7 = true,
    com8 = true,
    com9 = true,
    con = true,
    lpt1 = true,
    lpt2 = true,
    lpt3 = true,
    lpt4 = true,
    lpt5 = true,
    lpt6 = true,
    lpt7 = true,
    lpt8 = true,
    lpt9 = true,
    nul = true,
    prn = true,
}

local function clone(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local result = {}
    seen[value] = result
    for key, item in pairs(value) do
        result[clone(key, seen)] = clone(item, seen)
    end
    return result
end

local function validateSegment(value, maximum)
    if type(value) ~= "string" or #value < 1 or #value > maximum then
        return nil
    end
    if not value:match("^[%w_-]+$") then
        return nil
    end
    if ReservedNames[string.lower(value)] then
        return nil
    end
    return value
end

local function validateFolder(value)
    if type(value) ~= "string" or #value < 1 then
        return nil
    end
    if value:find("\0", 1, true) then
        return nil
    end
    local first = value:sub(1, 1)
    local last = value:sub(-1)
    if first == "/" or first == "\\" or last == "/" or last == "\\" then
        return nil
    end
    if value:find("//", 1, true) or value:find("\\\\", 1, true) or value:find("/\\", 1, true) or value:find("\\/", 1, true) then
        return nil
    end
    local count = 0
    for component in value:gmatch("[^/\\]+") do
        if not validateSegment(component, MAX_FOLDER_COMPONENT_LENGTH) then
            return nil
        end
        count = count + 1
    end
    if count < 1 then
        return nil
    end
    return value
end

local function createFolders(apis, root, folder)
    if type(apis.makefolder) ~= "function" then
        return
    end
    local current = ""
    for component in root:gmatch("[^/\\]+") do
        if current == "" then
            current = component
        else
            current = current .. "/" .. component
        end
        pcall(apis.makefolder, current)
    end
    pcall(apis.makefolder, folder)
end

local function getHttpService()
    local ok, service = pcall(function()
        return game:GetService("HttpService")
    end)
    if ok then
        return service
    end
    return nil
end

local function finiteNumber(value)
    return value == value and value ~= math.huge and value ~= -math.huge
end

local function validateJsonValue(value, state, depth)
    state = state or {Bytes = 0, Nodes = 0, Stack = {}}
    depth = depth or 0
    if depth > MAX_DEPTH then
        return false, "config is too deep"
    end
    local kind = type(value)
    if kind == "boolean" then
        return true
    end
    if kind == "number" then
        if not finiteNumber(value) then
            return false, "config contains an invalid number"
        end
        return true
    end
    if kind == "string" then
        state.Bytes = state.Bytes + #value
        if state.Bytes > MAX_BYTES then
            return false, "config exceeds size limit"
        end
        return true
    end
    if kind ~= "table" then
        return false, "config contains an unsupported value"
    end
    if state.Stack[value] then
        return false, "config contains a cycle"
    end
    state.Nodes = state.Nodes + 1
    if state.Nodes > MAX_NODES then
        return false, "config has too many entries"
    end
    state.Stack[value] = true
    local style = nil
    local count = 0
    local maximum = 0
    for key, item in pairs(value) do
        count = count + 1
        local keyKind = type(key)
        if keyKind == "string" then
            if style == "array" then
                state.Stack[value] = nil
                return false, "config mixes table key types"
            end
            style = "object"
            state.Bytes = state.Bytes + #key
            if state.Bytes > MAX_BYTES then
                state.Stack[value] = nil
                return false, "config exceeds size limit"
            end
        elseif keyKind == "number" and finiteNumber(key) and key > 0 and math.floor(key) == key then
            if style == "object" then
                state.Stack[value] = nil
                return false, "config mixes table key types"
            end
            style = "array"
            if key > maximum then
                maximum = key
            end
        else
            state.Stack[value] = nil
            return false, "config has an invalid table key"
        end
        local valid, detail = validateJsonValue(item, state, depth + 1)
        if not valid then
            state.Stack[value] = nil
            return false, detail
        end
    end
    state.Stack[value] = nil
    if style == "array" and maximum ~= count then
        return false, "config has a sparse array"
    end
    return true
end

local function validateConfigTable(values, label)
    if type(values) ~= "table" then
        return false, label .. " must be a table"
    end
    return validateJsonValue(values)
end

local function readRaw(self, path)
    if type(self.APIs.readfile) ~= "function" then
        return nil, false
    end
    local ok, value = pcall(self.APIs.readfile, path)
    if not ok or type(value) ~= "string" then
        return nil, false
    end
    return value, true
end

local function clearError(self)
    self.LastError = nil
end

local function fail(self, detail)
    self.LastError = detail
    return false, detail
end

local function fileExists(self, path)
    if self:IsFile(path) then
        return true
    end
    local _, readable = readRaw(self, path)
    return readable
end

function Config.new(options)
    if options == nil then
        options = {}
    end
    if type(options) ~= "table" then
        return setmetatable({
            Root = nil,
            Folder = nil,
            Profile = nil,
            AutoloadFile = nil,
            Values = {},
            Metadata = {},
            LastError = "invalid config options",
            LastMigration = nil,
            Valid = false,
        }, Config)
    end
    local placeId = 0
    pcall(function()
        placeId = game.PlaceId
    end)
    local rootValue = options.Folder
    if rootValue == nil then
        rootValue = "Poncho"
    end
    local namespaceValue = options.Namespace
    if namespaceValue == nil then
        namespaceValue = tostring(placeId)
    end
    local profileValue = options.Profile
    if profileValue == nil then
        profileValue = "default"
    end
    local root = validateFolder(rootValue)
    local namespace = validateSegment(namespaceValue, MAX_NAMESPACE_LENGTH)
    local profile = validateSegment(profileValue, MAX_PROFILE_LENGTH)
    local detail = nil
    if not root then
        detail = "invalid config folder"
    elseif not namespace then
        detail = "invalid config namespace"
    elseif not profile then
        detail = "invalid profile name"
    end
    local valid = detail == nil
    local folder = valid and (root .. "/" .. namespace) or nil
    local self = setmetatable({
        Root = root,
        Folder = folder,
        Profile = profile,
        AutoloadFile = folder and (folder .. "/autoload.txt") or nil,
        Values = {},
        Metadata = {},
        LastError = detail,
        LastMigration = nil,
        Valid = valid,
        Adapter = options.Adapter or RuntimeAdapter.new(),
    }, Config)
    self.APIs = self.Adapter.Functions
    if valid then
        createFolders(self.APIs, root, folder)
    end
    return self
end

function Config:NormalizeProfile(profile)
    local value = profile
    if value == nil then
        value = self.Profile
    end
    return validateSegment(value, MAX_PROFILE_LENGTH)
end

function Config:Path(profile)
    if not self.Valid or type(self.Folder) ~= "string" then
        if not self.LastError then
            self.LastError = "invalid config location"
        end
        return nil
    end
    local safe = self:NormalizeProfile(profile)
    if not safe then
        self.LastError = "invalid profile name"
        return nil
    end
    clearError(self)
    return self.Folder .. "/" .. safe .. ".json"
end

function Config:IsFile(path)
    if type(path) ~= "string" or type(self.APIs.isfile) ~= "function" then
        return false
    end
    local ok, result = pcall(self.APIs.isfile, path)
    return ok and result == true
end

function Config:Validate(values)
    local valid, detail = validateConfigTable(values, "config values")
    if not valid then
        self.LastError = detail
        return false, detail
    end
    clearError(self)
    return true
end

function Config:Encode(value)
    local valid, detail = validateJsonValue(value)
    if not valid then
        self.LastError = detail
        return nil
    end
    local service = getHttpService()
    if not service then
        self.LastError = "JSON service unavailable"
        return nil
    end
    local ok, encoded = pcall(function()
        return service:JSONEncode(value)
    end)
    if not ok or type(encoded) ~= "string" then
        self.LastError = "JSON encode failed"
        return nil
    end
    if #encoded > MAX_BYTES then
        self.LastError = "config exceeds size limit"
        return nil
    end
    clearError(self)
    return encoded
end

function Config:Decode(value)
    if type(value) ~= "string" or #value > MAX_BYTES then
        self.LastError = type(value) == "string" and "config exceeds size limit" or "invalid JSON"
        return nil
    end
    local service = getHttpService()
    if not service then
        self.LastError = "JSON service unavailable"
        return nil
    end
    local ok, decoded = pcall(function()
        return service:JSONDecode(value)
    end)
    if not ok or decoded == nil then
        self.LastError = "invalid JSON"
        return nil
    end
    local valid, detail = validateJsonValue(decoded)
    if not valid then
        self.LastError = detail
        return nil
    end
    clearError(self)
    return decoded
end

function Config:SetMetadata(metadata)
    local valid, detail = validateConfigTable(metadata, "metadata")
    if not valid then
        return fail(self, detail)
    end
    self.Metadata = clone(metadata)
    clearError(self)
    return true
end

function Config:GetMetadata()
    return clone(self.Metadata or {})
end

function Config:_DecodeEnvelope(raw)
    local decoded = self:Decode(raw)
    if type(decoded) ~= "table" then
        return nil, nil, nil, self.LastError or "invalid config"
    end
    local version = decoded.SchemaVersion
    if type(version) == "number" and finiteNumber(version) and math.floor(version) == version and version > 2 then
        return nil, nil, nil, "unsupported schema version"
    end
    if version == nil or (decoded.Values == nil and decoded.Metadata == nil) then
        local valid, detail = validateConfigTable(decoded, "config values")
        if not valid then
            return nil, nil, nil, detail
        end
        return decoded, {}, "legacy->2"
    end
    if type(version) ~= "number" or not finiteNumber(version) or math.floor(version) ~= version then
        return nil, nil, nil, "invalid schema version"
    end
    if version > 2 then
        return nil, nil, nil, "unsupported schema version"
    end
    if version < 1 then
        return nil, nil, nil, "invalid schema version"
    end
    if type(decoded.Values) ~= "table" then
        return nil, nil, nil, "invalid config envelope"
    end
    local validValues, valueDetail = validateConfigTable(decoded.Values, "config values")
    if not validValues then
        return nil, nil, nil, valueDetail
    end
    if version == 1 then
        local metadata = decoded.Metadata
        if metadata == nil then
            metadata = {}
        end
        local validMetadata, metadataDetail = validateConfigTable(metadata, "metadata")
        if not validMetadata then
            return nil, nil, nil, metadataDetail
        end
        return decoded.Values, metadata, "1->2"
    end
    if type(decoded.Metadata) ~= "table" then
        return nil, nil, nil, "invalid config envelope"
    end
    local validMetadata, metadataDetail = validateConfigTable(decoded.Metadata, "metadata")
    if not validMetadata then
        return nil, nil, nil, metadataDetail
    end
    return decoded.Values, decoded.Metadata, nil
end

function Config:_WriteVerified(path, payload, detail)
    if type(self.APIs.writefile) ~= "function" or type(self.APIs.readfile) ~= "function" then
        return fail(self, "file APIs unavailable")
    end
    local called, returned = pcall(self.APIs.writefile, path, payload)
    if not called or returned == false then return fail(self, detail) end
    local raw, readable = readRaw(self, path)
    if not readable or raw ~= payload then
        return fail(self, detail)
    end
    clearError(self)
    return true
end

function Config:Save(values, profile)
    if values == nil then
        values = self.Values
    end
    local metadata = self.Metadata or {}
    local validValues, valueDetail = validateConfigTable(values, "config values")
    if not validValues then
        return fail(self, valueDetail)
    end
    local validMetadata, metadataDetail = validateConfigTable(metadata, "metadata")
    if not validMetadata then
        return fail(self, metadataDetail)
    end
    local valueSnapshot = clone(values)
    local metadataSnapshot = clone(metadata)
    local target = self:NormalizeProfile(profile)
    if not target then
        return fail(self, "invalid profile name")
    end
    local path = self:Path(target)
    if not path then
        return false, self.LastError
    end
    local payload = self:Encode({
        SchemaVersion = 2,
        Values = valueSnapshot,
        Metadata = metadataSnapshot,
    })
    if not payload then
        return false, self.LastError
    end
    self.SaveLocks = self.SaveLocks or {}
    local lock = string.lower(target)
    if self.SaveLocks[lock] then
        return fail(self, "save already in progress")
    end
    self.SaveLocks[lock] = true
    local written, detail = self:_WriteVerified(path, payload, "config write not verified")
    self.SaveLocks[lock] = nil
    if not written then
        return false, detail
    end
    self.Profile = target
    self.Values = clone(valueSnapshot)
    self.Metadata = clone(metadataSnapshot)
    self.LastMigration = nil
    clearError(self)
    return true, path
end

function Config:Load(profile)
    self.LastMigration = nil
    local target = self:NormalizeProfile(profile)
    if not target then
        self.LastError = "invalid profile name"
        return {}, false, nil
    end
    local path = self:Path(target)
    if not path then
        return {}, false, nil
    end
    local raw, readable = readRaw(self, path)
    if not readable then
        self.LastError = "config not found"
        return {}, false, path
    end
    if #raw > MAX_BYTES then
        self.LastError = "config exceeds size limit"
        return {}, false, path
    end
    local values, metadata, migration, detail = self:_DecodeEnvelope(raw)
    if not values then
        self.LastError = detail or "invalid config"
        return {}, false, path
    end
    self.Profile = target
    self.Values = clone(values)
    self.Metadata = clone(metadata)
    self.LastMigration = migration
    clearError(self)
    return clone(values), true, path
end

function Config:Reset(profile, destructive)
    if profile ~= nil then
        if destructive == true then
            return self:Delete(profile)
        end
        return fail(self, "reset is non-destructive")
    end
    self.Values = {}
    self.Metadata = {}
    clearError(self)
    return true
end

function Config:Delete(profile)
    if profile == nil then
        return fail(self, "profile required")
    end
    local target = self:NormalizeProfile(profile)
    if not target then
        return fail(self, "invalid profile name")
    end
    local path = self:Path(target)
    if not path then
        return false, self.LastError
    end
    if type(self.APIs.delfile) ~= "function" then
        return fail(self, "file APIs unavailable")
    end
    if not fileExists(self, path) then
        return fail(self, "config not found")
    end
    pcall(self.APIs.delfile, path)
    if fileExists(self, path) then
        return fail(self, "config delete not verified")
    end
    clearError(self)
    return true
end

function Config:List()
    if not self.Valid or type(self.Folder) ~= "string" then
        if not self.LastError then
            self.LastError = "invalid config location"
        end
        return {}
    end
    if type(self.APIs.listfiles) ~= "function" then
        self.LastError = "file APIs unavailable"
        return {}
    end
    local ok, files = pcall(self.APIs.listfiles, self.Folder)
    if not ok or type(files) ~= "table" then
        self.LastError = "config list failed"
        return {}
    end
    local unique = {}
    local folder = string.lower(self.Folder:gsub("\\", "/"))
    local prefix = folder .. "/"
    local absoluteMarker = "/" .. prefix
    for _, path in ipairs(files) do
        if type(path) == "string" then
            local normalized = path:gsub("\\", "/")
            local lowered = string.lower(normalized)
            local relative = nil
            if lowered:sub(1, #prefix) == prefix then
                relative = normalized:sub(#prefix + 1)
            elseif not normalized:find("/", 1, true) then
                relative = normalized
            else
                local markerStart = lowered:find(absoluteMarker, 1, true)
                if markerStart then
                    relative = normalized:sub(markerStart + #absoluteMarker)
                end
            end
            local name = relative and relative:match("^([^/]+)%.json$")
            if name and validateSegment(name, MAX_PROFILE_LENGTH) then
                local key = string.lower(name)
                if not unique[key] or name < unique[key] then
                    unique[key] = name
                end
            end
        end
    end
    local profiles = {}
    for _, name in pairs(unique) do
        profiles[#profiles + 1] = name
    end
    table.sort(profiles, function(left, right)
        local lowerLeft = string.lower(left)
        local lowerRight = string.lower(right)
        if lowerLeft == lowerRight then
            return left < right
        end
        return lowerLeft < lowerRight
    end)
    clearError(self)
    return profiles
end

function Config:SetAutoload(profile)
    if not self.Valid or type(self.AutoloadFile) ~= "string" then
        return fail(self, self.LastError or "invalid config location")
    end
    local target = self:NormalizeProfile(profile)
    if not target then
        return fail(self, "invalid profile name")
    end
    local path = self:Path(target)
    if not path or not fileExists(self, path) then return fail(self, "autoload profile not found") end
    local written, detail = self:_WriteVerified(self.AutoloadFile, target, "autoload write not verified")
    if not written then
        return false, detail
    end
    clearError(self)
    return true
end

function Config:GetAutoload()
    if not self.Valid or type(self.AutoloadFile) ~= "string" then
        if not self.LastError then
            self.LastError = "invalid config location"
        end
        return nil
    end
    if type(self.APIs.readfile) ~= "function" then
        self.LastError = "file APIs unavailable"
        return nil
    end
    local value, readable = readRaw(self, self.AutoloadFile)
    if not readable then
        if self:IsFile(self.AutoloadFile) then
            self.LastError = "autoload read failed"
        else
            clearError(self)
        end
        return nil
    end
    local profile = validateSegment(value, MAX_PROFILE_LENGTH)
    if not profile then
        self.LastError = "invalid autoload profile"
        return nil
    end
    clearError(self)
    return profile
end

function Config:ClearAutoload()
    if not self.Valid or type(self.AutoloadFile) ~= "string" then
        return fail(self, self.LastError or "invalid config location")
    end
    if type(self.APIs.delfile) ~= "function" then
        return fail(self, "file APIs unavailable")
    end
    if not fileExists(self, self.AutoloadFile) then
        clearError(self)
        return true
    end
    pcall(self.APIs.delfile, self.AutoloadFile)
    if fileExists(self, self.AutoloadFile) then
        return fail(self, "autoload delete not verified")
    end
    clearError(self)
    return true
end

function Config:DecodeValue(value)
    local decoded = self:Decode(value)
    if decoded == nil then
        return nil, self.LastError
    end
    if type(decoded) == "table" then
        return clone(decoded)
    end
    return decoded
end

function Config:PasteValue()
    if type(self.APIs.getclipboard) ~= "function" then
        self.LastError = "clipboard unavailable"
        return nil, self.LastError
    end
    local ok, value = pcall(self.APIs.getclipboard)
    if not ok then
        self.LastError = "clipboard read failed"
        return nil, self.LastError
    end
    return self:DecodeValue(value)
end

function Config:CopyClipboard(values)
    if type(self.APIs.setclipboard) ~= "function" then
        return fail(self, "clipboard unavailable")
    end
    if values == nil then
        values = self.Values
    end
    local valid, detail = validateConfigTable(values, "config values")
    if not valid then
        return fail(self, detail)
    end
    local encoded = self:Encode(values)
    if not encoded then
        return false, self.LastError
    end
    local ok, returned = pcall(self.APIs.setclipboard, encoded)
    if not ok or returned == false then
        return fail(self, "clipboard write failed")
    end
    clearError(self)
    return true
end

function Config:PasteClipboard()
    local decoded, detail = self:PasteValue()
    if decoded == nil then
        return nil, detail
    end
    local valid, validationDetail = validateConfigTable(decoded, "clipboard config")
    if not valid then
        self.LastError = validationDetail
        return nil, validationDetail
    end
    clearError(self)
    return clone(decoded)
end

function Config:Duplicate(source, destination)
    self.LastMigration = nil
    if source == nil or destination == nil then
        return fail(self, "source and destination profiles are required")
    end
    local sourceProfile = self:NormalizeProfile(source)
    local destinationProfile = self:NormalizeProfile(destination)
    if not sourceProfile or not destinationProfile then
        return fail(self, "invalid profile name")
    end
    if string.lower(sourceProfile) == string.lower(destinationProfile) then
        return fail(self, "source and destination profiles must differ")
    end
    local sourcePath = self:Path(sourceProfile)
    local destinationPath = self:Path(destinationProfile)
    if not sourcePath or not destinationPath then
        return false, self.LastError
    end
    if fileExists(self, destinationPath) then
        return fail(self, "destination profile already exists")
    end
    local raw, readable = readRaw(self, sourcePath)
    if not readable then
        return fail(self, "config not found")
    end
    if #raw > MAX_BYTES then
        return fail(self, "config exceeds size limit")
    end
    local values, metadata, migration, detail = self:_DecodeEnvelope(raw)
    if not values then
        return fail(self, detail or "invalid config")
    end
    local payload = self:Encode({
        SchemaVersion = 2,
        Values = values,
        Metadata = metadata,
    })
    if not payload then
        return false, self.LastError
    end
    local written, writeDetail = self:_WriteVerified(destinationPath, payload, "config write not verified")
    if not written then
        return false, writeDetail
    end
    self.LastMigration = migration
    clearError(self)
    return true, destinationPath
end

return Config