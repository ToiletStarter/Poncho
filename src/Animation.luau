local Animation = {}
Animation.__index = Animation

local function removeValue(values, value)
    for index = #values, 1, -1 do
        if values[index] == value then
            table.remove(values, index)
            return true
        end
    end
    return false
end

local function copyArray(values)
    local copy = {}
    for index, value in ipairs(values) do
        copy[index] = value
    end
    return copy
end

local function disconnect(handle)
    if not handle then
        return false
    end
    for _, name in ipairs({"Disconnect", "Cancel", "Destroy"}) do
        local method = handle[name]
        if type(method) == "function" then
            local ok = pcall(method, handle)
            return ok
        end
    end
    return false
end

local function isAlive(instance)
    if not instance then
        return false
    end
    local ok, parent = pcall(function()
        return instance.Parent
    end)
    return ok and parent ~= nil
end

local function isDescendantOrSelf(instance, root)
    if not instance or not root then
        return false
    end
    if instance == root then
        return true
    end
    local ok, result = pcall(function()
        return instance:IsDescendantOf(root)
    end)
    if ok then
        return result
    end
    local current = instance
    for _ = 1, 256 do
        local parentOk, parent = pcall(function()
            return current.Parent
        end)
        if not parentOk or not parent then
            return false
        end
        if parent == root then
            return true
        end
        current = parent
    end
    return false
end

local function valueType(value)
    local kind = typeof(value)
    if kind == "table" and type(value) == "table" then
        local tagged = rawget(value, "__type")
        if type(tagged) == "string" then
            return tagged
        end
    end
    return kind
end

local function supportedKind(kind)
    return kind == "number" or kind == "Vector2" or kind == "Vector3" or kind == "UDim2" or kind == "Color3"
end

local function componentsFor(value, kind)
    if kind == "number" then
        return {value}
    end
    if kind == "Vector2" then
        return {value.X, value.Y}
    end
    if kind == "Vector3" then
        return {value.X, value.Y, value.Z}
    end
    if kind == "UDim2" then
        return {value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset}
    end
    if kind == "Color3" then
        return {value.R, value.G, value.B}
    end
    return nil
end

local function copyComponents(values)
    local copy = {}
    for index, value in ipairs(values) do
        copy[index] = value
    end
    return copy
end

local function clamp(value, minimum, maximum)
    if value < minimum then
        return minimum
    end
    if value > maximum then
        return maximum
    end
    return value
end

local function buildValue(kind, values)
    if kind == "number" then
        return values[1]
    end
    if kind == "Vector2" then
        return Vector2.new(values[1], values[2])
    end
    if kind == "Vector3" then
        return Vector3.new(values[1], values[2], values[3])
    end
    if kind == "UDim2" then
        return UDim2.new(values[1], values[2], values[3], values[4])
    end
    if kind == "Color3" then
        return Color3.new(clamp(values[1], 0, 1), clamp(values[2], 0, 1), clamp(values[3], 0, 1))
    end
    return nil
end

local function maxDifference(left, right)
    local maximum = 0
    for index, value in ipairs(left) do
        maximum = math.max(maximum, math.abs(value - right[index]))
    end
    return maximum
end

local function maxMagnitude(values)
    local maximum = 0
    for _, value in ipairs(values) do
        maximum = math.max(maximum, math.abs(value))
    end
    return maximum
end

local function finite(value)
    return value == value and value > -math.huge and value < math.huge
end

function Animation.new(flags, runtime)
    return setmetatable({
        Flags = flags or {},
        Runtime = runtime,
        Tweens = {},
        Springs = {},
        Connections = {},
        Sequences = {},
        RunService = nil,
        Input = nil,
        _services = {},
        _tweenRecords = {},
        _tweenByProperty = {},
        _motions = {},
        _sequenceSet = {},
        _orbitByViewport = {},
        _springHandle = nil,
        _destroyed = false,
        _destroying = false,
    }, Animation)
end

function Animation:_speed()
    local speed = tonumber(self.Flags and self.Flags.AnimationSpeed)
    if speed and speed > 0 then
        return speed
    end
    return 1
end

function Animation:_disabled()
    return self.Flags and self.Flags.DisableAnimations == true
end

