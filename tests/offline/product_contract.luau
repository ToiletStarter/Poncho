local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Task = require("@lune/task")
local Roblox = require("@lune/roblox")
local Mock = require("./mock_ui")
local environment, warnings, inputService = Mock.environment()
local getService = environment.game.GetService
local shared = {}
environment.getgenv = function() return shared end
function environment.game:GetService(name)
    if name == "TextService" then return {GetTextBoundsAsync = function(_, params) return Roblox.Vector2.new(#params.Text * params.Size * 0.5, params.Size) end} end
    if name == "HttpService" then return {JSONEncode = function(_, value) return Serde.encode("json", value) end, JSONDecode = function(_, value) return Serde.decode("json", value) end} end
    return getService(self, name)
end
local modules = {}
local function loadModule(name)
    if not modules[name] then modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})() end
    return modules[name]
end
environment.require = loadModule
local Poncho = loadModule("Core")
local passed, failed = 0, 0
local function test(name, callback)
    table.clear(warnings)
    local ui
    local parent = Mock.instance("Folder")
    local ok, detail = xpcall(function()
        ui = Poncho.new({Name = "PonchoProductContract", ConfigNamespace = "product", Parent = parent, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true})
        ui.Layer.Size = Roblox.UDim2.fromOffset(1000, 900)
        callback(ui)
    end, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ui then ui:Unload() end
    parent:Destroy()
    Task.wait()
    if ok and #warnings > 0 then ok = false; detail = table.concat(warnings, "\n") end
    if ok then passed += 1 else failed += 1 end
    print(ok and "PRODUCT_PASS" or "PRODUCT_FAIL", name, ok and "" or detail)
end

test("flag handles expose current state copies validated setters and subscriptions", function(ui)
    local section = ui:CreateWindow({Id = "state"}):Tab({Name = "Main"}):Section({Name = "Values"})
    local toggle = section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
    assert(ui:GetFlag("enabled") == false and ui:GetWidget("enabled") == toggle)
    local seen = {}
    local subscription = ui:OnFlagChanged("enabled", function(value) seen[#seen + 1] = value end)
    assert(ui:SetFlag("enabled", true))
    Task.wait()
    assert(toggle:Get() == true and seen[1] == true)
    assert(ui:SetFlag("enabled", "invalid") == false and toggle:Get() == true)
    subscription:Disconnect()
    assert(ui:SetFlag("enabled", false))
    Task.wait()
    assert(#seen == 1)
    assert(ui:SetFlag("missing", true) == false)
end)

test("dependent controls update for silent setters without firing user callbacks", function(ui)
    local section = ui:CreateWindow({Id = "depends"}):Tab({Name = "Main"}):Section({Name = "Values"})
    local enabled = section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
    local callbacks = 0
    local amount = section:Slider({Name = "Amount", Flag = "amount", Min = 0, Max = 10, Callback = function() callbacks += 1 end})
    amount:DependsOn("enabled")
    assert(not amount.Root.Visible)
    assert(enabled:Set(true, true))
    Task.wait()
    assert(amount.Root.Visible and callbacks == 0)
    assert(enabled:Set(false, true))
    Task.wait()
    assert(not amount.Root.Visible)
    amount:ClearDependencies()
    assert(amount.Root.Visible)
end)

test("disabled and hidden input controls cannot commit edits or retain pointer captures", function(ui)
    local section = ui:CreateWindow({Id = "disabled"}):Tab({Name = "Main"}):Section({Name = "Values"})
    local text = section:Input({Name = "Text", Default = "safe", Disabled = true})
    assert(not text.Control.TextEditable, "initial disabled input is editable")
    text.Control.Text = "changed"
    text.Control.FocusLost:Fire(false)
    assert(text:Get() == "safe", "disabled input committed user text")
    local slider = section:Slider({Name = "Slider", Min = 0, Max = 10})
    local hit = slider.Root:FindFirstChild("SliderHitbox", true)
    local point = hit.AbsolutePosition + hit.AbsoluteSize / 2
    hit.InputBegan:Fire(Mock.input(Roblox.Enum.UserInputType.MouseButton1, Roblox.Vector3.new(point.X, point.Y, 0)))
    assert(ui.Input.Dragging)
    slider:SetVisible(false)
    assert(ui.Input.Dragging == nil, "hidden slider retained a drag")
end)

test("singletons can be isolated deliberately and cleanup hooks release owned resources", function(ui)
    assert(type(ui.CreateScope) == "function" and type(ui.OnUnload) == "function")
    local released = 0
    local scope = ui:CreateScope()
    scope:Give(function() released += 1 end)
    ui:OnUnload(function() released += 1 end)
    ui:Unload()
    assert(released == 2 and ui.Runtime:Snapshot().Jobs == 0)
    ui:Unload()
    assert(released == 2)
end)

print("PONCHO_PRODUCT_RESULT", passed, failed)
assert(failed == 0, "public product contracts failed")
