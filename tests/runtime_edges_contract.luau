return function(Poncho, context)
    local Runtime = context.modules.Runtime
    local Signal = context.modules.Signal
    local Animation = context.modules.Animation

    local function withAnimation(callback)
        local runtime = Runtime.new()
        local animation = Animation.new({}, runtime)
        if context.prepareAnimation then context.prepareAnimation(animation) end
        local root = Instance.new("Folder")
        local ok, detail = xpcall(function()
            callback(animation, root)
        end, debug.traceback)
        animation:Destroy()
        runtime:Destroy()
        root:Destroy()
        assert(ok, detail)
    end

    context.test("runtime rejects nonfinite deltas without breaking timers", function()
        local runtime = Runtime.new()
        local fired = 0
        runtime:Delay(1, function()
            fired += 1
        end)
        runtime:Step(math.huge)
        assert(runtime.Time == 0, "infinite delta changed runtime time")
        runtime:Step(1)
        assert(fired == 1, "timer did not survive nonfinite delta")
        assert(runtime:Snapshot().Jobs == 0 and not runtime:Snapshot().Connected, "idle runtime retained a heartbeat connection")
        runtime:Destroy()
    end)

    context.test("runtime contains reporter errors and continues sibling jobs", function()
        local reports = 0
        local runtime = Runtime.new(nil, function()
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
        assert(ok and reports == 1 and survived == 1, "runtime error isolation failed")
        assert(runtime:Snapshot().FrameTasks == 1, "failing job remained registered")
        runtime:Destroy()
    end)

    context.test("signal destruction resumes waiters and releases listeners", function()
        local signal = Signal.new()
        local resumed = false
        task.spawn(function()
            resumed = signal:Wait() == nil
        end)
        task.wait()
        signal:Destroy()
        task.wait()
        assert(resumed and #signal.Listeners == 0 and next(signal.Waiters) == nil, "signal destruction retained a waiter")
    end)

    context.test("sequence callback errors stop later steps and reach the error sink", function()
        local errors = {}
        local runtime = Runtime.new(nil, function(detail) errors[#errors + 1] = detail end)
        local animation = Animation.new({}, runtime)
        local callbacks = 0
        local sequence = animation:Sequence({{Callback = function() error("intentional sequence failure") end}, {Callback = function() callbacks += 1 end}})
        assert(callbacks == 0 and sequence.Cancelled and sequence.Done, "failed sequence continued running")
        assert(type(sequence.Error) == "string" and #errors == 1, "sequence error was silently swallowed")
        animation:Destroy()
        runtime:Destroy()
    end)

    context.test("external tween replacement cancels a sequence before later callbacks", function()
        withAnimation(function(animation, root)
            local target = Instance.new("NumberValue")
            target.Parent = root
            local callbacks = 0
            animation:Sequence({
                {Target = target, Goals = {Value = 10}, Duration = 1},
                {Callback = function()
                    callbacks += 1
                end},
            })
            assert(animation:Tween(target, 1, {Value = 20}) ~= nil, "replacement tween was not created")
            task.wait()
            assert(callbacks == 0, "cancelled sequence ran a later callback")
            assert(animation:Snapshot().Sequences == 0, "cancelled sequence remained registered")
        end)
    end)
end