function Animation:_service(name)
    local service = self._services[name]
    if service then
        return service
    end
    local ok, result = pcall(function()
        return game:GetService(name)
    end)
    if ok then
        self._services[name] = result
        return result
    end
    return nil
end

function Animation:_every(callback, owner)
    if self.Runtime and type(self.Runtime.Every) == "function" then
        local runtimeOwner = type(owner) == "table" and type(owner.Give) == "function" and owner or nil
        local ok, handle = pcall(function()
            return self.Runtime:Every(callback, runtimeOwner)
        end)
        if ok and handle then
            return handle
        end
    end
    local runService = self.RunService or self:_service("RunService")
    self.RunService = runService
    local signal = runService and (runService.Heartbeat or runService.RenderStepped)
    if not signal then
        return nil
    end
    local ok, connection = pcall(function()
        return signal:Connect(callback)
    end)
    if ok then
        return connection
    end
    return nil
end

function Animation:_delay(seconds, callback, owner)
    if self.Runtime and type(self.Runtime.Delay) == "function" then
        local ok, handle = pcall(function()
            return self.Runtime:Delay(seconds, callback, owner)
        end)
        if ok and handle then
            return handle
        end
    end
    local state = {Active = true}
    local handle = {}
    function handle:Disconnect()
        if not state.Active then
            return false
        end
        state.Active = false
        return true
    end
    handle.Cancel = handle.Disconnect
    handle.Destroy = handle.Disconnect
    task.delay(math.max(0, tonumber(seconds) or 0), function()
        if not state.Active then
            return
        end
        state.Active = false
        if not self._destroyed then
            callback()
        end
    end)
    return handle
end

function Animation:_trackMotion(targets, cleanup, handle, properties)
    local record = {Targets = targets or {}, Cleanup = cleanup, Properties = properties, Active = true}
    handle = handle or {}
    record.Handle = handle
    self._motions[record] = true
    table.insert(self.Connections, handle)
    local function release()
        if not record.Active then
            return false
        end
        record.Active = false
        self._motions[record] = nil
        removeValue(self.Connections, handle)
        pcall(cleanup)
        return true
    end
    function handle:Disconnect()
        return release()
    end
    handle.Cancel = handle.Disconnect
    handle.Destroy = handle.Disconnect
    return handle, record
end

function Animation:_removeTweenRecord(record)
    if not record or record.Removed then
        return false
    end
    record.Removed = true
    self._tweenRecords[record.Tween] = nil
    local properties = self._tweenByProperty[record.Instance]
    if properties then
        for property in pairs(record.Goals) do
            if properties[property] == record then
                properties[property] = nil
            end
        end
        if next(properties) == nil then
            self._tweenByProperty[record.Instance] = nil
        end
    end
    disconnect(record.Connection)
    record.Connection = nil
    removeValue(self.Tweens, record.Tween)
    return true
end

function Animation:_cancelTweenRecord(record)
    if not self:_removeTweenRecord(record) then
        return false
    end
    pcall(function()
        record.Tween:Cancel()
    end)
    return true
end

function Animation:_cancelTween(instance, property)
    local records = {}
    if property ~= nil then
        local properties = self._tweenByProperty[instance]
        local record = properties and properties[property]
        if record then
            table.insert(records, record)
        end
    else
        for _, record in pairs(self._tweenRecords) do
            if record.Instance == instance then
                table.insert(records, record)
            end
        end
    end
    local cancelled = false
    for _, record in ipairs(records) do
        cancelled = self:_cancelTweenRecord(record) or cancelled
    end
    return cancelled
end

