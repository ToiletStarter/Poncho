return function(Animation, context)
    local function withAnimation(callback, flags)
        local Runtime = context.modules.Runtime
        local runtime = Runtime.new()
        local animation = Animation.new(flags or {}, runtime)
        local root = Instance.new("Folder")
        local function make(className)
            local instance = Instance.new(className)
            instance.Parent = root
            return instance
        end
        local ok, detail = xpcall(function() callback(animation, make) end, debug.traceback)
        animation:Destroy(); runtime:Destroy(); root:Destroy()
        assert(ok, detail)
    end
    context.test("native tweens honor speed, property replacement and reduced motion", function()
        withAnimation(function(animation, make)
            local target = make("NumberValue")
            target.Value = 0
            assert(animation:Tween(target, 1, {Value = 10}) ~= nil)
            assert(animation:Tween(target, 1, {Value = 20}) ~= nil)
            assert(animation:Snapshot().Tweens == 1)
            task.wait(0.65)
            assert(math.abs(target.Value - 20) < 0.01)
            assert(animation:Snapshot().Tweens == 0)
            animation.Flags.DisableAnimations = true
            assert(animation:Tween(target, 1, {Value = 7}) == nil)
            assert(target.Value == 7)
        end, {AnimationSpeed = 2})
    end)
    context.test("real springs converge for scalar, vector, color and UDim2 values", function()
        withAnimation(function(animation, make)
            local scalar = make("NumberValue")
            local vector = make("Vector3Value")
            local color = make("Color3Value")
            local frame = make("Frame")
            animation:Spring(scalar, "Value", 9)
            animation:Spring(vector, "Value", Vector3.new(2, -3, 4))
            animation:Spring(color, "Value", Color3.new(0.2, 0.4, 0.7))
            animation:Spring(frame, "Position", UDim2.new(0.4, 12, 0.6, -8))
            task.wait(2.5)
            assert(math.abs(scalar.Value - 9) < 0.02)
            assert((vector.Value - Vector3.new(2, -3, 4)).Magnitude < 0.02)
            assert(math.abs(color.Value.B - 0.7) < 0.02)
            assert(math.abs(frame.Position.X.Offset - 12) < 0.02)
            assert(animation:Snapshot().Springs == 0)
        end)
    end)
    context.test("sequence cancellation prevents callbacks after waits and in-flight tweens", function()
        withAnimation(function(animation, make)
            local scalar = make("NumberValue")
            local invoked = 0
            local waiting = animation:Sequence({{Wait = 0.2}, {Callback = function() invoked += 1 end}})
            waiting:Cancel()
            local tweening = animation:Sequence({{Target = scalar, Goals = {Value = 10}, Duration = 0.3}, {Callback = function() invoked += 1 end}})
            tweening:Cancel()
            task.wait(0.4)
            assert(invoked == 0)
            assert(animation:Snapshot().Sequences == 0 and animation:Snapshot().Tweens == 0)
        end)
    end)
    context.test("tree cancellation removes tweens springs and motion together", function()
        withAnimation(function(animation, make)
            local folder = make("Folder")
            local scalar = make("NumberValue"); scalar.Parent = folder
            local frame = make("Frame"); frame.Parent = folder
            animation:Tween(scalar, 1, {Value = 10})
            animation:Spring(frame, "Rotation", 20)
            animation:Parallax(frame, {})
            assert(animation:CancelTree(folder) == true)
            local snapshot = animation:Snapshot()
            assert(snapshot.Tweens == 0 and snapshot.Springs == 0 and snapshot.Connections == 0)
        end)
    end)
    context.test("parallax and orbit restore caller state without destroying caller objects", function()
        withAnimation(function(animation, make)
            local frame = make("Frame")
            local base = UDim2.fromOffset(20, 30)
            frame.Position = base; frame.Rotation = 7
            animation._services.UserInputService = {GetMouseLocation = function() return Vector2.new(0, 0) end}
            local originalEvery = animation._every
            animation._every = function(_, callback)
                local ticker = {Disconnected = false}
                function ticker:Disconnect() self.Disconnected = true end
                callback(1 / 60)
                return ticker
            end
            local parallax = animation:Parallax(frame, {})
            assert(frame.Position ~= base or frame.Rotation ~= 7, "parallax target never changed before cleanup")
            parallax:Disconnect()
            animation._every = originalEvery
            assert(frame.Position == base and frame.Rotation == 7)
            local viewport = make("ViewportFrame")
            local camera = make("Camera"); camera.Parent = viewport
            viewport.CurrentCamera = camera
            local model = make("Model")
            local originalChildCount = #viewport:GetChildren()
            model.Archivable = false
            local orbit = animation:OrbitViewport(viewport, model, {})
            assert(orbit.Camera ~= nil and orbit.Model ~= model)
            assert(model.Archivable == false)
            task.wait()
            orbit:Stop()
            assert(viewport.CurrentCamera == camera)
            assert(model.Parent ~= nil)
            assert(#viewport:GetChildren() == originalChildCount, "orbit left its owned camera or clone in the viewport")
            animation:StopAll()
            local snapshot = animation:Snapshot()
            assert(snapshot.Connections == 0 and snapshot.Tweens == 0 and snapshot.Springs == 0)
        end)
    end)
    context.test("newer orbit keeps camera ownership and restores the caller camera", function()
        withAnimation(function(animation, make)
            local viewport = make("ViewportFrame")
            local callerCamera = make("Camera")
            local readable = pcall(function()
                return viewport.CurrentCamera
            end)
            if readable then
                callerCamera.Parent = viewport
                viewport.CurrentCamera = callerCamera
            else
                viewport = make("Folder")
                callerCamera.Parent = viewport
                rawset(viewport, "CurrentCamera", callerCamera)
            end
            local first = animation:OrbitViewport(viewport, nil, {})
            local second = animation:OrbitViewport(viewport, nil, {})
            assert(first and second and viewport.CurrentCamera == second.Camera, "newer orbit did not take the viewport camera")
            first:Stop()
            assert(viewport.CurrentCamera == second.Camera, "older orbit restored over a newer orbit")
            second:Stop()
            assert(viewport.CurrentCamera == callerCamera, "newer orbit did not restore the caller camera")
        end, {DisableAnimations = true})
    end)
end
