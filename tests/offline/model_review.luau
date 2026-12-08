local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Task = require("@lune/task")
local Roblox = require("@lune/roblox")
local Mock = require("./mock_ui")
local environment, warnings = Mock.environment()
local original = environment.game.GetService
local shared, files = {}, {}
local parent = Mock.instance("Folder")
environment.getgenv = function() return shared end
environment.gethui = function() return parent end
environment.identifyexecutor = function() return "Potassium", "offline-fixture" end
environment.makefolder = function() end
environment.isfile = function(path) return files[path] ~= nil end
environment.writefile = function(path, value) files[path] = value end
environment.readfile = function(path)
    if path == "poncho-model/Poncho.luau" then return FS.readFile("dist/Poncho.luau") end
    assert(files[path], "missing fixture file")
    return files[path]
end
environment.loadstring = function(source) return Luau.load(source, {environment = environment}) end
function environment.game:GetService(name)
    if name == "TextService" then return {GetTextBoundsAsync = function(_, params) return Roblox.Vector2.new(math.min(params.Width, #params.Text * params.Size * 0.5), math.max(1, math.ceil(#params.Text * params.Size * 0.5 / math.max(1, params.Width))) * params.Size * 1.3) end} end
    if name == "HttpService" then return {JSONEncode = function(_, value) return Serde.encode("json", value) end, JSONDecode = function(_, value) return Serde.decode("json", value) end} end
    return original(self, name)
end
local model = Luau.load(FS.readFile("examples/Model.luau"), {environment = environment})()
assert(model and model.Extras.Cursor and model.Extras.Cursor.Enabled)
for _, kind in ipairs({"Image", "Audio", "Cursor", "Watermark", "KeybindList", "DevTools", "Imports3D", "HoldProgress", "Info"}) do assert(model.Coverage[kind], "model does not demonstrate " .. kind) end
assert(#model.UI.Errors == 0, table.concat(model.UI.Errors, "\n"))
model.UI.Layer.Size = Roblox.UDim2.fromOffset(1280, 900)
model.Window:Refresh(true)
Task.wait()
local info = model.UI:GetWidget("toggle.off").Info
assert(info and info.Visible)
local widget = model.UI:GetWidget("toggle.off")
widget.Root.MouseEnter:Fire()
widget.Control.MouseEnter:Fire()
assert(not model.UI.Tooltip.Visible, "normal option hover opened a feature description")
model.UI.CanInteract = function() return true end
info.MouseEnter:Fire()
assert(model.UI.Tooltip.Visible and model.UI.TooltipAnchor == info)
info.MouseLeave:Fire()
assert(not model.UI.Tooltip.Visible)
model.Window:SetMinimized(true, true)
model = Luau.load(FS.readFile("examples/Model.luau"), {environment = environment})()
assert(not model.Window.Minimized and model.Window.Root.Visible and model.Window.Body.Visible, "reloaded gallery preserved a hidden or rolled-up state")
model:Unload()
assert(#parent:GetChildren() == 0 and model.UI.Runtime:Snapshot().Jobs == 0)
assert(#warnings == 0, table.concat(warnings, "\n"))
print("PONCHO_MODEL_OFFLINE_PASS", #model.Samples, "cursor-enabled", "info-only", "owned-cleanup")