function Animation:Tween(instance, duration, goals, easingStyle, easingDirection)
    if self._destroyed or not isAlive(instance) or type(goals) ~= "table" then
        return nil
    end
    local tweenGoals = {}
    for property, value in pairs(goals) do
        tweenGoals[property] = value
    end
    for property in pairs(tweenGoals) do
        self:_cancelSequenceTween(instance, property)
        self:_cancelTween(instance, property)
        self:_cancelSpring(instance, property)
    end
    if self:_disabled() then
        for property, value in pairs(tweenGoals) do
            pcall(function()
                instance[property] = value
            end)
        end
        return nil
    end
    local tweenService = self:_service("TweenService")
    if not tweenService then
        return nil
    end
    local effectiveDuration = math.max(0, (tonumber(duration) or 0.16) / self:_speed())
    local style = easingStyle or Enum.EasingStyle.Quad
    local direction = easingDirection or Enum.EasingDirection.Out
    local ok, tween = pcall(function()
        return tweenService:Create(instance, TweenInfo.new(effectiveDuration, style, direction), tweenGoals)
    end)
    if not ok or not tween then
        return nil
    end
    local record = {Instance = instance, Tween = tween, Goals = tweenGoals, Removed = false, Connection = nil}
    self._tweenRecords[tween] = record
    local properties = self._tweenByProperty[instance]
    if not properties then
        properties = {}
        self._tweenByProperty[instance] = properties
    end
    for property in pairs(tweenGoals) do
        properties[property] = record
    end
    table.insert(self.Tweens, tween)
    local completed = tween.Completed
    if completed and type(completed.Connect) == "function" then
        local connected, connection = pcall(function()
            return completed:Connect(function()
                self:_removeTweenRecord(record)
            end)
        end)
        if connected then
            record.Connection = connection
        end
    end
    local played = pcall(function()
        tween:Play()
    end)
    if not played then
        self:_removeTweenRecord(record)
        return nil
    end
    return tween
end

function Animation:_removeSpring(instance, property)
    local properties = self.Springs[instance]
    local state = properties and properties[property]
    if not state then
        return false
    end
    state.Active = false
    properties[property] = nil
    if next(properties) == nil then
        self.Springs[instance] = nil
    end
    return true
end

function Animation:_hasSprings()
    return next(self.Springs) ~= nil
end

function Animation:_stopSpringLoop()
    local handle = self._springHandle
    self._springHandle = nil
    disconnect(handle)
end

function Animation:_cancelSpring(instance, property)
    local cancelled = self:_removeSpring(instance, property)
    if not self:_hasSprings() then
        self:_stopSpringLoop()
    end
    return cancelled
end

function Animation:_ensureSpringLoop()
    if self._springHandle or self._destroyed or not self:_hasSprings() then
        return
    end
    self._springHandle = self:_every(function(delta)
        self:_stepSprings(delta)
    end, self)
end

function Animation:_stepSprings(delta)
    if not self:_hasSprings() then
        self:_stopSpringLoop()
        return
    end
    local elapsed = math.min(math.max(0, tonumber(delta) or 0) * self:_speed(), 0.25)
    if elapsed <= 0 then
        return
    end
    local steps = math.max(1, math.ceil(elapsed / (1 / 120)))
    local stepDelta = elapsed / steps
    local pending = {}
    for instance, properties in pairs(self.Springs) do
        for property, state in pairs(properties) do
            table.insert(pending, {Instance = instance, Property = property, State = state})
        end
    end
    for _, entry in ipairs(pending) do
        local instance = entry.Instance
        local property = entry.Property
        local state = entry.State
        local properties = self.Springs[instance]
        if properties and properties[property] == state and isAlive(instance) and state.Active then
            local stiffness = math.max(0, tonumber(state.Settings.Stiffness) or 180)
            local damping = math.max(0, tonumber(state.Settings.Damping) or 24)
            local invalid = false
            for _ = 1, steps do
                for index, current in ipairs(state.Components) do
                    local target = state.TargetComponents[index]
                    local velocity = state.VelocityComponents[index]
                    local acceleration = (target - current) * stiffness - velocity * damping
                    velocity += acceleration * stepDelta
                    current += velocity * stepDelta
                    if not finite(current) or not finite(velocity) then
                        invalid = true
                        break
                    end
                    state.Components[index] = current
                    state.VelocityComponents[index] = velocity
                end
                if invalid then
                    break
                end
            end
            if invalid then
                self:_removeSpring(instance, property)
            else
                local result = buildValue(state.Kind, state.Components)
                local assigned = result and pcall(function()
                    instance[property] = result
                end)
                if not assigned then
                    self:_removeSpring(instance, property)
                else
                    state.Value = result
                    state.Velocity = buildValue(state.Kind, state.VelocityComponents)
                    local epsilon = math.max(0.000001, tonumber(state.Settings.Epsilon) or 0.001)
                    local restVelocity = math.max(0.000001, tonumber(state.Settings.RestVelocity) or 0.001)
                    if maxDifference(state.Components, state.TargetComponents) <= epsilon and maxMagnitude(state.VelocityComponents) <= restVelocity then
                        state.Components = copyComponents(state.TargetComponents)
                        state.VelocityComponents = {}
                        for index = 1, #state.Components do
                            state.VelocityComponents[index] = 0
                        end
                        state.Value = state.Target
                        state.Velocity = buildValue(state.Kind, state.VelocityComponents)
                        pcall(function()
                            instance[property] = state.Target
                        end)
                        self:_removeSpring(instance, property)
                    end
                end
            end
        else
            self:_removeSpring(instance, property)
        end
    end
    if not self:_hasSprings() then
        self:_stopSpringLoop()
    end
