local FS = require("@lune/fs")
local Luau = require("@lune/luau")
local Task = require("@lune/task")
local Roblox = require("@lune/roblox")
local Enum = Roblox.Enum
local Vector3 = Roblox.Vector3
local Mock = require("./mock_ui")

local environment, warnings, _, heartbeat = Mock.environment()
local modules = {}
local function loadModule(name)
    if not modules[name] then
        modules[name] = Luau.load(FS.readFile("src/" .. name .. ".luau"), {environment = environment})()
    end
    return modules[name]
end

local Runtime = loadModule("Runtime")
local Signal = loadModule("Signal")
local passed, failed = 0, 0

local function withTweenFixture(callback)
    local getService = environment.game.GetService
    local tweenInfo = environment.TweenInfo
    local tweenService = {Created = {}}
    function tweenService:Create(instance, info, goals)
        local tween = {Completed = Mock.signal(), Instance = instance, Info = info, Goals = goals, Active = true}
        function tween:Play()
            self.Played = true
        end
        function tween:Cancel()
            if not self.Active then
                return
            end
            self.Active = false
            self.Cancelled = true
            self.Completed:Fire()
        end
        self.Created[#self.Created + 1] = tween
        return tween
    end
    environment.game.GetService = function(self, name)
        if name == "TweenService" then
            return tweenService
        end
        return getService(self, name)
    end
    environment.TweenInfo = {new = function()
        return {}
    end}
    local runtime = Runtime.new(heartbeat)
    local animation = loadModule("Animation").new({}, runtime)
    local root = Mock.instance("Folder")
    local ok, detail = xpcall(function()
        callback(animation, tweenService, root)
    end, function(detail)
        return debug.traceback(tostring(detail), 2)
    end)
    animation:Destroy()
    runtime:Destroy()
    root:Destroy()
    environment.game.GetService = getService
    environment.TweenInfo = tweenInfo
    assert(ok, detail)
end

local function test(name, callback)
    table.clear(warnings)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok and #warnings > 0 then
        ok = false
        detail = table.concat(warnings, "\n")
    end
    if ok then
        passed += 1
    else
        failed += 1
    end
    print(ok and "LIFECYCLE_EDGE_PASS" or "LIFECYCLE_EDGE_FAIL", name, ok and "" or detail)
end

test("runtime ignores nonfinite heartbeat deltas without poisoning delayed work", function()
    local runtime = Runtime.new(heartbeat)
    local fired = 0
    runtime:Delay(1, function()
        fired += 1
    end)
    runtime:Step(math.huge)
    assert(runtime.Time == 0, "infinite heartbeat delta changed runtime time")
    runtime:Step(1)
    assert(fired == 1, "delayed work did not survive a nonfinite heartbeat delta")
    assert(runtime:Snapshot().Jobs == 0 and not runtime:Snapshot().Connected, "idle runtime retained a native heartbeat connection")
    runtime:Destroy()
end)

test("runtime isolates a failing error reporter from sibling jobs", function()
    local reports = 0
    local runtime = Runtime.new(heartbeat, function()
        reports += 1
        error("intentional reporter failure")
    end)
    local survived = 0
    runtime:Every(function()
        error("intentional job failure")
    end)
    runtime:Every(function()
        survived += 1
    end)
    local ok = pcall(function()
        runtime:Step(1 / 60)
    end)
    assert(ok, "a failing error reporter escaped Runtime:Step")
    assert(reports == 1, "runtime did not report the failing job exactly once")
    assert(survived == 1, "a failing job prevented a sibling job from running")
    assert(runtime:Snapshot().FrameTasks == 1, "failing frame job was not removed")
    runtime:Destroy()
end)

test("destroying a signal releases waiting coroutines", function()
    local signal = Signal.new()
    local resumed = false
    local result = "pending"
    local waiter = coroutine.create(function()
        result = signal:Wait()
        resumed = true
    end)
    assert(coroutine.resume(waiter))
    assert(#signal.Listeners == 1, "waiter did not create a signal connection")
    signal:Destroy()
    Task.wait()
    assert(resumed and result == nil, "signal destruction left a waiter suspended")
    assert(coroutine.status(waiter) == "dead" and #signal.Listeners == 0, "signal destruction retained waiter resources")
end)

test("sequence callback failures cancel and report once", function()
    local errors = {}
    local runtime = Runtime.new(heartbeat, function(detail) errors[#errors + 1] = detail end)
    local animation = loadModule("Animation").new({}, runtime)
    local callbacks = 0
    local sequence = animation:Sequence({{Callback = function() error("intentional sequence failure") end}, {Callback = function() callbacks += 1 end}})
    assert(callbacks == 0 and sequence.Cancelled and sequence.Done, "failed sequence continued")
    assert(type(sequence.Error) == "string" and #errors == 1, "sequence failure was not reported")
    animation:Destroy()
    runtime:Destroy()
end)

test("external tween replacement cancels the owning sequence before completion", function()
    local getService = environment.game.GetService
    local tweenInfo = environment.TweenInfo
    local tweenService = {}
    function tweenService:Create()
        local tween = {Completed = Mock.signal()}
        function tween:Play()
            self.Played = true
        end
        function tween:Cancel()
            self.Cancelled = true
            self.Completed:Fire()
        end
        return tween
    end
    environment.game.GetService = function(self, name)
        if name == "TweenService" then
            return tweenService
        end
        return getService(self, name)
    end
    environment.TweenInfo = {new = function()
        return {}
    end}
    local runtime = Runtime.new(heartbeat)
    modules.Animation = nil
    local Animation = loadModule("Animation")
    local animation = Animation.new({}, runtime)
    local root = Mock.instance("Folder")
    local target = Mock.instance("NumberValue")
    target.Parent = root
    local callbacks = 0
    local sequence = animation:Sequence({
        {Target = target, Goals = {Value = 10}, Duration = 1},
        {Callback = function()
            callbacks += 1
        end},
    })
    assert(sequence and animation:Snapshot().Sequences == 1, "sequence did not start its tween")
    assert(animation:Tween(target, 1, {Value = 20}) ~= nil, "replacement tween was not created")
    assert(callbacks == 0, "cancelled sequence ran a later callback")
    assert(animation:Snapshot().Sequences == 0 and animation:Snapshot().Tweens == 1, "replacement left sequence resources active")
    animation:Destroy()
    runtime:Destroy()
    root:Destroy()
    environment.game.GetService = getService
    environment.TweenInfo = tweenInfo
end)

test("spring replacement cancels its sequence without touching another property", function()
    withTweenFixture(function(animation, tweenService, root)
        local frame = Mock.instance("Frame")
        frame.Parent = root
        frame.Rotation = 0
        frame.BackgroundTransparency = 0
        local callbacks = 0
        local unrelated = 0
        local owned = animation:Sequence({
            {Target = frame, Goals = {Rotation = 10}, Duration = 1},
            {Callback = function()
                callbacks += 1
            end},
        })
        animation:Sequence({
            {Target = frame, Goals = {BackgroundTransparency = 0.5}, Duration = 1},
            {Callback = function()
                unrelated += 1
            end},
        })
        assert(#tweenService.Created == 2, "fixtures did not start both sequence tweens")
        assert(animation:Spring(frame, "Rotation", 20) ~= nil, "spring replacement did not start")
        assert(callbacks == 0 and owned.Cancelled and owned.Done, "spring replacement advanced its cancelled sequence")
        assert(animation:Snapshot().Sequences == 1, "spring replacement cancelled an unrelated-property sequence")
        tweenService.Created[2].Completed:Fire()
        assert(unrelated == 1 and animation:Snapshot().Sequences == 0, "unrelated-property sequence did not complete")
    end)
end)

test("property cancellation stops its sequence before native tween completion", function()
    withTweenFixture(function(animation, tweenService, root)
        local frame = Mock.instance("Frame")
        frame.Parent = root
        frame.Rotation = 0
        frame.BackgroundTransparency = 0
        local callbacks = 0
        local unrelated = 0
        local owned = animation:Sequence({
            {Target = frame, Goals = {Rotation = 10}, Duration = 1},
            {Callback = function()
                callbacks += 1
            end},
        })
        animation:Sequence({
            {Target = frame, Goals = {BackgroundTransparency = 0.5}, Duration = 1},
            {Callback = function()
                unrelated += 1
            end},
        })
        assert(#tweenService.Created == 2, "fixtures did not start both sequence tweens")
        assert(animation:Cancel(frame, "Rotation"), "property cancellation did not find its tween")
        assert(callbacks == 0 and owned.Cancelled and owned.Done, "property cancellation advanced its cancelled sequence")
        assert(animation:Snapshot().Sequences == 1, "property cancellation cancelled an unrelated-property sequence")
        tweenService.Created[2].Completed:Fire()
        assert(unrelated == 1 and animation:Snapshot().Sequences == 0, "unrelated-property sequence did not complete")
    end)
end)

test("tree cancellation stops contained sequences before native tween completion", function()
    withTweenFixture(function(animation, tweenService, root)
        local branch = Mock.instance("Folder")
        branch.Parent = root
        local contained = Mock.instance("Frame")
        contained.Parent = branch
        contained.Rotation = 0
        local outside = Mock.instance("Frame")
        outside.Parent = root
        outside.Rotation = 0
        local callbacks = 0
        local unrelated = 0
        local owned = animation:Sequence({
            {Target = contained, Goals = {Rotation = 10}, Duration = 1},
            {Callback = function()
                callbacks += 1
            end},
        })
        animation:Sequence({
            {Target = outside, Goals = {Rotation = 10}, Duration = 1},
            {Callback = function()
                unrelated += 1
            end},
        })
        assert(#tweenService.Created == 2, "fixtures did not start both sequence tweens")
        assert(animation:CancelTree(branch), "tree cancellation did not find its tween")
        assert(callbacks == 0 and owned.Cancelled and owned.Done, "tree cancellation advanced its cancelled sequence")
        assert(animation:Snapshot().Sequences == 1, "tree cancellation cancelled an unrelated sequence")
        tweenService.Created[2].Completed:Fire()
        assert(unrelated == 1 and animation:Snapshot().Sequences == 0, "unrelated sequence did not complete")
    end)
end)

test("tween records snapshot mutable goals before sequence replacement", function()
    withTweenFixture(function(animation, tweenService, root)
        local target = Mock.instance("NumberValue")
        target.Parent = root
        target.Value = 0
        local callbacks = 0
        local goals = {Value = 10}
        local owned = animation:Sequence({
            {Target = target, Goals = goals, Duration = 1},
            {Callback = function()
                callbacks += 1
            end},
        })
        assert(#tweenService.Created == 1, "fixture did not start the sequence tween")
        goals.Value = nil
        goals.Rotation = 45
        assert(animation:Tween(target, 1, {Value = 20}) ~= nil, "replacement tween was not created")
        assert(callbacks == 0 and owned.Cancelled and owned.Done, "replacement did not match mutable sequence goals")
        local captured = tweenService.Created[1].Goals
        assert(captured ~= goals and captured.Value == 10 and captured.Rotation == nil, "native tween retained the caller goals table")
    end)
end)

test("viewport manual orbit dispatches drag and zoom then releases on focus loss and detach", function()
    withTweenFixture(function(animation, _, root)
        local viewport = Mock.instance("ViewportFrame")
        viewport.Parent = root
        local camera = Mock.instance("Camera")
        camera.Parent = viewport
        viewport.CurrentCamera = camera
        local orbit = animation:OrbitViewport(viewport, nil, {Camera = camera, CloneModel = false, Distance = 4, MinDistance = 2, MaxDistance = 8})
        local before = camera.CFrame
        local press = Mock.input(Enum.UserInputType.MouseButton1, Vector3.new(100, 100, 0))
        local move = Mock.input(Enum.UserInputType.MouseMovement, Vector3.new(148, 124, 0))
        assert(type(press) == "table" and press.UserInputType == Enum.UserInputType.MouseButton1, "press fixture did not expose its native input kind")
        assert(#viewport.InputBegan.Listeners > 0, "orbit did not connect viewport input")
        viewport.InputBegan:Fire(press, false)
        environment.game:GetService("UserInputService").InputChanged:Fire(move, false)
        assert(camera.CFrame ~= before, "manual orbit ignored viewport pointer drag")
        local distance = orbit.Distance
        local wheel = Mock.input(Enum.UserInputType.MouseWheel, Vector3.new(0, 0, 1))
        viewport.InputChanged:Fire(wheel, false)
        assert(orbit.Distance < distance, "manual orbit ignored viewport wheel zoom")
        local release = Mock.input(Enum.UserInputType.MouseButton1, Vector3.new(148, 124, 0))
        environment.game:GetService("UserInputService").InputEnded:Fire(release, false)
        local settled = camera.CFrame
        local nextPress = Mock.input(Enum.UserInputType.MouseButton1, Vector3.new(20, 20, 0))
        viewport.InputBegan:Fire(nextPress, false)
        environment.game:GetService("UserInputService").WindowFocusReleased:Fire()
        local nextMove = Mock.input(Enum.UserInputType.MouseMovement, Vector3.new(60, 20, 0))
        environment.game:GetService("UserInputService").InputChanged:Fire(nextMove, false)
        assert(camera.CFrame == settled, "focus loss left the viewport drag active")
        viewport.Parent = nil
        assert(orbit.Stopped and animation:Snapshot().Connections == 0, "detached viewport retained its input connections")
    end)
end)

print("PONCHO_LIFECYCLE_EDGES_RESULT", passed, failed)
assert(failed == 0, "lifecycle edge regressions failed")
