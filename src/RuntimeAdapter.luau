local RuntimeAdapter = {}
RuntimeAdapter.__index = RuntimeAdapter

local names = {"identifyexecutor", "getgenv", "gethui", "readfile", "writefile", "appendfile", "isfile", "isfolder", "makefolder", "listfiles", "delfile", "setclipboard", "getclipboard", "getcustomasset", "isrbxactive"}
local ambient = {identifyexecutor = identifyexecutor, getgenv = getgenv, gethui = gethui, readfile = readfile, writefile = writefile, appendfile = appendfile, isfile = isfile, isfolder = isfolder, makefolder = makefolder, listfiles = listfiles, delfile = delfile, setclipboard = setclipboard, getclipboard = getclipboard, getcustomasset = getcustomasset, isrbxactive = isrbxactive}
local capabilityNames = {FileRead = "readfile", FileWrite = "writefile", FileList = "listfiles", FileDelete = "delfile", FolderCreate = "makefolder", ClipboardRead = "getclipboard", ClipboardWrite = "setclipboard", ExecutorParent = "gethui", LocalAssets = "getcustomasset", WindowFocus = "isrbxactive"}

function RuntimeAdapter.new(globals)
    local explicit = globals ~= nil
    globals = globals or ambient
    local sources = {globals}
    if not explicit and type(getfenv) == "function" then
        local ok, environment = pcall(getfenv, 0)
        if ok and type(environment) == "table" then sources[#sources + 1] = environment end
    end
    local resolveEnvironment = globals.getgenv
    if type(resolveEnvironment) ~= "function" then
        for _, source in ipairs(sources) do
            if type(source.getgenv) == "function" then resolveEnvironment = source.getgenv; break end
        end
    end
    local environment = globals
    if type(resolveEnvironment) == "function" then
        local ok, value = pcall(resolveEnvironment)
        if ok and type(value) == "table" then environment = value; sources[#sources + 1] = value end
    end
    if not explicit then sources[#sources + 1] = _G end
    local functions = {}
    for _, name in ipairs(names) do
        for _, source in ipairs(sources) do
            if type(source[name]) == "function" then functions[name] = source[name]; break end
        end
    end
    local self = setmetatable({Functions = functions, Environment = environment, Executor = "Unknown", Version = "unknown"}, RuntimeAdapter)
    if functions.identifyexecutor then
        local ok, name, version = pcall(functions.identifyexecutor)
        if ok and type(name) == "string" then
            self.Executor = name
            if type(version) == "string" then self.Version = version end
        end
    end
    return self
end

function RuntimeAdapter:Require(name)
    if self.Executor ~= name then return false, "expected " .. tostring(name) .. ", got " .. self.Executor end
    return true
end

function RuntimeAdapter:Has(name)
    return type(self.Functions[name]) == "function"
end

function RuntimeAdapter:Call(name, ...)
    local callback = self.Functions[name]
    if not callback then return false, tostring(name) .. " unavailable" end
    local values = table.pack(pcall(callback, ...))
    if not values[1] then return false, tostring(name) .. " failed: " .. tostring(values[2]) end
    if values[2] == false then return false, tostring(name) .. " rejected the operation" end
    return true, table.unpack(values, 2, values.n)
end

function RuntimeAdapter:Snapshot()
    local result = {Executor = self.Executor, Version = self.Version, Potassium = self.Executor == "Potassium"}
    for capability, name in pairs(capabilityNames) do result[capability] = self:Has(name) end
    return result
end

function RuntimeAdapter:Copy(text)
    if type(text) ~= "string" then return false, "clipboard text must be a string" end
    return self:Call("setclipboard", text)
end

function RuntimeAdapter:Paste()
    local ok, text = self:Call("getclipboard")
    if not ok then return false, text end
    if type(text) ~= "string" then return false, "clipboard did not return text" end
    return true, text
end

function RuntimeAdapter:Asset(path)
    if type(path) ~= "string" or path == "" or #path > 240 or path:find("[%z\1-\31:]") then return false, "expected a workspace-relative asset path" end
    local normalized = path:gsub("\\", "/")
    if normalized:sub(1, 1) == "/" or normalized:sub(-1) == "/" or normalized:find("//", 1, true) then return false, "expected a workspace-relative asset path" end
    for segment in normalized:gmatch("[^/]+") do
        if segment == "." or segment == ".." then return false, "asset path traversal is not allowed" end
        local stem = (segment:match("^[^%.]+") or segment):lower()
        if segment:find('[<>"|?*]') or segment:match("[%.%s]$") or stem == "con" or stem == "prn" or stem == "aux" or stem == "nul" or stem == "clock$" or stem:match("^com[1-9]$") or stem:match("^lpt[1-9]$") then return false, "ambiguous asset path is not allowed" end
    end
    local ok, value = self:Call("getcustomasset", path)
    if not ok then return false, value end
    if type(value) ~= "string" or value == "" then return false, "asset registration returned no content ID" end
    return true, value
end

function RuntimeAdapter:IsActive()
    local callback = self.Functions.isrbxactive
    if not callback then return false, "window focus query unavailable" end
    local ok, active = pcall(callback)
    if not ok then return false, "window focus query failed: " .. tostring(active) end
    if type(active) ~= "boolean" then return false, "window focus query did not return a boolean" end
    return true, active
end

function RuntimeAdapter:Parent()
    if self:Has("gethui") then
        local ok, parent = self:Call("gethui")
        if ok and typeof(parent) == "Instance" then return parent end
    end
    return game:GetService("CoreGui")
end

return RuntimeAdapter