end

function Animation:Spring(instance, property, target, settings)
    settings = settings or {}
    if self._destroyed or not isAlive(instance) then
        return nil
    end
    local read, current = pcall(function()
        return instance[property]
    end)
    if not read then
        return nil
    end
    local kind = valueType(target)
    if not supportedKind(kind) then
        error("unsupported spring value type: " .. tostring(kind), 2)
    end
    if valueType(current) ~= kind then
        error("unsupported spring value type: expected " .. tostring(kind) .. ", got " .. tostring(valueType(current)), 2)
    end
    local currentComponents = componentsFor(current, kind)
    local targetComponents = componentsFor(target, kind)
    if not currentComponents or not targetComponents then
        error("unsupported spring value type: " .. tostring(kind), 2)
    end
    self:_cancelSequenceTween(instance, property)
    self:_cancelTween(instance, property)
    if self:_disabled() then
        self:_cancelSpring(instance, property)
        pcall(function()
            instance[property] = target
        end)
        return nil
    end
    local properties = self.Springs[instance]
    if not properties then
        properties = {}
        self.Springs[instance] = properties
    end
    local state = properties[property]
    if state then
        state.Target = target
        state.TargetComponents = copyComponents(targetComponents)
        state.Settings = settings
        state.Active = true
        self:_ensureSpringLoop()
        return state
    end
    local velocity = {}
    for index = 1, #currentComponents do
        velocity[index] = 0
    end
    state = {
        Instance = instance,
        Property = property,
        Kind = kind,
        Value = current,
        Target = target,
        Velocity = buildValue(kind, velocity),
        Components = copyComponents(currentComponents),
        TargetComponents = copyComponents(targetComponents),
        VelocityComponents = velocity,
        Settings = settings,
        Active = true,
    }
    properties[property] = state
    self:_ensureSpringLoop()
    return state
end

function Animation:_removeSequence(controller)
    if not self._sequenceSet[controller] then
        return false
    end
    self._sequenceSet[controller] = nil
    controller.Done = true
    if controller.Delay then
        disconnect(controller.Delay)
        controller.Delay = nil
    end
    if controller.TweenConnection then
        disconnect(controller.TweenConnection)
        controller.TweenConnection = nil
    end
    controller.Tween = nil
    removeValue(self.Sequences, controller)
    return true
end

function Animation:_cancelSequence(controller)
    if not controller or controller.Cancelled or controller.Done then
        return false
    end
    controller.Cancelled = true
    local delay = controller.Delay
    controller.Delay = nil
    disconnect(delay)
    local tweenConnection = controller.TweenConnection
    controller.TweenConnection = nil
    disconnect(tweenConnection)
    local tween = controller.Tween
    controller.Tween = nil
    if tween then
        local record = self._tweenRecords[tween]
        if record then
            self:_cancelTweenRecord(record)
        else
            pcall(function()
                tween:Cancel()
            end)
        end
    end
    self:_removeSequence(controller)
    return true
end

function Animation:_cancelSequenceTween(instance, property)
    local cancelled = false
    for _, controller in ipairs(copyArray(self.Sequences)) do
        local tween = controller.Tween
        local record = tween and self._tweenRecords[tween]
        if record and record.Instance == instance and (property == nil or record.Goals[property] ~= nil) then
            cancelled = self:_cancelSequence(controller) or cancelled
        end
    end
    return cancelled
end

