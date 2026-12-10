return function(_, context)
    local Animation = require("Animation")
    local function signal()
        local event = {Listeners = {}}
        function event:Connect(callback)
            local connection = {Connected = true, Callback = callback}
            function connection:Disconnect()
                if not self.Connected then return end
                self.Connected = false
                local index = table.find(event.Listeners, self)
                if index then table.remove(event.Listeners, index) end
            end
            connection.Destroy = connection.Disconnect
            event.Listeners[#event.Listeners + 1] = connection
            return connection
        end
        function event:Fire(...)
            for _, connection in ipairs(table.clone(self.Listeners)) do
                if connection.Connected then connection.Callback(...) end
            end
        end
        return event
    end
    local function tweenService(runtime)
        return {Create = function(_, instance, info, goals)
            local tween = {Completed = signal(), Active = true, Timer = nil}
            function tween:Play()
                if not self.Active or self.Timer then return end
                self.Timer = runtime:Delay(info.Time or 0, function()
                    if not self.Active then return end
                    self.Active = false
                    for property, value in pairs(goals) do instance[property] = value end
                    self.Completed:Fire()
                end)
            end
            function tween:Cancel()
                if not self.Active then return end
                self.Active = false
                if self.Timer then self.Timer:Disconnect() end
                self.Completed:Fire()
            end
            return tween
        end}
    end
    local function withAnimation(callback, flags)
        local Runtime = context.modules.Runtime
        local runtime = Runtime.new()
        local animation = Animation.new(flags or {}, runtime)
        animation._services.TweenService = tweenService(runtime)
        local root = Instance.new("Folder")
        local function make(className)
            local instance = Instance.new(className)
            instance.Parent = root
            return instance
        end
        local ok, detail = xpcall(function() callback(animation, make, runtime) end, debug.traceback)
        animation:Destroy(); runtime:Destroy(); root:Destroy()
        assert(ok, detail)
    end
    context.test("native tweens honor speed, property replacement and reduced motion", function()
        withAnimation(function(animation, make, runtime)
            local target = make("NumberValue")
            target.Value = 0
            assert(animation:Tween(target, 1, {Value = 10}) ~= nil)
            assert(animation:Tween(target, 1, {Value = 20}) ~= nil)
            assert(animation:Snapshot().Tweens == 1)
            runtime:Step(0.65)
            assert(math.abs(target.Value - 20) < 0.01)
            assert(animation:Snapshot().Tweens == 0)
            animation.Flags.DisableAnimations = true
            assert(animation:Tween(target, 1, {Value = 7}) == nil)
            assert(target.Value == 7)
        end, {AnimationSpeed = 2})
    end)
    context.test("real springs converge for scalar, vector, color and UDim2 values", function()
        withAnimation(function(animation, make, runtime)
            local scalar = make("NumberValue")
            local vector = make("Vector3Value")
            local color = make("Color3Value")
            local frame = make("Frame")
            animation:Spring(scalar, "Value", 9)
            animation:Spring(vector, "Value", Vector3.new(2, -3, 4))
            animation:Spring(color, "Value", Color3.new(0.2, 0.4, 0.7))
            animation:Spring(frame, "Position", UDim2.new(0.4, 12, 0.6, -8))
            for _ = 1, 300 do runtime:Step(1 / 120) end
            assert(math.abs(scalar.Value - 9) < 0.02)
            assert((vector.Value - Vector3.new(2, -3, 4)).Magnitude < 0.02)
            assert(math.abs(color.Value.B - 0.7) < 0.02)
            assert(math.abs(frame.Position.X.Offset - 12) < 0.02)
            assert(animation:Snapshot().Springs == 0)
        end)
    end)
    context.test("sequence cancellation prevents callbacks after waits and in-flight tweens", function()
        withAnimation(function(animation, make, runtime)
            local scalar = make("NumberValue")
            local invoked = 0
            local waiting = animation:Sequence({{Wait = 0.2}, {Callback = function() invoked += 1 end}})
            waiting:Cancel()
            local tweening = animation:Sequence({{Target = scalar, Goals = {Value = 10}, Duration = 0.3}, {Callback = function() invoked += 1 end}})
            tweening:Cancel()
            runtime:Step(0.4)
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
    context.test("manual viewport orbit drags and zooms its supplied camera without auto-spin", function()
        withAnimation(function(animation, make, runtime)
            local viewport = make("ViewportFrame")
            local camera = make("Camera")
            camera.Parent = viewport
            viewport.CurrentCamera = camera
            local orbit = animation:OrbitViewport(viewport, nil, {
                Camera = camera,
                CloneModel = false,
                Center = Vector3.new(0, 0, 0),
                Distance = 4,
                MinDistance = 2,
                MaxDistance = 8,
            })
            assert(orbit and orbit.Camera == camera, "manual orbit did not retain the supplied viewport camera")
            local before = camera.CFrame.Position
            assert(orbit:Drag(Vector2.new(48, 24)), "manual orbit rejected pointer deltas")
            assert(camera.CFrame.Position ~= before, "manual orbit drag did not move the owned viewport camera")
            local distance = orbit.Distance
            assert(orbit:Zoom(1), "manual orbit rejected a positive zoom step")
            assert(orbit.Distance < distance, "mouse-wheel zoom did not move the manual orbit camera closer")
            local settled = camera.CFrame
            runtime:Step(1)
            assert(camera.CFrame == settled, "manual orbit auto-spun without an explicit request")
            orbit:Stop()
            assert(viewport.CurrentCamera == camera and camera.Parent == viewport, "manual orbit changed or destroyed the supplied camera")
        end)
    end)
    context.test("cancel tree tears down a model-less manual orbit by its camera", function()
        withAnimation(function(animation, make)
            local viewport = make("ViewportFrame")
            local camera = make("Camera")
            camera.Parent = viewport
            viewport.CurrentCamera = camera
            local orbit = animation:OrbitViewport(viewport, nil, {Camera = camera, CloneModel = false})
            assert(orbit and animation:CancelTree(camera) == true, "camera cancellation did not reach a model-less orbit")
            assert(animation:Snapshot().Connections == 0, "camera cancellation leaked the orbit motion")
            assert(not orbit:Drag(Vector2.new(40, 0)), "camera cancellation left the stopped orbit controller active")
        end)
    end)
    context.test("stopped manual orbit cannot restart an untracked auto-rotation", function()
        withAnimation(function(animation, make, runtime)
            local viewport = make("ViewportFrame")
            local camera = make("Camera")
            camera.Parent = viewport
            viewport.CurrentCamera = camera
            local orbit = animation:OrbitViewport(viewport, nil, {Camera = camera, CloneModel = false})
            local yaw = orbit.Yaw
            orbit:Stop()
            assert(not orbit:SetAutoRotate(true), "stopped orbit restarted an untracked ticker")
            runtime:Step(1)
            assert(orbit.Yaw == yaw and animation:Snapshot().Connections == 0, "stopped orbit continued after teardown")
        end)
    end)
    context.test("detaching a manual viewport tears down its input ownership", function()
        withAnimation(function(animation, make)
            local viewport = make("ViewportFrame")
            local camera = make("Camera")
            camera.Parent = viewport
            viewport.CurrentCamera = camera
            local orbit = animation:OrbitViewport(viewport, nil, {Camera = camera, CloneModel = false})
            viewport.Parent = nil
            assert(orbit.Stopped and animation:Snapshot().Connections == 0, "detached viewport retained manual orbit ownership")
            assert(not orbit:Drag(Vector2.new(30, 0)), "detached viewport retained an active orbit controller")
        end)
    end)
    context.test("detaching a supplied manual orbit camera tears down input ownership", function()
        withAnimation(function(animation, make)
            local viewport = make("ViewportFrame")
            local camera = make("Camera")
            camera.Parent = viewport
            viewport.CurrentCamera = camera
            local orbit = animation:OrbitViewport(viewport, nil, {Camera = camera, CloneModel = false})
            camera.Parent = nil
            assert(orbit.Stopped and animation:Snapshot().Connections == 0, "detached supplied camera retained manual orbit ownership")
        end)
    end)
    context.test("ancestor changes tear down manual viewport ownership", function()
        withAnimation(function(animation, make)
            local container = make("Folder")
            local viewport = make("ViewportFrame")
            viewport.Parent = container
            local camera = make("Camera")
            camera.Parent = viewport
            viewport.CurrentCamera = camera
            local orbit = animation:OrbitViewport(viewport, nil, {Camera = camera, CloneModel = false})
            container.Parent = nil
            task.wait()
            assert(orbit.Stopped and animation:Snapshot().Connections == 0, "ancestor detachment retained manual viewport ownership")
        end)
    end)
end
