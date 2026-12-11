local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Mock = require("./mock_ui")
local environment = Mock.environment()
local passed, failed = 0, 0
local function test(name, callback)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok then passed += 1 else failed += 1 end
    print(ok and "ADAPTER_PASS" or "ADAPTER_FAIL", name, ok and "" or detail)
end
local function adapter(globals)
    assert(FS.isFile("src/RuntimeAdapter.luau"), "Potassium runtime adapter is missing")
    local module = Luau.load(FS.readFile("src/RuntimeAdapter.luau"), {environment = environment})()
    return module.new(globals)
end

test("resolves executor and captures supported functions without calling privileged APIs", function()
    local calls = 0
    local globals = {identifyexecutor = function() return "Potassium", "test-build" end, gethui = function() calls += 1; return Mock.instance("Folder") end, readfile = function() return "data" end, setclipboard = function() end}
    local native = adapter(globals)
    local caps = native:Snapshot()
    assert(caps.Executor == "Potassium" and caps.Version == "test-build" and caps.Potassium)
    assert(caps.FileRead and caps.ClipboardWrite and caps.ExecutorParent and not caps.FileWrite)
    assert(calls == 0, "capability discovery called the GUI parent API")
    globals.readfile = function() error("replaced global") end
    local ok, value = native:Call("readfile", "anything")
    assert(ok and value == "data", "adapter did not capture its function boundary")
end)

test("resolves missing globals from the executor environment", function()
    local executor = {identifyexecutor = function() return "Potassium", "env" end, writefile = function() end}
    local native = adapter({getgenv = function() return executor end})
    assert(native:Snapshot().Potassium and native:Snapshot().FileWrite)
end)

test("unsupported and failed operations return explicit reasons", function()
    local native = adapter({identifyexecutor = function() return "Other" end, writefile = function() return false end, readfile = function() error("intentional failure") end})
    assert(not native:Snapshot().Potassium)
    local ok, reason = native:Require("Potassium")
    assert(not ok and type(reason) == "string")
    ok, reason = native:Call("getclipboard")
    assert(not ok and reason:find("unavailable", 1, true))
    ok, reason = native:Call("writefile", "safe", "text")
    assert(not ok and reason:find("rejected", 1, true))
    ok, reason = native:Call("readfile", "safe")
    assert(not ok and type(reason) == "string")
end)

test("clipboard accepts false and nil success results without hidden reads", function()
    local copied
    local native = adapter({setclipboard = function(text) copied = text end})
    assert(native:Copy("false") and copied == "false")
    assert(native:Copy(0) == false)
    local ok = native:Paste()
    assert(ok == false)
end)

test("local assets reject traversal absolute and remote paths before native calls", function()
    local calls = 0
    local native = adapter({getcustomasset = function(path) calls += 1; return "rbxasset://" .. path end})
    for _, path in ipairs({"../outside.png", "a/../b.png", "C:/outside.png", "/outside.png", "https://example.com/a.png", "a\\..\\b.png", "a\0.png"}) do
        assert(native:Asset(path) == false, "unsafe asset path accepted")
    end
    assert(calls == 0)
    local ok, asset = native:Asset("Poncho/icons/logo.png")
    assert(ok and asset == "rbxasset://Poncho/icons/logo.png" and calls == 1)
end)

test("asset names reject Windows aliases and wildcard characters before registration", function()
    local calls = 0
    local native = adapter({getcustomasset = function(path) calls += 1; return "rbxasset://" .. path end})
    for _, path in ipairs({"assets/CON.png", "AUX/icon.png", "nul", "media/COM1.wav", "LPT9/image.png", "assets./icon.png", "assets /icon.png", "assets/a?.png", "assets/a*.png", "assets/a|b.png", "assets/a\"b.png"}) do
        assert(native:Asset(path) == false, "ambiguous asset path accepted: " .. path)
    end
    assert(calls == 0)
    assert(native:Asset("Poncho/rain sound.mp3"))
    assert(calls == 1)
end)

test("optional focus query preserves a valid inactive result", function()
    local native = adapter({isrbxactive = function() return false end})
    local ok, active = native:IsActive()
    assert(ok and active == false, "inactive was treated as an API rejection")
    native = adapter({isrbxactive = function() return true end})
    ok, active = native:IsActive()
    assert(ok and active == true)
    for _, globals in ipairs({{}, {isrbxactive = function() error("unavailable") end}, {isrbxactive = function() return "unknown" end}}) do
        local accepted, reason = adapter(globals):IsActive()
        assert(not accepted and type(reason) == "string")
    end
end)

print("PONCHO_ADAPTER_RESULT", passed, failed)
assert(failed == 0, "runtime adapter contracts failed")