function Animation:_advanceSequence(controller)
    if controller.Cancelled or controller.Done or self._destroyed then
        return
    end
    while not controller.Cancelled and not controller.Done and not self._destroyed do
        local step = controller.Steps[controller.Index]
        if not step then
            self:_removeSequence(controller)
            return
        end
        controller.Index += 1
        if step.Wait ~= nil then
            local delay = math.max(0, (tonumber(step.Wait) or 0) / self:_speed())
            if delay > 0 then
                local handle
                handle = self:_delay(delay, function()
                    if controller.Delay == handle then
                        controller.Delay = nil
                    end
                    if not controller.Cancelled and not controller.Done and not self._destroyed then
                        self:_advanceSequence(controller)
                    end
                end, controller)
                controller.Delay = handle
                return
            end
        elseif step.Target and step.Goals then
            local tween = self:Tween(step.Target, step.Duration or 0.16, step.Goals, step.Style, step.Direction)
            if tween then
                controller.Tween = tween
                local completed = tween.Completed
                if completed and type(completed.Connect) == "function" then
                    local connection
                    local connected = pcall(function()
                        connection = completed:Connect(function()
                            if controller.Tween ~= tween then
                                return
                            end
                            controller.Tween = nil
                            local currentConnection = controller.TweenConnection
                            controller.TweenConnection = nil
                            disconnect(currentConnection)
                            if not controller.Cancelled and not controller.Done and not self._destroyed then
                                self:_advanceSequence(controller)
                            end
                        end)
                    end)
                    if connected then
                        controller.TweenConnection = connection
                        return
                    end
                end
                controller.Tween = nil
            end
        elseif type(step.Callback) == "function" then
            if not controller.Cancelled and not self._destroyed then
                local ok, detail = xpcall(step.Callback, debug.traceback)
                if not ok then
                    controller.Error = tostring(detail)
                    self:_cancelSequence(controller)
                    local reporter = self.Runtime and self.Runtime.OnError
                    if type(reporter) == "function" then pcall(reporter, detail) else warn(detail) end
                    return
                end
            end
        end
    end
end

function Animation:Sequence(steps)
    local animation = self
    local controller = {
        Steps = type(steps) == "table" and steps or {},
        Index = 1,
        Cancelled = self._destroyed,
        Done = self._destroyed,
        Delay = nil,
        Tween = nil,
        TweenConnection = nil,
    }
    function controller:Cancel()
        return animation:_cancelSequence(self)
    end
    controller.Disconnect = controller.Cancel
    controller.Destroy = controller.Cancel
    if self._destroyed then
        return controller
    end
    table.insert(self.Sequences, controller)
    self._sequenceSet[controller] = true
    self:_advanceSequence(controller)
    return controller
end

function Animation:_sequenceMatches(controller, instance, property, root)
    for _, step in ipairs(controller.Steps) do
        local target = step and step.Target
        if target then
            local matched = root and isDescendantOrSelf(target, root) or target == instance
            if matched and (property == nil or (step.Goals and step.Goals[property] ~= nil)) then
                return true
            end
        end
    end
    return false
end

function Animation:Cancel(instance, property)
    if not instance then
        return false
    end
    local cancelled = false
    for _, controller in ipairs(copyArray(self.Sequences)) do
        if self:_sequenceMatches(controller, instance, property, nil) then
            cancelled = self:_cancelSequence(controller) or cancelled
        end
    end
    cancelled = self:_cancelTween(instance, property) or cancelled
    local properties = self.Springs[instance]
    if properties then
        local names = {}
        for propertyName in pairs(properties) do
            if property == nil or propertyName == property then
                table.insert(names, propertyName)
            end
        end
        for _, propertyName in ipairs(names) do
            cancelled = self:_removeSpring(instance, propertyName) or cancelled
        end
    end
    if not self:_hasSprings() then
        self:_stopSpringLoop()
    end
    local motions = {}
    for record in pairs(self._motions) do
        local matched = false
        for _, target in ipairs(record.Targets) do
            if target == instance and (property == nil or (record.Properties and record.Properties[property])) then
                matched = true
                break
            end
        end
        if matched then
            table.insert(motions, record)
        end
    end
    for _, record in ipairs(motions) do
        cancelled = record.Handle:Disconnect() or cancelled
    end
    return cancelled
end

