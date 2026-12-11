local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Serde = require("@lune/serde")
local Mock = require("../tests/offline/mock_ui")
local environment = Mock.environment()
local modules = {}
local function loadModule(name)
    if not modules[name] then modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})() end
    return modules[name]
end
environment.require = loadModule
local Theme = loadModule("Theme")
local runs = {}
for _ = 1, 5 do
    local theme = Theme.new({Tween = function(_, instance, _, goals) for key, value in pairs(goals) do instance[key] = value end end})
    local root = Mock.instance("Frame")
    local nodes = {}
    local started = os.clock()
    for index = 1, 2000 do
        local node = Mock.instance("Frame")
        node.Parent = root
        nodes[index] = node
        theme:Bind(node, "Accent", "BackgroundColor3")
    end
    local construction = os.clock() - started
    started = os.clock()
    for _ = 1, 2000 do
        theme:Bind(nodes[#nodes], "Info", "BackgroundColor3")
        theme:Override(nodes[#nodes], "BackgroundColor3", theme:Get("Accent"), true)
    end
    local updates = os.clock() - started
    started = os.clock()
    theme:UnbindTree(root)
    local cleanup = os.clock() - started
    assert(#theme.Bindings == 0)
    theme:Destroy()
    root:Destroy()
    runs[#runs + 1] = {ConstructSeconds = construction, UpdateSeconds = updates, CleanupSeconds = cleanup}
end
print(Serde.encode("json", {Environment = "Lune with explicit GUI fixtures; not Roblox FPS", Nodes = 2000, Rebinds = 2000, Overrides = 2000, Runs = runs}))