function Animation:CancelTree(root)
    if not root then
        return false
    end
    local cancelled = false
    for _, controller in ipairs(copyArray(self.Sequences)) do
        if self:_sequenceMatches(controller, nil, nil, root) then
            cancelled = self:_cancelSequence(controller) or cancelled
        end
    end
    local tweens = {}
    for _, record in pairs(self._tweenRecords) do
        if isDescendantOrSelf(record.Instance, root) then
            table.insert(tweens, record)
        end
    end
    for _, record in ipairs(tweens) do
        cancelled = self:_cancelTweenRecord(record) or cancelled
    end
    local springs = {}
    for instance, properties in pairs(self.Springs) do
        if isDescendantOrSelf(instance, root) then
            for property in pairs(properties) do
                table.insert(springs, {Instance = instance, Property = property})
            end
        end
    end
    for _, entry in ipairs(springs) do
        cancelled = self:_removeSpring(entry.Instance, entry.Property) or cancelled
    end
    if not self:_hasSprings() then
        self:_stopSpringLoop()
    end
    local motions = {}
    for record in pairs(self._motions) do
        local matched = false
        for _, target in ipairs(record.Targets) do
            if isDescendantOrSelf(target, root) then
                matched = true
                break
            end
        end
        if matched then
            table.insert(motions, record)
        end
    end
    for _, record in ipairs(motions) do
        cancelled = record.Handle:Disconnect() or cancelled
    end
    return cancelled
end

function Animation:Depth(instance, options)
    options = options or {}
    if self._destroyed or not isAlive(instance) then
        return nil
    end
    local scale
    pcall(function()
        scale = instance:FindFirstChildOfClass("UIScale")
    end)
    if not scale then
        scale = Instance.new("UIScale")
        scale.Parent = instance
    end
    local amount = tonumber(options.Amount) or 1.015
    local enter
    local leave
    local handle
    handle = self:_trackMotion({instance, scale}, function()
        disconnect(enter)
        disconnect(leave)
        self:Cancel(scale)
    end, nil, {Scale = true})
    handle.Scale = scale
    if options.Hover ~= false then
        enter = instance.MouseEnter:Connect(function()
            if not self._destroyed then
                self:Tween(scale, 0.14, {Scale = amount})
            end
        end)
        leave = instance.MouseLeave:Connect(function()
            if not self._destroyed then
                self:Tween(scale, 0.16, {Scale = 1})
            end
        end)
    end
    return handle
end

function Animation:Parallax(instance, options)
    options = options or {}
    if self._destroyed or not isAlive(instance) then
        return nil
    end
    local readPosition, basePosition = pcall(function()
        return instance.Position
    end)
    if not readPosition or valueType(basePosition) ~= "UDim2" then
        return nil
    end
    local readRotation, baseRotation = pcall(function()
        return instance.Rotation
    end)
    if not readRotation then
        baseRotation = 0
    end
    local range = tonumber(options.Range or options.Amount) or 8
    local rotation = tonumber(options.Rotation) or 3
    local ticker
    local handle
    handle = self:_trackMotion({instance}, function()
        disconnect(ticker)
        if isAlive(instance) then
            pcall(function()
                instance.Position = basePosition
            end)
            pcall(function()
                instance.Rotation = baseRotation
            end)
        end
    end, nil, {Position = true, Rotation = true})
    handle.Restore = handle.Disconnect
    if self:_disabled() then
        return handle
    end
    self.Input = self.Input or self:_service("UserInputService")
    ticker = self:_every(function()
        if self._destroyed or not isAlive(instance) then
            handle:Disconnect()
            return
        end
        local input = self.Input
        if not input then
            return
        end
        local mouseOk, mouse = pcall(function()
            return input:GetMouseLocation()
        end)
        if not mouseOk or not mouse then
            return
        end
        local camera
        pcall(function()
            camera = workspace.CurrentCamera
        end)
        local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
        local width = math.max(1, tonumber(viewport.X) or 1)
        local height = math.max(1, tonumber(viewport.Y) or 1)
        local x = ((mouse.X / width) - 0.5) * 2
        local y = ((mouse.Y / height) - 0.5) * 2
        pcall(function()
            instance.Position = UDim2.new(basePosition.X.Scale, basePosition.X.Offset + x * range, basePosition.Y.Scale, basePosition.Y.Offset + y * range)
        end)
        pcall(function()
            instance.Rotation = baseRotation - x * rotation
        end)
    end, handle)
    if not ticker then
        handle:Disconnect()
    end
    return handle
end

function Animation:OrbitViewport(viewport, model, options)
    options = options or {}
    if self._destroyed or not isAlive(viewport) then
        return nil
    end
    local previous = self._orbitByViewport[viewport]
    if previous then
        disconnect(previous)
    end
    local priorCamera
    pcall(function()
        priorCamera = viewport.CurrentCamera
    end)
    local camera = Instance.new("Camera")
    camera.Parent = viewport
    pcall(function()
        viewport.CurrentCamera = camera
    end)
    local subject = model
    local createdModel = false
    if model then
        local parent
        pcall(function()
            parent = model.Parent
        end)
        if parent ~= viewport then
            local hasArchivable, originalArchivable = pcall(function()
                return model.Archivable
            end)
            if hasArchivable then
                pcall(function()
                    model.Archivable = true
                end)
            end
            local cloned, clone = pcall(function()
                return model:Clone()
            end)
            if hasArchivable then
                pcall(function()
                    model.Archivable = originalArchivable
                end)
            end
            if cloned and clone then
                subject = clone
                createdModel = true
                pcall(function()
                    subject.Parent = viewport
                end)
            else
                subject = nil
            end
        end
    end
    local center = options.Center
    if valueType(center) ~= "Vector3" then
        center = Vector3.new(0, 0, 0)
    end
    local radius = tonumber(options.Radius) or 6
    local speed = tonumber(options.Speed) or 0.8
    local height = tonumber(options.Height) or 1.5
    local angle = tonumber(options.Angle) or 0
    local ticker
    local result = {Camera = camera, Model = subject, Connection = nil}
    self:_trackMotion({viewport, subject}, function()
        disconnect(ticker)
        if self._orbitByViewport[viewport] == result then
            self._orbitByViewport[viewport] = nil
        end
        if isAlive(viewport) then
            local currentCamera
            pcall(function()
                currentCamera = viewport.CurrentCamera
            end)
            if currentCamera == camera then
                pcall(function()
                    viewport.CurrentCamera = priorCamera
                end)
            end
        end
        pcall(function()
            camera:Destroy()
        end)
        if createdModel and subject then
            pcall(function()
                subject:Destroy()
            end)
        end
    end, result, {CFrame = true})
    function result:Stop()
        return self:Disconnect()
    end
    result.Destroy = result.Stop
    result.Cancel = result.Stop
    self._orbitByViewport[viewport] = result
    local function update(delta)
        if self._destroyed or not isAlive(viewport) then
            result:Disconnect()
            return
        end
        angle += (tonumber(delta) or 0) * speed * self:_speed()
        local position = Vector3.new(center.X + math.cos(angle) * radius, center.Y + height, center.Z + math.sin(angle) * radius)
        pcall(function()
            camera.CFrame = CFrame.new(position, center)
        end)
    end
    if self:_disabled() then
        update(0)
        result.Connection = {Disconnect = function() end, Cancel = function() end, Destroy = function() end}
        return result
    end
    ticker = self:_every(update, result)
    if not ticker then
        ticker = {Disconnect = function() end, Cancel = function() end, Destroy = function() end}
    end
    result.Connection = ticker
    return result
end

function Animation:Snapshot()
    local springs = 0
    for _, properties in pairs(self.Springs) do
        for _ in pairs(properties) do
            springs += 1
        end
    end
    return {
        Tweens = #self.Tweens,
        Springs = springs,
        Sequences = #self.Sequences,
        Connections = #self.Connections + (self._springHandle and 1 or 0),
        Destroyed = self._destroyed,
    }
end

function Animation:StopAll()
    for _, controller in ipairs(copyArray(self.Sequences)) do
        self:_cancelSequence(controller)
    end
    local tweens = {}
    for _, record in pairs(self._tweenRecords) do
        table.insert(tweens, record)
    end
    for _, record in ipairs(tweens) do
        self:_cancelTweenRecord(record)
    end
    self.Springs = {}
    self:_stopSpringLoop()
    for _, handle in ipairs(copyArray(self.Connections)) do
        disconnect(handle)
    end
end

function Animation:Destroy()
    if self._destroyed or self._destroying then
        return
    end
    self._destroying = true
    self:StopAll()
    self._destroyed = true
    self._destroying = false
end

return Animation