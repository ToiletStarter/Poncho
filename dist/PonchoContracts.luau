local __resultWriter = writefile
local __nativeEnvironment = getgenv()
local __testEnvironment = {__PONCHO_TEST_RUN = __nativeEnvironment.__PONCHO_TEST_RUN}
local function getgenv() return __testEnvironment end
local __testWarnings = {}
local function warn(...)
    local parts = {}
    for index = 1, select("#", ...) do parts[index] = tostring(select(index, ...)) end
    __testWarnings[#__testWarnings + 1] = table.concat(parts, " ")
end
local __files = {}
local __clipboard = ""
local function writefile(path, value) __files[path] = value end
local function readfile(path) assert(__files[path] ~= nil, "file not found"); return __files[path] end
local function isfile(path) return __files[path] ~= nil end
local function makefolder() end
local function isfolder() return true end
local function delfile(path) __files[path] = nil end
local function listfiles(folder)
    local result = {}
    for path in pairs(__files) do
        if path:sub(1, #folder + 1) == folder .. "/" then result[#result + 1] = path end
    end
    return result
end
local function setclipboard(value) __clipboard = value end
local function getclipboard() return __clipboard end
local __factories = {}
local __cache = {}
local __loading = {}
local function __require(name)
    if __cache[name] ~= nil then return __cache[name] end
    assert(not __loading[name], 'Poncho dependency cycle: ' .. tostring(name))
    local factory = __factories[name]
    assert(factory, 'Poncho module not found: ' .. tostring(name))
    __loading[name] = true
    local value = factory(__require)
    __loading[name] = nil
    __cache[name] = value
    return value
end
__factories['Animation'] = function(require)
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
    local animation = self
    local previous = self._orbitByViewport[viewport]
    if previous then
        disconnect(previous)
    end
    local priorCamera
    pcall(function()
        priorCamera = viewport.CurrentCamera
    end)
    local camera = options.Camera
    local createdCamera = not isAlive(camera)
    if createdCamera then
        camera = Instance.new("Camera")
        camera.Parent = viewport
    end
    pcall(function()
        viewport.CurrentCamera = camera
    end)
    local subject = model
    local createdModel = false
    if model and options.CloneModel ~= false and not isDescendantOrSelf(model, viewport) then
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
    local center = valueType(options.Center) == "Vector3" and options.Center or Vector3.new(0, 0, 0)
    local distance = tonumber(options.Distance or options.Radius) or 4
    if not finite(distance) then distance = 4 end
    local minimum = tonumber(options.MinDistance) or math.max(0.5, distance * 0.35)
    if not finite(minimum) then minimum = 0.5 end
    minimum = math.max(0.1, minimum)
    local maximum = tonumber(options.MaxDistance) or math.max(12, distance * 3)
    if not finite(maximum) then maximum = math.max(12, distance * 3) end
    maximum = math.max(minimum, maximum)
    distance = clamp(distance, minimum, maximum)
    local yawRadians = tonumber(options.YawRadians)
    local yaw = yawRadians and finite(yawRadians) and yawRadians or math.rad(tonumber(options.Yaw or options.Angle) or 45)
    local minimumPitch = math.rad(tonumber(options.MinPitch) or -55)
    local maximumPitch = math.rad(tonumber(options.MaxPitch) or 70)
    if minimumPitch > maximumPitch then minimumPitch, maximumPitch = maximumPitch, minimumPitch end
    local pitchRadians = tonumber(options.PitchRadians)
    local pitch
    if pitchRadians and finite(pitchRadians) then
        pitch = clamp(pitchRadians, minimumPitch, maximumPitch)
    else
        local pitchDegrees = tonumber(options.Pitch)
        if pitchDegrees == nil then
            local height = tonumber(options.Height)
            pitchDegrees = height and math.deg(math.atan(height / math.max(distance, 0.001))) or 8
        end
        pitch = clamp(math.rad(pitchDegrees), minimumPitch, maximumPitch)
    end
    local dragSensitivity = tonumber(options.DragSensitivity) or 0.012
    if not finite(dragSensitivity) then dragSensitivity = 0.012 end
    local zoomSensitivity = tonumber(options.ZoomSensitivity) or math.max(0.25, distance * 0.12)
    if not finite(zoomSensitivity) then zoomSensitivity = 0.25 end
    local result = {
        Camera = camera,
        Model = subject,
        Connection = nil,
        Center = center,
        Distance = distance,
        MinDistance = minimum,
        MaxDistance = maximum,
        Yaw = yaw,
        Pitch = pitch,
        DragSensitivity = dragSensitivity,
        ZoomSensitivity = zoomSensitivity,
        AutoRotate = false,
        DragInput = nil,
        DragTouch = false,
        LastPointer = nil,
        _Ticker = nil,
        CameraOverride = valueType(options.CameraCFrame) == "CFrame" and options.CameraCFrame or nil,
        Stopped = false,
    }
    local input = self.Input or self:_service("UserInputService")
    self.Input = input
    local began
    local changed
    local ended
    local focusReleased
    local viewportChanged
    local parentChanged
    local destroying
    local cameraParentChanged
    local cameraDestroying
    local viewportAncestry
    local cameraAncestry
    local targets = {viewport, camera}
    if subject then targets[#targets + 1] = subject end
    self:_trackMotion(targets, function()
        disconnect(result._Ticker)
        disconnect(began)
        disconnect(changed)
        disconnect(ended)
        disconnect(focusReleased)
        disconnect(viewportChanged)
        disconnect(parentChanged)
        disconnect(destroying)
        disconnect(cameraParentChanged)
        disconnect(cameraDestroying)
        disconnect(viewportAncestry)
        disconnect(cameraAncestry)
        result._Ticker = nil
        result.Connection = nil
        result.DragInput = nil
        result.LastPointer = nil
        result.Stopped = true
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
        if createdCamera then
            pcall(function()
                camera:Destroy()
            end)
        end
        if createdModel and subject then
            pcall(function()
                subject:Destroy()
            end)
        end
    end, result, {CFrame = true})
    local function pointerPosition(event)
        local ok, position = pcall(function()
            return event.Position
        end)
        local kind = ok and valueType(position) or nil
        if kind == "Vector3" then
            return Vector2.new(position.X, position.Y), position.Z
        end
        if kind == "Vector2" then
            return position, nil
        end
        return nil, nil
    end
    local function matches(event, inputType)
        local ok, value = pcall(function()
            return event.UserInputType
        end)
        return ok and value == inputType
    end
    function result:Refresh()
        if self.Stopped then return false, "orbit is stopped" end
        if not isAlive(camera) then
            self:Disconnect()
            return false
        end
        local target = self.CameraOverride
        if valueType(target) == "CFrame" then
            local ok = pcall(function()
                camera.CFrame = target
            end)
            return ok
        end
        local horizontal = math.cos(self.Pitch) * self.Distance
        local position = self.Center + Vector3.new(math.cos(self.Yaw) * horizontal, math.sin(self.Pitch) * self.Distance, math.sin(self.Yaw) * horizontal)
        local ok = pcall(function()
            camera.CFrame = CFrame.new(position, self.Center)
        end)
        return ok
    end
    function result:SetCenter(value)
        if self.Stopped then return false, "orbit is stopped" end
        if valueType(value) ~= "Vector3" then return false, "orbit center must be a Vector3" end
        self.CameraOverride = nil
        self.Center = value
        return self:Refresh()
    end
    function result:SetDistance(value)
        if self.Stopped then return false, "orbit is stopped" end
        value = tonumber(value)
        if not value or not finite(value) then return false, "orbit distance must be finite" end
        self.CameraOverride = nil
        self.Distance = clamp(value, self.MinDistance, self.MaxDistance)
        return self:Refresh()
    end
    function result:Drag(delta)
        if self.Stopped then return false, "orbit is stopped" end
        if valueType(delta) ~= "Vector2" then return false, "orbit drag must be a Vector2" end
        self.CameraOverride = nil
        self.Yaw -= delta.X * self.DragSensitivity
        self.Pitch = clamp(self.Pitch - delta.Y * self.DragSensitivity, minimumPitch, maximumPitch)
        return self:Refresh()
    end
    function result:Zoom(delta)
        if self.Stopped then return false, "orbit is stopped" end
        delta = tonumber(delta)
        if not delta or not finite(delta) then return false, "orbit zoom must be finite" end
        return self:SetDistance(self.Distance - delta * self.ZoomSensitivity)
    end
    local function stopTicker()
        disconnect(result._Ticker)
        result._Ticker = nil
        result.Connection = nil
    end
    function result:SetAutoRotate(enabled)
        if self.Stopped then return false, "orbit is stopped" end
        self.AutoRotate = enabled == true
        stopTicker()
        if self.AutoRotate then self.CameraOverride = nil end
        if not self.AutoRotate or animation._destroyed or animation:_disabled() then return true end
        local speed = tonumber(options.Speed) or 0.8
        if not finite(speed) then speed = 0.8 end
        result._Ticker = animation:_every(function(delta)
            if animation._destroyed or not isAlive(viewport) then
                result:Disconnect()
                return
            end
            result.Yaw += (tonumber(delta) or 0) * speed * animation:_speed()
            result:Refresh()
        end, result)
        result.Connection = result._Ticker
        return true
    end
    began = viewport.InputBegan and viewport.InputBegan:Connect(function(event)
        if matches(event, Enum.UserInputType.MouseButton1) or matches(event, Enum.UserInputType.Touch) then
            local point = pointerPosition(event)
            if point then
                result.DragInput = event
                result.DragTouch = matches(event, Enum.UserInputType.Touch)
                result.LastPointer = point
            end
        end
    end)
    if input then
        changed = input.InputChanged and input.InputChanged:Connect(function(event)
            if not result.DragInput then return end
            local accepted = result.DragTouch and event == result.DragInput or (not result.DragTouch and matches(event, Enum.UserInputType.MouseMovement))
            if not accepted then return end
            local point = pointerPosition(event)
            if point and result.LastPointer then
                result:Drag(point - result.LastPointer)
                result.LastPointer = point
            end
        end)
        ended = input.InputEnded and input.InputEnded:Connect(function(event)
            if not result.DragInput then return end
            if (result.DragTouch and event == result.DragInput) or (not result.DragTouch and matches(event, Enum.UserInputType.MouseButton1)) then
                result.DragInput = nil
                result.LastPointer = nil
            end
        end)
        focusReleased = input.WindowFocusReleased and input.WindowFocusReleased:Connect(function()
            result.DragInput = nil
            result.DragTouch = false
            result.LastPointer = nil
        end)
    end
    viewportChanged = viewport.InputChanged and viewport.InputChanged:Connect(function(event)
        if matches(event, Enum.UserInputType.MouseWheel) then
            local _, delta = pointerPosition(event)
            if delta then result:Zoom(delta) end
        end
    end)
    local parentSignal
    pcall(function()
        parentSignal = viewport:GetPropertyChangedSignal("Parent")
    end)
    if parentSignal and type(parentSignal.Connect) == "function" then
        local ok, connection = pcall(function()
            return parentSignal:Connect(function()
                if not isAlive(viewport) then result:Disconnect() end
            end)
        end)
        if ok then parentChanged = connection end
    end
    local destroyingSignal
    pcall(function()
        destroyingSignal = viewport.Destroying
    end)
    if destroyingSignal and type(destroyingSignal.Connect) == "function" then
        local ok, connection = pcall(function()
            return destroyingSignal:Connect(function() result:Disconnect() end)
        end)
        if ok then destroying = connection end
    end
    local cameraParentSignal
    pcall(function()
        cameraParentSignal = camera:GetPropertyChangedSignal("Parent")
    end)
    if cameraParentSignal and type(cameraParentSignal.Connect) == "function" then
        local ok, connection = pcall(function()
            return cameraParentSignal:Connect(function()
                if not isAlive(camera) then result:Disconnect() end
            end)
        end)
        if ok then cameraParentChanged = connection end
    end
    local cameraDestroyingSignal
    pcall(function()
        cameraDestroyingSignal = camera.Destroying
    end)
    if cameraDestroyingSignal and type(cameraDestroyingSignal.Connect) == "function" then
        local ok, connection = pcall(function()
            return cameraDestroyingSignal:Connect(function() result:Disconnect() end)
        end)
        if ok then cameraDestroying = connection end
    end
    local viewportAncestrySignal
    pcall(function()
        viewportAncestrySignal = viewport.AncestryChanged
    end)
    if viewportAncestrySignal and type(viewportAncestrySignal.Connect) == "function" then
        local ok, connection = pcall(function()
            return viewportAncestrySignal:Connect(function() result:Disconnect() end)
        end)
        if ok then viewportAncestry = connection end
    end
    local cameraAncestrySignal
    pcall(function()
        cameraAncestrySignal = camera.AncestryChanged
    end)
    if cameraAncestrySignal and type(cameraAncestrySignal.Connect) == "function" then
        local ok, connection = pcall(function()
            return cameraAncestrySignal:Connect(function() result:Disconnect() end)
        end)
        if ok then cameraAncestry = connection end
    end
    function result:Stop()
        return self:Disconnect()
    end
    result.Destroy = result.Stop
    result.Cancel = result.Stop
    self._orbitByViewport[viewport] = result
    result:Refresh()
    result:SetAutoRotate(options.AutoRotate == true)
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
end
__factories['ColorWheel'] = function(require)
local ColorWheel = {}

local path = "Poncho/assets/color-wheel.png"
local characters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local alphabet = {}
local cache = setmetatable({}, {__mode = "k"})
local encoded = [[iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAMAAAD04JH5AAADAFBMVEUdIf+ln//nl+f/X1//nyD/Yhr/WqLYG/b/nqMd2/7/Hhyn0//b2/P/11f/p19XX/9fm//mW+f/GJ//HF+WHf9Z4v/93hqvaP//0ppaDf8QV/8an///Dg75APv5+wD/bQD/AG0A/24Abv8YFf8Arv8A/64A+vob/xX/pwCq/wCqAP//AKfzAOzz7AD/EhIQEP9gAP9g/wAQ/xAA7e0IFP8A/1sI/xQAW///ZQD/AGX56wD5AOv/FRUA6upcAP+lAP8Anf8A/52l/wBc/wAAX///pAD/mgD/AKT/AJoA/1+sAP+s/wBXAP8B/7Ef/wxX/wD/aAAAmf//AGhY/wEA/5mQ/wEB/18AAADz+/MP/Pb0/G/0/E+v/PTP/PT0/K/0/M9Q/PQv/PRw/PT0/A/0/C/0/I+Q/PQv/69v/89P/88v/09v/0+v/y+P/2/3p/av/69P/y9Q/4+v/8/P/08w/29v/y/P/69v/2/P/2+P/0+v/1D2d/f2V/dv/4/2N/fP/y/3t/aP/68v/88Q/3BP/6+v/4+v/3D31/dv/xBP/0+P/8+P/48v/45v/68v/y/P/8/2F/f2x/f3R/eP/zD3Z/ZP/2/3h/YQ/6/35/b2l/f3J/b3CPfP/xDQ/48Q/9AQ/zAQ/xBP/xCP/xGv/xAv/xEQ/08R/48Pd/8A/wEvh/9wx///d8//RzD/h0//h3D/V27/N8//V89Pt///d47/xy//N07/t48vt///Z6+vJ///V4+Pd/+wSP//x6//ty//568vV/9vd//OV//PZ//Pt/9vV/9vF/8vpv//p29Px///N6//Z1AAAP9Pl///x2//Fy7/JxD/l6//J85vl/9vp///J29v1///1zD/JzAvZ///1xD/F9D/F6//F4//F2//F08wd///l47/x89uR/8Rlv8Qp/9vN/8vyP+PF/+PR/8vR/+PV/+PZ/9vJ///54//52+Pl/8wF/+Pp/9PJ/9PN/+P1/+P5///hxD/p0//N4//Zy//t8//186vF/9PZ/+vN/9FOApPAAABAHRSTlP9/////v3//f/9/P/////////9/f3//P///P39CQsLCQkGBhIODgwSCAkJCJyco5sPD5ujWp1anZ2dWlpSUqKinp6ioleeV55XV1RUVNTWVFlZWcpZ1dkA//3////////////9//////////////////////////////////////////3//////f///////////////////v////z+//3+/f79/v7+/v0D//////////////////////////////////////////////8C/////f////////////7////////////+/v///////////////////////f//////////VuiXBAAADRhJREFUeNq923l0VOUZBvCbTDammYxJdIqSfYUiIktdQBT3utelvZXU0DakCzSIC9gWkVpKxdoiUhZliyjCWPYiNAWBQkUpxLAoBSGIKNLWKmjBhrX0W9732+4ydySnzzmSHP7w+d3nuzMhyYxlJ5nm8vKL4dOLab5CA39BPitM9v9nJVV+cXkzb7711iuvvPJ8mnNprrrqqptv5o7CJBHBAc3N5az8Vmg+X/ZjCKOQL1HY7oBmeunl5d3PN6IBzs0kubCQLhGYYAWuJ+2W5d8PBG4oLGw3AKvvbbFg8+s8/4CcPn1aAUzPzOxbGJBgBavvbmn9rxv9FMCSCZk+ffqFwQhWgPreWO8JOG0COKFvAEICgHr11mefJdWPK5wFgFx+s1KvAj6hwTvvTzQaYML06YLgP4Llf/m91XoAHDnyySfOfho5wIQJgtDXfwTL7/LLuzv6jxwR/T6ACSxyhK6FyQPUy0fAEZ6A/ZLgN4Ll2S8vH/otS+k/ePAgAs7wKIBp0wzChV3trskByu1yy9IAFvYfoeXO/jNnlP5pksAFmYVeAsujv7elAdiftP3o0YMH3QGZOkAjZNJjKAwMaC4z+i3sP3pUALwHeGzaNJ1AACR93W9Fy/X27+7Sbx3l4f0f/BPyKiRX9NPohD38S5RdUhgEQK7ftd8S/R+QmP2v5tIIgCBwAApcNrBc+i+9wGeAD3gcA2Aee0wXTKP9e7w3sBz/5Cu79AKIExCNevRLwMSJEw3Cnj1CcGNXxwYmgF6/zEckEhCNSsC/eL4MWb9+veg3CdtRkJeXeaPj0WiZj7/rjH4e0h+NImDDhg3OfhYECALt346CPJKvmQLLu/8jLaJ/g+x3ANY/OtEh2L4dCK15XFDiDWhuLpP9f4Yo9dHoBh7PfhqdsGQ7Clq5oGtJiRegucylnyWqA2j5xyQI+AuJBAgCB6CgtRUF2o1oaQcgb8B33OpxgI951H6WR0UEYckSEOS1ouBG7RAs9QFw3TwJwKj9DBCNfuwFmDRpkiFYsgQFHNDquA0koKysbN48R/877/yXRgDonz79JiEXBaS3VR6CchtY6jPAPB5nP090A2ew+lWrEMCfAARAEGh/LgryVIF6CJZ6AJj3RNR+nIGWrzL7SUaOnGQSclGwKQ8Ee/cazwaWOIAKl/73oFPtj65a5QoYSaMLluaCYNMmEOzlAOUQLHkAnZwA5f5bt24dfFzlNYCDsBQFKoAJLrcNQFlzWSfMyxCzHwIDpEBSISNFhGDpUhBs2oSCvSgoKSjRABV2/wNG/8svn4NR+9ep7bI/dcqUKQZh6VIUZOiCvLx8MkFXFVBh33nAHED2QwQgJcUJmMKiCXJRkJEhBXyC/Pz8u+AQLLgF+x+AeAO4QqvXBlAJtD8XBBkqgAlIf/7lJQqgzK44IACYNyE6ICXFFfDcc1NMQi4KMlBwHADvvksFJXwCAPT/0Kv/zTffgvj2PycJHDA/FwQZGSA4fhwm4IDLJYAM8KE34C2ZTz/9lNbCBxMgDbR/PgoQcPw4F5B+nKBAAO78EPIG5pxzXPshHv2KYD4KMjDHQbADAXcJQFVFJxMgD/1tHq3fBAwdOtQgzEdAU4YmQACfAAAVtgC84QC8LfJvFhWg9A+VBgZIRUFTkzHBjh075BmUAKB/J68BzH6eFFcAEmh/KgiamgzBDgC8y27DAgYgJwD5I+YPGGHw6H+NZOhQhyAVBQhYqQKoYB+egcVOwACo/frjX9anpLwG+TmNRkhFQEYTCFbCBPn5HLBvH54BBfTvkBCQ4ozWLwnYTwWkkwNWruQT5EvAPjgDAqjo1MHjBPz6U4x+QRCAVAQ0rVQATLCPA/LJl0Sryq7oAPk75K+Y32O+ROIKyM5+5hlTIL4+sNlVQAgA+QAIF9gFVoXdzwug9SuB/myaZ3hUAfZnZQGAHQERhACQLwBXMEAvoz8hgCU7WwUgQR2AAzLYPWgAuCAcvogCqnolOoEg/UKg9MMEAFgZCnFBPgDCBFBQYMlbAHMe5G+YzyGO+uzsJ0h0AvZvQ8CyDC5YDIDlANhCAGH6KKhKBPjcAcjWANJA+k+eVAFEsAwAiwGwHABbBKBfUIDHAApBAWzbxidY5g+4wgVwXkJAtgsABCdPcsE2E7B4MRcsX84FW7YwAQX0utcDAPkPxq3/WRJF8L4KYIJlXBAyALsAcFESAJcBnoUIAQOcpI8AHRAyALvOBuCoRwLpf59PkGUAQgZglwqo6tBegCfeDwjYJQHhAqvqXsh3Id+BfA/yfci3IfdBvkXyLPsDBQjIMgAhd0C4HQA8ADgFgCwA7AdACAAhAIS/GMC7HwSnTnFBFs+2/fv3M0AIACEAhAEQbmfAKQBAf9Z+AIQAAB9JPweE/0+ARVC8GT4uCHPB1nYFUEE2CFbrgkUg2AyCBSDYujXcfjchFZCHJROsXq0LFoFgMwgWgGArCNoTwASrDcEiEGwGwQIuUAEdviBAEwxUAVSwAgQ5ikABhLeCoIA+FbcHAAUdfQBUkK4L+NeC5ABScJ+s54DsUx07gmAFCHIMQbom2JoMQJ/gaZqBA7EeBBTABCtWgCDHEKTrAgrod+8sll9AfoT5IeTXkAcxT4sMVEIBa1UAFWzM4YKFKEjXBVcoAIfAE/CgK4AI1q5FQUcTAIITJ7ggPZ0LKKBqVkBAogkGIqDjavIfF2wEgReA/qO0MhEg8ARr1+IEAFixcSMIFoLgBAjSQUAAlVW9ZgW8CRTBg05AbW0tAlgQwAQLQXACBOlcQL8xqbRNgPcEfoJaAKiCnBwVsJA+CHUB/das0u4X+AwAcD/NiBEqoJZHE1BAjj6BDkhn35xWed8EuuBxmvtlRtBQQa0SbYIcAEhBujEB/fbcrqy8bdZUlh9gfgn5LeZxEQMwYkRtrQE4dAgBLTnGBGnphqCgmD4K7KsBMNUE+ApGuAsOCUALAxDBsWMgQAD2X8Z+RFNpV05NCAgsOHQIBS0tLS0IAEEaCBBQbBezH9NV3jbV4wzcJhAEF0B9fb0QtKDgGALS0kAgAPznhOQMkprAW1CvACIRBAgBAtQT4ADHGXgLnmIZ6wao5+GCCAeICY7xfk1AT4D/sFqcgXMCFIwaNeopmbEkuqBehgIikYhjgjRTUIw/LS+173GZ4AGeUTI6gGTmTFo/c2a9FtJ/+HDEMUGaCfi6LQHkDOby/AbzwAOBBDyG4DAHUEEkAgLsT2uTJ4AAIrjaG6AKRgUBDDh8WAgiHJCjAtrwFiy2JaBy7tykBGO9BQMGKIIICNT+NuUWxF/blZZe7QC4Cx5pcJ1gplLvBlijApjgsuJi5feGlfY9fhNwwSM8DQ3eEwyAOARr1qiANnYLqgD6ZOQzweTJj8g0NFDCWJcJBshogAjpNyZou8zurP3uuDRe6pjg4Ycny+gAElMwQIvWH1mzxhS0FRcU67++L7W/OncM5GERH8GvID/BGAKl/5VXHAB4CKiA0soxToAqmGxMYAq0/hqt/xXHBJ2LTQCZ4KaAgobEE9TU1Kj9hqAt7Qa8A9QXsZBDSCB4ckgwQQ0L9O/cKQRiguvFAWiA0tIxnoIneYYMSQyoqVEBO3dygdqfJg9AeyGTeghSMHjwkzJDhlBCg4+gRgb7YQLZf4MygPZSrmr1EAbL6AASL0CNFtIfiwmB+wHogHhp6TfHvAQZPNiNwAE/JTEFD9HoghgNAmLyADoXeb2cLx4vfeklX8EQKSD5GeQhjNY/SACIgHzmcgM4XtBYbd/kIRjsBvATDCKRE8QEQLsBnC/p1AQKYfz4YYEmeEjt5wLSv3t3DAXKM4D7i1rJs4EhGA8ZNiz4BIMGSUCM9HNBWlrserPfAYhXlwpBY2PjeJlhwyjBA6AJBsnQ3t0IiMWu129A1xc2x+kGjSI6gCTRBIO0xFTB7m52cVHil3YTQc/GRhcCBwwfPtx7gtEkHgLW77h+1xe3x+PugmFCQBGOCUZDtP46OYHr9bu/vJ9scEmjk6ABhv8O8mPMaKegjkQI+rhdv9cbHKoVwfMkc/QzcBWMNgV1PAwQi/Wxi5J5i0e1XX0772aZM2dOshPU1SmAWKzI8fhL8CaXuB3v+bwKoAT/CVRBnZJYrK5bZ69+77f5xG37EkMwJ+gEdUb62B77+77RKa6OwAGzZ89OPMEMEq2+W5H77Zf4rV7KCHOEgBq8ATMgAS8/0ZvdlBEUwOzZ48aNcwpeJJnhAJDLLyo6i7f7kRGqe7oBWF6AvIiZYQhIve/lB3jDY5yeQ0/9DIIKutH1i876LZ9xvoIv4AUTgFdfZLfHm14Z4ZLbg09QNyPWJ1h90Lf9MkJ1z9ux33+CWLeiLgHrg7/xmRKo4W7fCUS73aXIbu+3fsfj1fRDjzuuvVb2j9Ou/5prbmG9XQLXJ/nm93iP6jhD9LiDMK69GwXfuIZU39KFXrldlEx7sgD+j8bqHvBpD5ouNPAXXZIsp/kfMLis3JEVz6YAAAAASUVORK5CYII=]]

for index = 1, #characters do
    local character = characters:sub(index, index)
    alphabet[character] = index - 1
end

local function decode(value)
    local bytes = {}
    local accumulator = 0
    local bits = 0
    for index = 1, #value do
        local character = value:sub(index, index)
        if character == "=" then
            break
        end
        local numeric = alphabet[character]
        if numeric == nil then
            return nil, "embedded color wheel is invalid"
        end
        accumulator = accumulator * 64 + numeric
        bits += 6
        while bits >= 8 do
            bits -= 8
            bytes[#bytes + 1] = string.char(math.floor(accumulator / 2 ^ bits) % 256)
        end
        accumulator %= 2 ^ bits
    end
    return table.concat(bytes)
end

local function result(adapter, ok, value)
    if ok then cache[adapter] = {ok, value} end
    return ok, value
end

local function folder(adapter, target)
    local ok, detail = adapter:Call("makefolder", target)
    if ok then
        return true
    end
    local checked, exists = adapter:Call("isfolder", target)
    if checked and exists == true then
        return true
    end
    return false, detail
end

function ColorWheel.Asset(adapter)
    if type(adapter) ~= "table" or type(adapter.Call) ~= "function" or type(adapter.Asset) ~= "function" then
        return false, "local color wheel asset adapter unavailable"
    end
    local prior = cache[adapter]
    if prior then
        return prior[1], prior[2]
    end
    if type(adapter.Has) == "function" and not adapter:Has("getcustomasset") then
        return result(adapter, false, "local color wheel asset unavailable")
    end
    local png, detail = decode(encoded)
    if not png then
        return result(adapter, false, detail)
    end
    local made, reason = folder(adapter, "Poncho")
    if not made then
        return result(adapter, false, "local color wheel folder unavailable: " .. tostring(reason))
    end
    made, reason = folder(adapter, "Poncho/assets")
    if not made then
        return result(adapter, false, "local color wheel folder unavailable: " .. tostring(reason))
    end
    local written, writeDetail = adapter:Call("writefile", path, png)
    if not written then
        return result(adapter, false, "local color wheel write unavailable: " .. tostring(writeDetail))
    end
    local registered, asset = adapter:Asset(path)
    if not registered then
        return result(adapter, false, "local color wheel asset unavailable: " .. tostring(asset))
    end
    return result(adapter, true, asset)
end

return ColorWheel
end
__factories['Config'] = function(require)
local RuntimeAdapter = require("RuntimeAdapter")

local Config = {}
Config.__index = Config

local MAX_PROFILE_LENGTH = 48
local MAX_NAMESPACE_LENGTH = 48
local MAX_FOLDER_COMPONENT_LENGTH = 64
local MAX_DEPTH = 32
local MAX_NODES = 4096
local MAX_BYTES = 262144

local ReservedNames = {
    aux = true,
    ["clock$"] = true,
    com1 = true,
    com2 = true,
    com3 = true,
    com4 = true,
    com5 = true,
    com6 = true,
    com7 = true,
    com8 = true,
    com9 = true,
    con = true,
    lpt1 = true,
    lpt2 = true,
    lpt3 = true,
    lpt4 = true,
    lpt5 = true,
    lpt6 = true,
    lpt7 = true,
    lpt8 = true,
    lpt9 = true,
    nul = true,
    prn = true,
}

local function clone(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local result = {}
    seen[value] = result
    for key, item in pairs(value) do
        result[clone(key, seen)] = clone(item, seen)
    end
    return result
end

local function validateSegment(value, maximum)
    if type(value) ~= "string" or #value < 1 or #value > maximum then
        return nil
    end
    if not value:match("^[%w_-]+$") then
        return nil
    end
    if ReservedNames[string.lower(value)] then
        return nil
    end
    return value
end

local function validateFolder(value)
    if type(value) ~= "string" or #value < 1 then
        return nil
    end
    if value:find("\0", 1, true) then
        return nil
    end
    local first = value:sub(1, 1)
    local last = value:sub(-1)
    if first == "/" or first == "\\" or last == "/" or last == "\\" then
        return nil
    end
    if value:find("//", 1, true) or value:find("\\\\", 1, true) or value:find("/\\", 1, true) or value:find("\\/", 1, true) then
        return nil
    end
    local count = 0
    for component in value:gmatch("[^/\\]+") do
        if not validateSegment(component, MAX_FOLDER_COMPONENT_LENGTH) then
            return nil
        end
        count = count + 1
    end
    if count < 1 then
        return nil
    end
    return value
end

local function createFolders(apis, root, folder)
    if type(apis.makefolder) ~= "function" then
        return
    end
    local current = ""
    for component in root:gmatch("[^/\\]+") do
        if current == "" then
            current = component
        else
            current = current .. "/" .. component
        end
        pcall(apis.makefolder, current)
    end
    pcall(apis.makefolder, folder)
end

local function getHttpService()
    local ok, service = pcall(function()
        return game:GetService("HttpService")
    end)
    if ok then
        return service
    end
    return nil
end

local function finiteNumber(value)
    return value == value and value ~= math.huge and value ~= -math.huge
end

local function validateJsonValue(value, state, depth)
    state = state or {Bytes = 0, Nodes = 0, Stack = {}}
    depth = depth or 0
    if depth > MAX_DEPTH then
        return false, "config is too deep"
    end
    local kind = type(value)
    if kind == "boolean" then
        return true
    end
    if kind == "number" then
        if not finiteNumber(value) then
            return false, "config contains an invalid number"
        end
        return true
    end
    if kind == "string" then
        state.Bytes = state.Bytes + #value
        if state.Bytes > MAX_BYTES then
            return false, "config exceeds size limit"
        end
        return true
    end
    if kind ~= "table" then
        return false, "config contains an unsupported value"
    end
    if state.Stack[value] then
        return false, "config contains a cycle"
    end
    state.Nodes = state.Nodes + 1
    if state.Nodes > MAX_NODES then
        return false, "config has too many entries"
    end
    state.Stack[value] = true
    local style = nil
    local count = 0
    local maximum = 0
    for key, item in pairs(value) do
        count = count + 1
        local keyKind = type(key)
        if keyKind == "string" then
            if style == "array" then
                state.Stack[value] = nil
                return false, "config mixes table key types"
            end
            style = "object"
            state.Bytes = state.Bytes + #key
            if state.Bytes > MAX_BYTES then
                state.Stack[value] = nil
                return false, "config exceeds size limit"
            end
        elseif keyKind == "number" and finiteNumber(key) and key > 0 and math.floor(key) == key then
            if style == "object" then
                state.Stack[value] = nil
                return false, "config mixes table key types"
            end
            style = "array"
            if key > maximum then
                maximum = key
            end
        else
            state.Stack[value] = nil
            return false, "config has an invalid table key"
        end
        local valid, detail = validateJsonValue(item, state, depth + 1)
        if not valid then
            state.Stack[value] = nil
            return false, detail
        end
    end
    state.Stack[value] = nil
    if style == "array" and maximum ~= count then
        return false, "config has a sparse array"
    end
    return true
end

local function validateConfigTable(values, label)
    if type(values) ~= "table" then
        return false, label .. " must be a table"
    end
    return validateJsonValue(values)
end

local function readRaw(self, path)
    if type(self.APIs.readfile) ~= "function" then
        return nil, false
    end
    local ok, value = pcall(self.APIs.readfile, path)
    if not ok or type(value) ~= "string" then
        return nil, false
    end
    return value, true
end

local function clearError(self)
    self.LastError = nil
end

local function fail(self, detail)
    self.LastError = detail
    return false, detail
end

local function fileExists(self, path)
    if self:IsFile(path) then
        return true
    end
    local _, readable = readRaw(self, path)
    return readable
end

function Config.new(options)
    if options == nil then
        options = {}
    end
    if type(options) ~= "table" then
        return setmetatable({
            Root = nil,
            Folder = nil,
            Profile = nil,
            AutoloadFile = nil,
            Values = {},
            Metadata = {},
            LastError = "invalid config options",
            LastMigration = nil,
            Valid = false,
        }, Config)
    end
    local placeId = 0
    pcall(function()
        placeId = game.PlaceId
    end)
    local rootValue = options.Folder
    if rootValue == nil then
        rootValue = "Poncho"
    end
    local namespaceValue = options.Namespace
    if namespaceValue == nil then
        namespaceValue = tostring(placeId)
    end
    local profileValue = options.Profile
    if profileValue == nil then
        profileValue = "default"
    end
    local root = validateFolder(rootValue)
    local namespace = validateSegment(namespaceValue, MAX_NAMESPACE_LENGTH)
    local profile = validateSegment(profileValue, MAX_PROFILE_LENGTH)
    local detail = nil
    if not root then
        detail = "invalid config folder"
    elseif not namespace then
        detail = "invalid config namespace"
    elseif not profile then
        detail = "invalid profile name"
    end
    local valid = detail == nil
    local folder = valid and (root .. "/" .. namespace) or nil
    local self = setmetatable({
        Root = root,
        Folder = folder,
        Profile = profile,
        AutoloadFile = folder and (folder .. "/autoload.txt") or nil,
        Values = {},
        Metadata = {},
        LastError = detail,
        LastMigration = nil,
        Valid = valid,
        Adapter = options.Adapter or RuntimeAdapter.new(),
    }, Config)
    self.APIs = self.Adapter.Functions
    if valid then
        createFolders(self.APIs, root, folder)
    end
    return self
end

function Config:NormalizeProfile(profile)
    local value = profile
    if value == nil then
        value = self.Profile
    end
    return validateSegment(value, MAX_PROFILE_LENGTH)
end

function Config:Path(profile)
    if not self.Valid or type(self.Folder) ~= "string" then
        if not self.LastError then
            self.LastError = "invalid config location"
        end
        return nil
    end
    local safe = self:NormalizeProfile(profile)
    if not safe then
        self.LastError = "invalid profile name"
        return nil
    end
    clearError(self)
    return self.Folder .. "/" .. safe .. ".json"
end

function Config:IsFile(path)
    if type(path) ~= "string" or type(self.APIs.isfile) ~= "function" then
        return false
    end
    local ok, result = pcall(self.APIs.isfile, path)
    return ok and result == true
end

function Config:Validate(values)
    local valid, detail = validateConfigTable(values, "config values")
    if not valid then
        self.LastError = detail
        return false, detail
    end
    clearError(self)
    return true
end

function Config:Encode(value)
    local valid, detail = validateJsonValue(value)
    if not valid then
        self.LastError = detail
        return nil
    end
    local service = getHttpService()
    if not service then
        self.LastError = "JSON service unavailable"
        return nil
    end
    local ok, encoded = pcall(function()
        return service:JSONEncode(value)
    end)
    if not ok or type(encoded) ~= "string" then
        self.LastError = "JSON encode failed"
        return nil
    end
    if #encoded > MAX_BYTES then
        self.LastError = "config exceeds size limit"
        return nil
    end
    clearError(self)
    return encoded
end

function Config:Decode(value)
    if type(value) ~= "string" or #value > MAX_BYTES then
        self.LastError = type(value) == "string" and "config exceeds size limit" or "invalid JSON"
        return nil
    end
    local service = getHttpService()
    if not service then
        self.LastError = "JSON service unavailable"
        return nil
    end
    local ok, decoded = pcall(function()
        return service:JSONDecode(value)
    end)
    if not ok or decoded == nil then
        self.LastError = "invalid JSON"
        return nil
    end
    local valid, detail = validateJsonValue(decoded)
    if not valid then
        self.LastError = detail
        return nil
    end
    clearError(self)
    return decoded
end

function Config:SetMetadata(metadata)
    local valid, detail = validateConfigTable(metadata, "metadata")
    if not valid then
        return fail(self, detail)
    end
    self.Metadata = clone(metadata)
    clearError(self)
    return true
end

function Config:GetMetadata()
    return clone(self.Metadata or {})
end

function Config:_DecodeEnvelope(raw)
    local decoded = self:Decode(raw)
    if type(decoded) ~= "table" then
        return nil, nil, nil, self.LastError or "invalid config"
    end
    local version = decoded.SchemaVersion
    if type(version) == "number" and finiteNumber(version) and math.floor(version) == version and version > 2 then
        return nil, nil, nil, "unsupported schema version"
    end
    if version == nil or (decoded.Values == nil and decoded.Metadata == nil) then
        local valid, detail = validateConfigTable(decoded, "config values")
        if not valid then
            return nil, nil, nil, detail
        end
        return decoded, {}, "legacy->2"
    end
    if type(version) ~= "number" or not finiteNumber(version) or math.floor(version) ~= version then
        return nil, nil, nil, "invalid schema version"
    end
    if version > 2 then
        return nil, nil, nil, "unsupported schema version"
    end
    if version < 1 then
        return nil, nil, nil, "invalid schema version"
    end
    if type(decoded.Values) ~= "table" then
        return nil, nil, nil, "invalid config envelope"
    end
    local validValues, valueDetail = validateConfigTable(decoded.Values, "config values")
    if not validValues then
        return nil, nil, nil, valueDetail
    end
    if version == 1 then
        local metadata = decoded.Metadata
        if metadata == nil then
            metadata = {}
        end
        local validMetadata, metadataDetail = validateConfigTable(metadata, "metadata")
        if not validMetadata then
            return nil, nil, nil, metadataDetail
        end
        return decoded.Values, metadata, "1->2"
    end
    if type(decoded.Metadata) ~= "table" then
        return nil, nil, nil, "invalid config envelope"
    end
    local validMetadata, metadataDetail = validateConfigTable(decoded.Metadata, "metadata")
    if not validMetadata then
        return nil, nil, nil, metadataDetail
    end
    return decoded.Values, decoded.Metadata, nil
end

function Config:_WriteVerified(path, payload, detail)
    if type(self.APIs.writefile) ~= "function" or type(self.APIs.readfile) ~= "function" then
        return fail(self, "file APIs unavailable")
    end
    local called, returned = pcall(self.APIs.writefile, path, payload)
    if not called or returned == false then return fail(self, detail) end
    local raw, readable = readRaw(self, path)
    if not readable or raw ~= payload then
        return fail(self, detail)
    end
    clearError(self)
    return true
end

function Config:Save(values, profile)
    if values == nil then
        values = self.Values
    end
    local metadata = self.Metadata or {}
    local validValues, valueDetail = validateConfigTable(values, "config values")
    if not validValues then
        return fail(self, valueDetail)
    end
    local validMetadata, metadataDetail = validateConfigTable(metadata, "metadata")
    if not validMetadata then
        return fail(self, metadataDetail)
    end
    local valueSnapshot = clone(values)
    local metadataSnapshot = clone(metadata)
    local target = self:NormalizeProfile(profile)
    if not target then
        return fail(self, "invalid profile name")
    end
    local path = self:Path(target)
    if not path then
        return false, self.LastError
    end
    local payload = self:Encode({
        SchemaVersion = 2,
        Values = valueSnapshot,
        Metadata = metadataSnapshot,
    })
    if not payload then
        return false, self.LastError
    end
    self.SaveLocks = self.SaveLocks or {}
    local lock = string.lower(target)
    if self.SaveLocks[lock] then
        return fail(self, "save already in progress")
    end
    self.SaveLocks[lock] = true
    local written, detail = self:_WriteVerified(path, payload, "config write not verified")
    self.SaveLocks[lock] = nil
    if not written then
        return false, detail
    end
    self.Profile = target
    self.Values = clone(valueSnapshot)
    self.Metadata = clone(metadataSnapshot)
    self.LastMigration = nil
    clearError(self)
    return true, path
end

function Config:Load(profile)
    self.LastMigration = nil
    local target = self:NormalizeProfile(profile)
    if not target then
        self.LastError = "invalid profile name"
        return {}, false, nil
    end
    local path = self:Path(target)
    if not path then
        return {}, false, nil
    end
    local raw, readable = readRaw(self, path)
    if not readable then
        self.LastError = "config not found"
        return {}, false, path
    end
    if #raw > MAX_BYTES then
        self.LastError = "config exceeds size limit"
        return {}, false, path
    end
    local values, metadata, migration, detail = self:_DecodeEnvelope(raw)
    if not values then
        self.LastError = detail or "invalid config"
        return {}, false, path
    end
    self.Profile = target
    self.Values = clone(values)
    self.Metadata = clone(metadata)
    self.LastMigration = migration
    clearError(self)
    return clone(values), true, path
end

function Config:Reset(profile, destructive)
    if profile ~= nil then
        if destructive == true then
            return self:Delete(profile)
        end
        return fail(self, "reset is non-destructive")
    end
    self.Values = {}
    self.Metadata = {}
    clearError(self)
    return true
end

function Config:Delete(profile)
    if profile == nil then
        return fail(self, "profile required")
    end
    local target = self:NormalizeProfile(profile)
    if not target then
        return fail(self, "invalid profile name")
    end
    local path = self:Path(target)
    if not path then
        return false, self.LastError
    end
    if type(self.APIs.delfile) ~= "function" then
        return fail(self, "file APIs unavailable")
    end
    if not fileExists(self, path) then
        return fail(self, "config not found")
    end
    pcall(self.APIs.delfile, path)
    if fileExists(self, path) then
        return fail(self, "config delete not verified")
    end
    clearError(self)
    return true
end

function Config:List()
    if not self.Valid or type(self.Folder) ~= "string" then
        if not self.LastError then
            self.LastError = "invalid config location"
        end
        return {}
    end
    if type(self.APIs.listfiles) ~= "function" then
        self.LastError = "file APIs unavailable"
        return {}
    end
    local ok, files = pcall(self.APIs.listfiles, self.Folder)
    if not ok or type(files) ~= "table" then
        self.LastError = "config list failed"
        return {}
    end
    local unique = {}
    local folder = string.lower(self.Folder:gsub("\\", "/"))
    local prefix = folder .. "/"
    local absoluteMarker = "/" .. prefix
    for _, path in ipairs(files) do
        if type(path) == "string" then
            local normalized = path:gsub("\\", "/")
            local lowered = string.lower(normalized)
            local relative = nil
            if lowered:sub(1, #prefix) == prefix then
                relative = normalized:sub(#prefix + 1)
            elseif not normalized:find("/", 1, true) then
                relative = normalized
            else
                local markerStart = lowered:find(absoluteMarker, 1, true)
                if markerStart then
                    relative = normalized:sub(markerStart + #absoluteMarker)
                end
            end
            local name = relative and relative:match("^([^/]+)%.json$")
            if name and validateSegment(name, MAX_PROFILE_LENGTH) then
                local key = string.lower(name)
                if not unique[key] or name < unique[key] then
                    unique[key] = name
                end
            end
        end
    end
    local profiles = {}
    for _, name in pairs(unique) do
        profiles[#profiles + 1] = name
    end
    table.sort(profiles, function(left, right)
        local lowerLeft = string.lower(left)
        local lowerRight = string.lower(right)
        if lowerLeft == lowerRight then
            return left < right
        end
        return lowerLeft < lowerRight
    end)
    clearError(self)
    return profiles
end

function Config:SetAutoload(profile)
    if not self.Valid or type(self.AutoloadFile) ~= "string" then
        return fail(self, self.LastError or "invalid config location")
    end
    local target = self:NormalizeProfile(profile)
    if not target then
        return fail(self, "invalid profile name")
    end
    local path = self:Path(target)
    if not path or not fileExists(self, path) then return fail(self, "autoload profile not found") end
    local written, detail = self:_WriteVerified(self.AutoloadFile, target, "autoload write not verified")
    if not written then
        return false, detail
    end
    clearError(self)
    return true
end

function Config:GetAutoload()
    if not self.Valid or type(self.AutoloadFile) ~= "string" then
        if not self.LastError then
            self.LastError = "invalid config location"
        end
        return nil
    end
    if type(self.APIs.readfile) ~= "function" then
        self.LastError = "file APIs unavailable"
        return nil
    end
    local value, readable = readRaw(self, self.AutoloadFile)
    if not readable then
        if self:IsFile(self.AutoloadFile) then
            self.LastError = "autoload read failed"
        else
            clearError(self)
        end
        return nil
    end
    local profile = validateSegment(value, MAX_PROFILE_LENGTH)
    if not profile then
        self.LastError = "invalid autoload profile"
        return nil
    end
    clearError(self)
    return profile
end

function Config:ClearAutoload()
    if not self.Valid or type(self.AutoloadFile) ~= "string" then
        return fail(self, self.LastError or "invalid config location")
    end
    if type(self.APIs.delfile) ~= "function" then
        return fail(self, "file APIs unavailable")
    end
    if not fileExists(self, self.AutoloadFile) then
        clearError(self)
        return true
    end
    pcall(self.APIs.delfile, self.AutoloadFile)
    if fileExists(self, self.AutoloadFile) then
        return fail(self, "autoload delete not verified")
    end
    clearError(self)
    return true
end

function Config:DecodeValue(value)
    local decoded = self:Decode(value)
    if decoded == nil then
        return nil, self.LastError
    end
    if type(decoded) == "table" then
        return clone(decoded)
    end
    return decoded
end

function Config:PasteValue()
    if type(self.APIs.getclipboard) ~= "function" then
        self.LastError = "clipboard unavailable"
        return nil, self.LastError
    end
    local ok, value = pcall(self.APIs.getclipboard)
    if not ok then
        self.LastError = "clipboard read failed"
        return nil, self.LastError
    end
    return self:DecodeValue(value)
end

function Config:CopyClipboard(values)
    if type(self.APIs.setclipboard) ~= "function" then
        return fail(self, "clipboard unavailable")
    end
    if values == nil then
        values = self.Values
    end
    local valid, detail = validateConfigTable(values, "config values")
    if not valid then
        return fail(self, detail)
    end
    local encoded = self:Encode(values)
    if not encoded then
        return false, self.LastError
    end
    local ok, returned = pcall(self.APIs.setclipboard, encoded)
    if not ok or returned == false then
        return fail(self, "clipboard write failed")
    end
    clearError(self)
    return true
end

function Config:PasteClipboard()
    local decoded, detail = self:PasteValue()
    if decoded == nil then
        return nil, detail
    end
    local valid, validationDetail = validateConfigTable(decoded, "clipboard config")
    if not valid then
        self.LastError = validationDetail
        return nil, validationDetail
    end
    clearError(self)
    return clone(decoded)
end

function Config:Duplicate(source, destination)
    self.LastMigration = nil
    if source == nil or destination == nil then
        return fail(self, "source and destination profiles are required")
    end
    local sourceProfile = self:NormalizeProfile(source)
    local destinationProfile = self:NormalizeProfile(destination)
    if not sourceProfile or not destinationProfile then
        return fail(self, "invalid profile name")
    end
    if string.lower(sourceProfile) == string.lower(destinationProfile) then
        return fail(self, "source and destination profiles must differ")
    end
    local sourcePath = self:Path(sourceProfile)
    local destinationPath = self:Path(destinationProfile)
    if not sourcePath or not destinationPath then
        return false, self.LastError
    end
    if fileExists(self, destinationPath) then
        return fail(self, "destination profile already exists")
    end
    local raw, readable = readRaw(self, sourcePath)
    if not readable then
        return fail(self, "config not found")
    end
    if #raw > MAX_BYTES then
        return fail(self, "config exceeds size limit")
    end
    local values, metadata, migration, detail = self:_DecodeEnvelope(raw)
    if not values then
        return fail(self, detail or "invalid config")
    end
    local payload = self:Encode({
        SchemaVersion = 2,
        Values = values,
        Metadata = metadata,
    })
    if not payload then
        return false, self.LastError
    end
    local written, writeDetail = self:_WriteVerified(destinationPath, payload, "config write not verified")
    if not written then
        return false, writeDetail
    end
    self.LastMigration = migration
    clearError(self)
    return true, destinationPath
end

return Config
end
__factories['ContextMenu'] = function(require)
local Util = require("Util")
local Ownership = require("Ownership")

local ContextMenu = {}
ContextMenu.__index = ContextMenu

function ContextMenu.new(library)
    return setmetatable({Library = library, Actions = {}, Attachments = {}, Root = nil, Record = nil, LastWidget = nil, LastOpen = 0}, ContextMenu)
end

function ContextMenu:Register(name, callback, options)
    assert(type(name) == "string" and type(callback) == "function", "invalid context action")
    options = options or {}
    assert(options.AppliesTo == nil or type(options.AppliesTo) == "function", "invalid applicability predicate")
    local context = self
    local action = {Callback = callback, AppliesTo = options.AppliesTo}
    self.Actions[name] = action
    local handle = {Destroyed = false}
    function handle:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true
        if context.Actions[name] == action then context.Actions[name] = nil; context:_close() end
    end
    handle.Disconnect = handle.Destroy
    return handle
end

function ContextMenu:_close()
    if self.Record then self.Record:Close(true) end
    self.Record = nil
    self.Root = nil
end

function ContextMenu:EditValue(widget)
    local library = self.Library
    return library.Popup:Open(widget, widget.Root, Vector2.new(300, 180), function(content, scope, record)
        local title = library.Layout:Text(content, "Edit JSON value", {Role = "TextStrong", Weight = Enum.FontWeight.SemiBold})
        title.Size = UDim2.new(1, 0, 0, 24)
        local value = widget.Serialize and widget:Serialize() or widget:Get()
        local input = library.Layout:Text(content, library.Config:Encode(value) or "", {Class = "TextBox", Name = "Value", Role = "TextStrong", Wrap = true})
        input.MultiLine = true; input.TextYAlignment = Enum.TextYAlignment.Top
        input.Position = UDim2.fromOffset(0, 32); input.Size = UDim2.new(1, 0, 0, 68)
        local detail = library.Layout:Text(content, "", {Role = "Error", Size = 11})
        detail.Position = UDim2.fromOffset(0, 104); detail.Size = UDim2.new(1, 0, 0, 20)
        local apply = library.Layout:Button(content, "Apply", scope)
        apply.Position = UDim2.fromOffset(0, 132); apply.Size = UDim2.new(1, 0, 0, 28)
        scope:Give(apply.Activated:Connect(function()
            local decoded, errorText = library.Config:DecodeValue(input.Text)
            if errorText then detail.Text = tostring(errorText); return end
            local called, ok, reason = pcall(widget.Set, widget, decoded)
            if called and ok ~= false then record:Close(true) else detail.Text = tostring(called and reason or ok) end
        end))
        input:CaptureFocus()
    end, {Name = "ValueEditor"})
end

function ContextMenu:Open(widget, point)
    local library = self.Library
    if widget.Destroyed or widget.Enabled == false then return nil end
    if type(library.CanInteract) == "function" then
        if library:CanInteract(widget.Root) == false then return nil end
        if point and Util.Contains(widget.Root, point) and library:CanInteract(widget.Root, point) == false then return nil end
    end
    local entries = {}
    local function action(label, callback, selected)
        entries[#entries + 1] = {Label = label, Callback = callback, Selected = selected}
    end
    if widget.SetKeybind then
        action(widget.Capturing and "Waiting for input..." or "Bind: " .. library.Input:Label(widget:GetBinding()), function() widget:Capture() end)
        for _, mode in ipairs({"Toggle", "Hold", "Always", "Disabled"}) do
            action(mode, function() widget:SetMode(mode) end, widget:GetMode() == mode)
        end
        action("Clear binding", function() widget:Clear() end)
    end
    if widget.Set and widget.Default ~= nil and widget.Kind ~= "Button" then action("Reset to default", function() widget:Set(Util.Copy(widget.Default)) end) end
    if widget.Get and widget.Kind ~= "Button" then
        action("Copy value", function()
            if not library.Native:Has("setclipboard") then library:Notify({Text = "Clipboard is unavailable"}); return end
            local value = widget.Serialize and widget:Serialize() or widget:Get()
            local encoded = library.Config:Encode(value)
            if encoded then
                local ok, reason = library.Native:Copy(encoded)
                if not ok then library:Notify({Type = "Warning", Text = reason}) end
            end
        end)
        action(library.Native:Has("getclipboard") and "Paste value" or "Edit value...", function()
            if not library.Native:Has("getclipboard") then self:EditValue(widget); return end
            local value, detail = library.Config:PasteValue()
            if detail then library:Notify({Type = "Warning", Text = detail}); return end
            local ok, reason = widget:Set(value)
            if ok == false then library:Notify({Type = "Warning", Text = reason}) end
        end)
    end
    if widget.Flag and library.Native:Has("setclipboard") then action("Copy flag", function() library.Native:Copy(widget.Flag) end) end
    if widget.Section then action(widget.Pinned and "Unpin control" or "Pin control", function() widget.Pinned = not widget.Pinned; library:_UpdatePinned(widget) end) end
    local names = {}
    for name in pairs(self.Actions) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local registered = self.Actions[name]
        if registered then
            local applicable = true
            if registered.AppliesTo then
                local ok, result = pcall(registered.AppliesTo, widget)
                applicable = ok and result == true
                if not ok then library:_Error(result) end
            end
            if applicable and self.Actions[name] == registered then
                action(name, function()
                    if self.Actions[name] == registered then registered.Callback(widget) end
                end)
            end
        end
    end
    if #entries == 0 then return nil end
    if widget.Destroyed or widget.Enabled == false then return nil end
    if type(library.CanInteract) == "function" then
        if library:CanInteract(widget.Root) == false then return nil end
        if point and Util.Contains(widget.Root, point) and library:CanInteract(widget.Root, point) == false then return nil end
    end
    local record
    record = library.Popup:Open(widget, widget.Root, Vector2.new(240, math.min(450, #entries * 29 + 50)), function(content, scope, record)
        local title = library.Layout:Text(content, widget.Name or "Control", {Role = "TextStrong", Weight = Enum.FontWeight.SemiBold, Size = 13})
        title.Size = UDim2.new(1, 0, 0, 24)
        local list = Util.Create("ScrollingFrame", {Name = "Actions", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 1, -30), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2}, content)
        Util.Create("UIListLayout", {Padding = UDim.new(0, 3)}, list)
        for _, entry in ipairs(entries) do
            local button = library.Layout:Button(list, (entry.Selected and "•  " or "") .. entry.Label, scope, {Transparent = true, Align = Enum.TextXAlignment.Left, TextSize = 12})
            button.Size = UDim2.new(1, -3, 0, 26)
            if entry.Selected then button.BackgroundTransparency = 0 end
            scope:Give(button.Activated:Connect(function()
                record:Close(true)
                local ok, detail = xpcall(entry.Callback, debug.traceback)
                if not ok then library:_Error(detail) end
            end))
        end
    end, {Name = "ContextMenu", Position = Vector2.new(point.X, point.Y) - library.PopupLayer.AbsolutePosition, OnClose = function()
        if self.Record == record then
            self.Record = nil
            self.Root = nil
        end
    end})
    self.Record = record
    self.Root = record and record.Root
    return record
end

function ContextMenu:Attach(instance, widget)
    local scope = Ownership.new()
    local context = self
    local attachment = {Instance = instance, Scope = scope, Destroyed = false}
    self.Attachments[instance] = attachment
    local function open(point)
        local now = os.clock()
        if context.LastWidget == widget and now - context.LastOpen < 0.08 then return end
        context.LastWidget = widget; context.LastOpen = now
        context:Open(widget, point)
    end
    local function bind(child)
        if not child:IsA("GuiObject") then return end
        scope:Give(child.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton2 then open(input.Position) end
        end))
        if child:IsA("GuiButton") then
            scope:Give(child.MouseButton2Click:Connect(function()
                open(context.Library.Input.UserInputService:GetMouseLocation() + context.Library.Layer.AbsolutePosition)
            end))
        end
    end
    bind(instance)
    for _, child in ipairs(instance:GetDescendants()) do bind(child) end
    scope:Give(instance.DescendantAdded:Connect(bind))
    function attachment:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true
        context.Attachments[instance] = nil
        self.Scope:Destroy()
    end
    attachment.Disconnect = attachment.Destroy
    return attachment
end

function ContextMenu:Detach(instance)
    local attachment = self.Attachments[instance]
    if attachment then attachment:Destroy() end
end

function ContextMenu:Destroy()
    self:_close()
    for _, attachment in pairs(table.clone(self.Attachments)) do attachment:Destroy() end
    table.clear(self.Actions)
end

return ContextMenu
end
__factories['Core'] = function(require)
local Signal = require("Signal")
local Util = require("Util")
local Ownership = require("Ownership")
local Runtime = require("Runtime")
local Theme = require("Theme")
local Layout = require("Layout")
local Animation = require("Animation")
local Input = require("Input")
local Config = require("Config")
local Popup = require("Popup")
local ContextMenu = require("ContextMenu")
local Toast = require("Toast")
local Window = require("Window")
local Widgets = require("Widgets")
local RuntimeAdapter = require("RuntimeAdapter")

local Poncho = {}
Poncho.__index = Poncho
Poncho.Version = "2.1.0-rc.3"

local function serializedValue(widget)
    if type(widget.Serialize) == "function" then return widget:Serialize() end
    return widget:Get()
end

local function bindingMetadata(input, binding)
    local parsed = input:Parse(binding)
    if parsed == nil then return "None" end
    if type(parsed) ~= "table" then return parsed.Name end
    local modifiers = {}
    for index, modifier in ipairs(parsed.Modifiers or {}) do modifiers[index] = modifier.Name end
    return {Key = parsed.Key.Name, Modifiers = modifiers}
end

local function invoke(library, callback)
    if type(callback) ~= "function" then return end
    local ok, detail = xpcall(callback, debug.traceback)
    if not ok then library:_Error(detail) end
end

function Poncho.new(options)
    options = options or {}
    assert(type(options) == "table", "library options must be a table")
    local native = options.Adapter or RuntimeAdapter.new()
    if options.RequirePotassium then
        local supported, reason = native:Require("Potassium")
        assert(supported, reason)
    end
    local environment = native.Environment
    local sessionKey = options.SessionKey
    if sessionKey == nil then sessionKey = "__PONCHO" end
    assert(sessionKey == false or (type(sessionKey) == "string" and #sessionKey > 0 and #sessionKey <= 64), "invalid session key")
    local previous = sessionKey and environment[sessionKey]
    if previous and previous.Unload then
        previous:Unload()
    end
    local self = setmetatable({Name = options.Name or "Poncho", Windows = {}, Widgets = {}, WidgetSet = {}, FlagWidgets = {}, Loaded = {}, Pinned = {}, RegisteredWidgets = {}, SearchEntries = {}, SearchIndex = {}, Errors = {}, Unloading = false, Visible = true, Applying = false, AutoSave = options.AutoSave ~= false, AutoloadEnabled = true, Dirty = false, DirtyRevision = 0, Saving = false, ManualDisableAnimations = options.DisableAnimations == true, RainEnabled = options.Rain ~= false, RainOptions = Util.Copy(options.RainOptions or {}), RainDrops = {}, Depth = 10, Style = {Density = "Comfortable", CornerRadius = 14, BorderIntensity = 0.8, ControlBorders = false, Scale = 1}, Flags = {DisableAnimations = false, AnimationSpeed = 1, RespectReducedMotion = options.RespectReducedMotion ~= false}, LoadedWindows = {}, FloatingExtras = {}, Environment = environment}, Poncho)
    self.Owner = Ownership.new(nil, function(detail) self:_Error(detail) end)
    self.Scope = self.Owner
    self.Initializing = true
    self.Native = native
    self.Adapter = native
    self.SessionKey = sessionKey
    local ok, detail = xpcall(function()
        self.Runtime = self.Owner:Give(Runtime.new(nil, function(message) self:_Error(message) end))
        local guiService
        pcall(function() guiService = game:GetService("GuiService") end)
        self.GuiService = guiService
        self:_RefreshReducedMotion()
        if guiService then
            local connected, connection = pcall(function()
                return guiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
                    self:_RefreshReducedMotion()
                end)
            end)
            if connected and connection then self.Owner:Give(connection) end
        end
        self.Animation = self.Owner:Give(Animation.new(self.Flags, self.Runtime))
        self.Theme = self.Owner:Give(Theme.new(self.Animation))
        self.Theme:SetPreset("Poncho", true)
        if options.Appearance then self:SetAppearance(options.Appearance)
        elseif options.Theme == nil and options.Preset == nil then self:SetAppearance("Poncho") end
        if options.Theme then self:SetTheme(options.Theme, true) end
        if options.Preset then self.Theme:SetPreset(options.Preset, true) end
        if options.Style then self:SetStyle(options.Style) end
        self.Layout = self.Owner:Give(Layout.new(self))
        self.Input = self.Owner:Give(Input.new(self.Runtime))
        self.Changed = self.Owner:Give(Signal.new())
        self.StateChanged = self.Owner:Give(Signal.new())
        self.StyleChanged = self.Owner:Give(Signal.new())
        self.Signals = {VisibilityChanged = self.Owner:Give(Signal.new()), ToggleKeyChanged = self.Owner:Give(Signal.new())}

        self.Config = Config.new({Folder = options.ConfigFolder or "Poncho", Namespace = options.ConfigNamespace, Profile = options.Profile or "default", Adapter = native})
        assert(self.Config.Valid, self.Config.LastError)
        if options.AutoLoad ~= false then
            local startup = self.Config:GetAutoload()
            local fallback = options.Profile or "default"
            local values, loaded = self.Config:Load(startup or fallback)
            if not loaded and startup and startup ~= fallback then
                self.LastAutoloadFallback = self.Config.LastError
                values, loaded = self.Config:Load(fallback)
            end
            if loaded then
                self.Loaded = values
                self:_ApplyMetadata(self.Config:GetMetadata())
            end
        end
        self.Parent = options.Parent or native:Parent()
        self.Gui = self.Owner:Give(Util.Create("ScreenGui", {Name = self.Name, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100}, self.Parent))
        self.Layer = Util.Create("Frame", {Name = "Layer", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)}, self.Gui)
        local function layer(name, index)
            return Util.Create("Frame", {Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = index}, self.Layer)
        end
        self.WindowLayer = layer("Windows", 10)
        self.NotificationLayer = layer("Notifications", 20)
        self.PopupLayer = layer("Popups", 30)
        self.TooltipLayer = layer("Tooltips", 40)
        self.IntroLayer = layer("Loader", 50)
        self.CursorLayer = layer("Cursor", 100)
        self.Popup = self.Owner:Give(Popup.new(self))
        self.Popups = self.Popup.Entries
        self.Context = self.Owner:Give(ContextMenu.new(self))
        self.Toast = self.Owner:Give(Toast.new(self))
        self.Tooltip = self.Layout:Text(self.TooltipLayer, "", {Name = "Tooltip", Role = "TextStrong", Size = 12, Wrap = true})
        self.Tooltip.BackgroundTransparency = 0
        self.Tooltip.BackgroundColor3 = self.Theme:Get("SurfaceRaised")
        self.Tooltip.Visible = false
        self.TooltipScale = Util.Create("UIScale", {Scale = self.Style.Scale}, self.Tooltip)
        self.Layout:Round(self.Tooltip, 7)
        self.Theme:Bind(self.Tooltip, "SurfaceRaised", "BackgroundColor3")
        Util.Create("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, self.Tooltip)
        self.PinnedScope = self.Owner:Give(Ownership.new())
        self.PinnedBar = Util.Create("Frame", {Name = "Pinned", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 30), Visible = false}, self.NotificationLayer)
        Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, self.PinnedBar)
        self.Owner:Give(self.Layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            for _, window in ipairs(self.Windows) do window:Fit() end
            self.Popup:Reflow()
            self.Toast:_layout()
        end))
        self:SetToggleKey(options.ToggleKey or self.ToggleKey or Enum.KeyCode.RightShift)
        self.Owner:Give(self.Input:Bind({Key = Enum.KeyCode.P, Modifiers = {Enum.KeyCode.LeftControl}}, function() self:OpenCommandPalette() end))
        self.Input:Start()
        for name, constructor in pairs(Widgets) do
            self.RegisteredWidgets[name] = constructor
        end
        self.RegisteredWidgets.Image = function(context, args) return self:CreateImage(context.Container, args) end
        self.RegisteredWidgets.Viewport = function(context, args) return self:CreateViewport(context.Container, args) end
        if options.Intro ~= false then self:PlayIntro(options.IntroDuration) end
        self.Owner:Give(self.Theme.Changed:Connect(function() self:_QueueSave() end))
    end, debug.traceback)
    if not ok then
        self.Unloading = true
        self.Owner:Destroy()
        error(detail, 0)
    end
    self.Initializing = false
    if sessionKey then environment[sessionKey] = self end
    return self
end

function Poncho:_Error(detail)
    self.Errors[#self.Errors + 1] = tostring(detail)
    if #self.Errors > 20 then table.remove(self.Errors, 1) end
    self.LastError = tostring(detail)
end

function Poncho:_RefreshReducedMotion()
    local systemReducedMotion = false
    if self.GuiService then
        local read, value = pcall(function() return self.GuiService.ReducedMotionEnabled end)
        systemReducedMotion = read and value == true
    end
    local effective = self.ManualDisableAnimations == true or (self.Flags.RespectReducedMotion == true and systemReducedMotion)
    if self.Flags.DisableAnimations == effective then return false end
    self.Flags.DisableAnimations = effective
    return true
end

function Poncho:_DisposeTree(root)
    if not root then return end
    self.Animation:CancelTree(root)
    self.Theme:UnbindTree(root)
    self.Layout:UnbindTree(root)
    root:Destroy()
end

function Poncho:_Delay(duration, callback, scope)
    return self.Runtime:Delay(duration, callback, scope or self.Owner)
end

function Poncho:_TrackConnection(connection)
    return self.Owner:Give(connection)
end

function Poncho:_ClosePopups()
    self.Popup:Close(true)
    self:_HideTooltip()
end

function Poncho:SetToggleKey(binding)
    local parsed = self.Input:Parse(binding)
    if not parsed then return false, "invalid visibility key" end
    self.ToggleKey = parsed
    self.Owner:Give(self.Input:Bind(parsed, function()
        local visible = false
        for _, window in ipairs(self.Windows) do visible = visible or (window.Visible and not window.Minimized) end
        self:SetVisible(not visible)
    end, {AllowProcessed = true}), "visibility-key")
    for _, window in ipairs(self.Windows) do
        if window.Footer then window.Footer.Text = self.Input:Label(parsed) .. "  toggle   •   Ctrl+P  search" end
    end
    if self.Signals and self.Signals.ToggleKeyChanged then self.Signals.ToggleKeyChanged:Fire(Util.Copy(parsed)) end
    if self.Gui then self:_QueueSave() end
    return true
end

function Poncho:_RefreshFloatingExtras(except)
    if self.Unloading then return end
    for _, extra in ipairs(self.FloatingExtras or {}) do
        if extra ~= except and not extra.Destroyed and type(extra.RefreshPlacement) == "function" then
            local ok, detail = pcall(function()
                extra:RefreshPlacement()
                if type(extra._ApplyVisibility) == "function" then extra:_ApplyVisibility() end
            end)
            if not ok then self:_Error(detail) end
        end
    end
    if self.Toast then self.Toast:_layout() end
end

function Poncho:_RegisterWindow(window)
    self.Windows[#self.Windows + 1] = window
    self.Owner:Give(window)
    local function layoutOverlays()
        self:_RefreshFloatingExtras()
    end
    for _, target in ipairs({window.Root, window.RestoreHandle}) do
        if target then
            for _, property in ipairs({"AbsolutePosition", "AbsoluteSize", "Visible"}) do
                local ok, signal = pcall(function() return target:GetPropertyChangedSignal(property) end)
                if ok then window.Scope:Give(signal:Connect(layoutOverlays)) end
            end
        end
    end
    layoutOverlays()
end

function Poncho:_UnregisterWindow(window)
    Util.Remove(self.Windows, window)
    self.Owner:Remove(window)
    self:_RefreshFloatingExtras()
end

function Poncho:_SearchLocation(widget)
    local section = widget.Section
    local owner = section and section.Owner
    local tab = owner and (owner.Tab or owner)
    local window = tab and tab.Window
    local parts = {}
    local title = window and window.Title and window.Title.Text or window and window.Root and window.Root.Name
    if title and title ~= "" then parts[#parts + 1] = tostring(title) end
    if tab and tab.Name then parts[#parts + 1] = tostring(tab.Name) end
    if owner and owner.Tab and owner.Name then parts[#parts + 1] = tostring(owner.Name) end
    return table.concat(parts, " / ")
end

function Poncho:_IndexWidget(widget)
    local prior = self.SearchIndex[widget]
    if prior then
        self.SearchIndex[widget] = nil
        Util.Remove(self.SearchEntries, prior)
    end
    if not widget.Section then return end
    local name = tostring(widget.Name or widget.Kind or "Control")
    local location = self:_SearchLocation(widget)
    local owner = widget.Section.Owner
    local tab = owner.Tab or owner
    local shortLocation = tostring(tab.Name or "") .. (owner.Tab and " / " .. tostring(owner.Name or "") or "")
    local entry = {Widget = widget, Name = name, Location = location, ShortLocation = shortLocation, NameLower = name:lower(), LocationLower = location:lower(), Terms = (tostring(widget.Kind or "") .. " " .. tostring(widget.Flag or "")):lower()}
    self.SearchIndex[widget] = entry
    self.SearchEntries[#self.SearchEntries + 1] = entry
end

function Poncho:_UnindexWidget(widget)
    local entry = self.SearchIndex[widget]
    if not entry then return end
    self.SearchIndex[widget] = nil
    Util.Remove(self.SearchEntries, entry)
end

function Poncho:_RegisterWidget(widget)
    if self.WidgetSet[widget] then return end
    if widget.Flag and self.FlagWidgets[widget.Flag] then
        error("duplicate flag: " .. widget.Flag)
    end
    self.WidgetSet[widget] = true
    self.Widgets[#self.Widgets + 1] = widget
    self:_IndexWidget(widget)
    if widget.Flag then
        self.FlagWidgets[widget.Flag] = widget
        if not widget.NoConfig and self.Loaded[widget.Flag] ~= nil then
            widget.PendingValue = Util.Copy(self.Loaded[widget.Flag])
        end
    end
end

function Poncho:_UnregisterWidget(widget)
    self.WidgetSet[widget] = nil
    Util.Remove(self.Widgets, widget)
    self:_UnindexWidget(widget)
    if widget.Flag and self.FlagWidgets[widget.Flag] == widget then
        self.FlagWidgets[widget.Flag] = nil
        self.Loaded[widget.Flag] = nil
        if self.StateChanged and not self.Unloading then self.StateChanged:Fire(widget.Flag, nil) end
    end
    if widget.Pinned then
        widget.Pinned = false
        self:_UpdatePinned(widget)
    end
end

function Poncho:_SetFlag(flag, value, noConfig, silent)
    if not noConfig then self.Loaded[flag] = Util.Copy(value) end
    if self.Applying then
        self.DeferredFlags = self.DeferredFlags or {}
        self.DeferredFlags[flag] = true
        if not silent then self.DeferredAutosave = true end
    end
    if self.StateChanged and not self.Applying then self.StateChanged:Fire(flag, Util.Copy(value)) end
    if not silent then
        local current = value
        local widget = self.FlagWidgets[flag]
        if widget then current = widget:Get() end
        self.Changed:Fire(flag, Util.Copy(value), Util.Copy(current))
        self:_QueueSave()
    end
end

function Poncho:GetWidget(flag)
    return self.FlagWidgets[flag]
end

function Poncho:GetFlag(flag)
    local widget = self.FlagWidgets[flag]
    if widget and not widget.Destroyed then return widget:Get() end
    return Util.Copy(self.Loaded[flag])
end

function Poncho:SetFlag(flag, value, silent)
    if self.Unloading then return false, "library is unloaded" end
    local widget = self.FlagWidgets[flag]
    if not widget or widget.Destroyed then return false, "unknown flag: " .. tostring(flag) end
    return widget:Set(value, silent)
end

function Poncho:OnFlagChanged(flag, callback)
    assert(type(flag) == "string" and type(callback) == "function", "expected a flag and callback")
    local library = self
    local connection = self.Changed:Connect(function(changed, _, value)
        if changed == flag then callback(Util.Copy(value)) end
    end)
    local handle = {}
    function handle:Disconnect()
        connection:Disconnect()
        library.Owner:Remove(self)
    end
    handle.Destroy = handle.Disconnect
    return self.Owner:Give(handle)
end

function Poncho:CreateScope()
    return Ownership.new(self.Owner, function(detail) self:_Error(detail) end)
end

function Poncho:OnUnload(callback)
    assert(type(callback) == "function", "expected an unload callback")
    local scope = self:CreateScope()
    scope:Give(callback)
    return scope
end

function Poncho:_QueueSave()
    if not self.AutoSave or self.Unloading or self.Applying or self.Initializing then return end
    self.Dirty = true
    self.DirtyRevision = (self.DirtyRevision or 0) + 1
    if self.PendingSave then self.PendingSave:Cancel() end
    self.PendingSave = self.Runtime:Delay(0.4, function()
        self.PendingSave = nil
        self:SaveConfig()
    end, self.Owner)
end

function Poncho:_UpdatePinned(widget)
    Util.Remove(self.Pinned, widget)
    if widget.Pinned and not widget.Destroyed then self.Pinned[#self.Pinned + 1] = widget end
    self.PinnedScope:Destroy()
    self.PinnedScope = self.Owner:Give(Ownership.new())
    for _, child in ipairs(self.PinnedBar:GetChildren()) do
        if child:IsA("GuiObject") then self:_DisposeTree(child) end
    end
    self.PinnedBar.Visible = self.Visible and #self.Pinned > 0
    for _, item in ipairs(self.Pinned) do
        local button = self.Layout:Button(self.PinnedBar, item.Name, self.PinnedScope)
        button.Size = UDim2.fromOffset(math.min(180, self.Layout:Measure(item.Name) + 24), 28)
        self.PinnedScope:Give(button.Activated:Connect(function() self:FocusWidget(item) end))
    end
end

function Poncho:_HighlightWidget(widget)
    local target = widget.Control
    if not target or not target:IsA("GuiObject") then target = widget.Root end
    if not target or not target:IsA("GuiObject") or not widget.Scope then return end
    local scope = widget.Scope
    scope:Clean("search-focus")
    scope:Clean("search-focus-timer")
    local stroke = Util.Create("UIStroke", {Name = "SearchFocus", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = self.Theme:Get("Accent"), Thickness = 2, Transparency = 0}, target)
    self.Theme:Bind(stroke, "Accent", "Color")
    scope:Give(function()
        self.Theme:Unbind(stroke)
        if stroke.Parent then stroke:Destroy() end
    end, "search-focus")
    local timer = self.Runtime:Delay(0.7 / self.Flags.AnimationSpeed, function()
        scope:Clean("search-focus")
    end, scope)
    scope:Give(timer, "search-focus-timer")
end

function Poncho:FocusWidget(widget, options)
    options = type(options) == "table" and options or {}
    if widget.Destroyed or not widget.Section or not widget.Root or widget.Root.Visible == false then return false end
    local section = widget.Section
    local owner = section.Owner
    local tab = owner.Tab or owner
    local window = tab.Window
    if not window then return false end
    self:SetVisible(true)
    window:SetMinimized(false, true)
    window:SetVisible(true, true)
    tab:Select()
    if owner.Tab then owner:Select() end
    section:SetCollapsed(false)
    window:Focus()
    self.Runtime:Delay(0, function()
        local scroller = tab.Content or (owner.Tab or owner).SectionRoot
        if not scroller or not scroller:IsA("ScrollingFrame") then
            scroller = widget.Root
            while scroller and not scroller:IsA("ScrollingFrame") do scroller = scroller.Parent end
        end
        if scroller then
            scroller.CanvasPosition = Vector2.new(0, math.max(0, widget.Root.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y - 12))
        end
        self:_HighlightWidget(widget)
        if options.Select == true and widget.Control and widget.Control:IsA("GuiButton") then
            pcall(function()
                game:GetService("GuiService").SelectedObject = widget.Control
            end)
        end
    end, widget.Scope or self.Owner)
    return true
end

function Poncho:_FocusWindow(window)
    if window.Destroyed then return end
    Util.Remove(self.Windows, window)
    self.Windows[#self.Windows + 1] = window
    for index, item in ipairs(self.Windows) do
        item.Root.ZIndex = index
    end
end

function Poncho:PointerPosition()
    local point = self.Input.UserInputService:GetMouseLocation()
    return Vector2.new(point.X, point.Y) + self.Layer.AbsolutePosition
end

function Poncho:CanInteract(target, point)
    if self.Unloading or not self.Visible or not target or not Util.Visible(target) then return false end
    local function within(root)
        return root and (target == root or target:IsDescendantOf(root))
    end
    local popup = self.Popup and self.Popup.Active
    if popup and popup.Opened and not popup.Destroyed then
        if within(popup.Root) then return popup.Root.Visible end
        if within(popup.Anchor) or within(popup.HitArea) then return true end
        if popup.Backdrop or (point and popup.Root.Visible and Util.Contains(popup.Root, point)) then return false end
    end
    if point then
        local ancestor = target.Parent
        while ancestor and ancestor ~= self.Layer do
            if ancestor:IsA("GuiObject") and ancestor.ClipsDescendants and not Util.Contains(ancestor, point) then return false end
            ancestor = ancestor.Parent
        end
    end
    local ownedWindow
    for _, window in ipairs(self.Windows) do
        if within(window.Root) then ownedWindow = window; break end
    end
    if ownedWindow and (not ownedWindow.Visible or ownedWindow.Minimized) then return false end
    if point and ownedWindow then
        for index = #self.Windows, 1, -1 do
            local window = self.Windows[index]
            if window.Visible and not window.Minimized and Util.Contains(window.Root, point) then return window == ownedWindow end
        end
    end
    return true
end

function Poncho:_ShowTooltip(text, instance)
    if not text or text == "" or not self.Visible then self:_HideTooltip(); return end
    self.TooltipAnchor = instance
    local viewport = self.Layer.AbsoluteSize
    local width = math.min(280, self.Layout:Measure(text, 12) + 24, (viewport.X - 12) / self.Style.Scale)
    self.Tooltip.Text = tostring(text)
    self.TooltipScale.Scale = self.Style.Scale
    self.Tooltip.Size = UDim2.fromOffset(width, math.max(32, math.ceil(self.Layout:Measure(text, 12) / math.max(1, width - 20)) * 16 + 12))
    local position = instance.AbsolutePosition - self.TooltipLayer.AbsolutePosition + Vector2.new(0, instance.AbsoluteSize.Y + 6)
    self.Tooltip.Position = UDim2.fromOffset(Util.Clamp(position.X, 6, math.max(6, viewport.X - width * self.Style.Scale - 6)), Util.Clamp(position.Y, 6, math.max(6, viewport.Y - self.Tooltip.Size.Y.Offset * self.Style.Scale - 6)))
    self.Tooltip.Visible = true
end

function Poncho:_HideTooltip()
    if self.Tooltip then self.Tooltip.Visible = false end
    self.TooltipAnchor = nil
end

function Poncho:StartRain(options)
    self:StopRain()
    options = options or {}
    local parent = options.Parent or self.IntroCard
    if not parent or not self.RainEnabled then return nil end
    self.RainLayer = Util.Create("Frame", {Name = "Rain", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true}, parent)
    local count = Util.Clamp(Util.Finite(options.Count, 24), 8, 90)
    for _ = 1, count do
        local drop = Util.Create("Frame", {BackgroundColor3 = self.Theme:Get("Rain"), BackgroundTransparency = 0.55, Rotation = 12, Size = UDim2.fromOffset(1, math.random(10, 20))}, self.RainLayer)
        self.Theme:Bind(drop, "Rain", "BackgroundColor3")
        self.RainDrops[#self.RainDrops + 1] = {Gui = drop, X = math.random(), Y = math.random(), Speed = (0.6 + math.random()) * Util.Finite(options.Speed, 0.3)}
    end
    self.RainConnection = self.Runtime:Every(function(delta)
        for _, drop in ipairs(self.RainDrops) do
            drop.Y += drop.Speed * delta
            if drop.Y > 1.1 then drop.Y = -0.1 end
            drop.Gui.Position = UDim2.fromScale(drop.X, drop.Y)
        end
    end, self.IntroScope or self.Owner)
    return self.RainConnection
end

function Poncho:StopRain()
    if self.RainConnection then self.RainConnection:Disconnect(); self.RainConnection = nil end
    if self.RainLayer then self:_DisposeTree(self.RainLayer); self.RainLayer = nil end
    table.clear(self.RainDrops)
end

function Poncho:SetIntroProgress(value, status, instant)
    if not self.IntroProgress or type(value) ~= "number" or value ~= value or value < 0 or value > 1 then return false end
    self.IntroValue = value
    if status ~= nil then self.IntroStatus.Text = tostring(status) end
    local fill = UDim2.fromScale(value, 1)
    local spill = UDim2.new(value, -48 * value, 0, 10)
    if instant or self.Flags.DisableAnimations then
        self.Animation:Cancel(self.IntroProgress, "Size")
        self.Animation:Cancel(self.IntroEmission, "Size")
        self.IntroProgress.Size, self.IntroEmission.Size = fill, spill
    else
        self.Animation:Tween(self.IntroProgress, 0.16, {Size = fill}, Enum.EasingStyle.Quint)
        self.Animation:Tween(self.IntroEmission, 0.16, {Size = spill}, Enum.EasingStyle.Quint)
    end
    return true
end

function Poncho:FinishIntro(instant)
    local cover, scope, scale = self.Intro, self.IntroScope, self.IntroScale
    if not cover then return false end
    self.Intro, self.IntroCard, self.IntroScope, self.IntroProgress, self.IntroStatus, self.IntroEmission, self.IntroScale = nil, nil, nil, nil, nil, nil, nil
    local function dispose() scope:Destroy(); self:_DisposeTree(cover) end
    if instant or self.Flags.DisableAnimations then dispose()
    else
        self.Animation:Tween(scale, 0.16, {Scale = 0.97}, Enum.EasingStyle.Quint)
        self.Runtime:Delay(0.18 / self.Flags.AnimationSpeed, dispose, scope)
    end
    return true
end

function Poncho:PlayIntro(duration)
    self:FinishIntro(true)
    self:StopRain()
    if self.Flags.DisableAnimations then return nil end
    local options = type(duration) == "table" and duration or {}
    local seconds = Util.Clamp(Util.Finite(options.Duration or duration, 1.7), 0.5, 8)
    local scope = Ownership.new(self.Owner)
    self.IntroScope = scope
    local cover = Util.Create("Frame", {Name = "Intro", BackgroundColor3 = self.Theme:Get("Black"), BackgroundTransparency = 0.4, Active = true, Size = UDim2.fromScale(1, 1)}, self.IntroLayer)
    self.Intro = cover
    local card = Util.Create("Frame", {Name = "LoaderCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 166), BackgroundColor3 = Color3.fromRGB(8, 8, 8)}, cover)
    self.IntroCard = card
    self.Layout:Round(card, 14)
    self.Layout:Stroke(card, "StrokeStrong", 0.45)
    local title = self.Layout:Text(card, "PONCHO", {Weight = Enum.FontWeight.Bold, Size = 25, Align = Enum.TextXAlignment.Center, Role = "White", ZIndex = 2})
    title.Position = UDim2.fromOffset(0, 28); title.Size = UDim2.new(1, 0, 0, 34)
    self.IntroStatus = self.Layout:Text(card, options.Text or "Preparing your interface.", {Name = "Status", Size = 12, Align = Enum.TextXAlignment.Center, Role = "TextMuted", ZIndex = 2})
    self.IntroStatus.Position = UDim2.fromOffset(12, 72); self.IntroStatus.Size = UDim2.new(1, -24, 0, 20)
    local emission = Util.Create("Frame", {Name = "LightSpill", BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 116), Size = UDim2.fromOffset(0, 10), ZIndex = 1}, card)
    self.IntroEmission = emission
    for index = 1, 9 do
        local glow = Util.Create("Frame", {Name = "Glow", BackgroundColor3 = self.Theme:Get("White"), BackgroundTransparency = 0.968 + index * 0.003, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, index * 9, 0, 12 + index * 8), ZIndex = 1}, emission)
        Util.Create("UICorner", {CornerRadius = UDim.new(0.5, 0)}, glow)
        Util.Create("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1)})}, glow)
    end
    local track = Util.Create("Frame", {Name = "ProgressTrack", Position = UDim2.fromOffset(24, 116), Size = UDim2.new(1, -48, 0, 10), BackgroundColor3 = Color3.fromRGB(52, 52, 52), ClipsDescendants = true, ZIndex = 2}, card)
    self.Layout:Round(track, 5)
    for index = 1, 48 do
        Util.Create("Frame", {Name = "Grain", BackgroundColor3 = Color3.fromRGB(20 + index % 5 * 5, 20 + index % 5 * 5, 20 + index % 5 * 5), BackgroundTransparency = 0.7, Position = UDim2.new((index * 37 % 101) / 101, 0, 0, index * 13 % 8), Size = UDim2.fromOffset(1 + index % 2, 1), ZIndex = 2}, track)
    end
    self.IntroProgress = Util.Create("Frame", {Name = "ProgressFill", BackgroundColor3 = self.Theme:Get("White"), Size = UDim2.fromScale(0, 1), ZIndex = 3}, track)
    self.Layout:Round(self.IntroProgress, 5)
    self.IntroScale = Util.Create("UIScale", {Scale = 0.97}, card)
    self.Animation:Tween(self.IntroScale, 0.22, {Scale = 1}, Enum.EasingStyle.Quint)
    self.IntroValue = 0
    if not options.Manual then
        self.Animation:Tween(self.IntroProgress, seconds, {Size = UDim2.fromScale(1, 1)}, Enum.EasingStyle.Linear)
        self.Animation:Tween(emission, seconds, {Size = UDim2.new(1, -48, 0, 10)}, Enum.EasingStyle.Linear)
        self.Runtime:Delay(seconds / self.Flags.AnimationSpeed, function() if self.Intro == cover then self:FinishIntro() end end, scope)
    else self:SetIntroProgress(Util.Clamp(Util.Finite(options.Progress, 0), 0, 1), nil, true) end
    return cover
end

function Poncho:CreateWindow(options)
    assert(not self.Unloading, "library is unloaded")
    local window = Window.new(self, options or {})
    self:_RegisterWindow(window)
    self:_FocusWindow(window)
    return window
end

function Poncho:CreateSubWindow(options)
    return self:CreateWindow(options)
end

function Poncho:SetVisible(visible)
    self.Visible = visible == true
    if not self.Visible then
        self:_ClosePopups()
        self.Input:CancelCapture()
        self.Input:CancelDrag()
    end
    for _, window in ipairs(self.Windows) do
        if self.Visible and window.Minimized then window:SetMinimized(false, true) end
        window:SetVisible(self.Visible)
    end
    self.NotificationLayer.Visible = self.Visible
    self.PinnedBar.Visible = self.Visible and #self.Pinned > 0
    self.Signals.VisibilityChanged:Fire(self.Visible)
end

function Poncho:RegisterWidget(name, constructor)
    assert(type(name) == "string" and type(constructor) == "function", "invalid widget registration")
    self.RegisteredWidgets[name] = constructor
end

function Poncho:RegisterContextAction(name, callback, options)
    return self.Context:Register(name, callback, options)
end

function Poncho:Notify(options)
    return self.Toast:Push(options)
end

function Poncho:Warn(options)
    local args = {}
    for key, value in pairs(type(options) == "table" and options or {Text = tostring(options or "")}) do args[key] = value end
    args.Warning = true
    args.Title = args.Title or "Review this feature"
    args.ConfirmText = args.ConfirmText or "Continue"
    return self:Confirm(args)
end

function Poncho:Confirm(options)
    options = options or {}
    assert(type(options) == "table", "confirmation options must be a table")
    local library = self
    local owner = options.Owner or self
    local ownerWindow = owner.Window or owner.Section and owner.Section.Window
    if not ownerWindow then
        for _, window in ipairs(self.Windows) do
            if owner == window or (owner.Root and owner.Root:IsDescendantOf(window.Root)) then ownerWindow = window; break end
        end
    end
    if not ownerWindow and owner == self then ownerWindow = self.Windows[#self.Windows] end
    local record
    local settled = false
    local function cancel()
        if settled or not record or record.Destroyed then return false end
        settled = true
        record:Close(true)
        invoke(self, options.OnCancel)
        return true
    end
    record = self.Popup:Open(owner, options.Anchor, Vector2.new(360, 174), function(content, scope)
        local title = self.Layout:Text(content, (options.Warning and "⚠  " or "") .. (options.Title or "Confirm"), {Name = "Title", Role = options.Warning and "Warning" or "TextStrong", Weight = Enum.FontWeight.SemiBold, Size = 15})
        title.Size = UDim2.new(1, 0, 0, 26)
        local text = self.Layout:Text(content, options.Text or "", {Name = "Text", Role = "TextMuted", Size = 12, Wrap = true})
        text.Position = UDim2.fromOffset(0, 30)
        text.Size = UDim2.new(1, 0, 0, 78)
        local actions = Util.Create("Frame", {Name = "Actions", BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, -34), Size = UDim2.new(1, 0, 0, 30)}, content)
        local confirm = self.Layout:Button(actions, options.ConfirmText or "Confirm", scope, {Name = "Confirm", TextSize = 12})
        confirm.Position = UDim2.new(1, -124, 0, 0)
        confirm.Size = UDim2.fromOffset(124, 30)
        self.Theme:Override(confirm, "BackgroundColor3", self.Theme:Get("Success"):Lerp(self.Theme:Get("Black"), 0.58), true)
        local dismiss = self.Layout:Button(actions, options.CancelText or "Cancel", scope, {Name = "Cancel", TextSize = 12})
        self.Theme:Override(dismiss, "BackgroundColor3", self.Theme:Get("Error"):Lerp(self.Theme:Get("Black"), 0.55), true)
        dismiss.Position = UDim2.new(1, -236, 0, 0)
        dismiss.Size = UDim2.fromOffset(104, 30)
        scope:Give(confirm.Activated:Connect(function() if record then record:Accept() end end))
        scope:Give(dismiss.Activated:Connect(function() cancel() end))
    end, {
        Name = "Confirm",
        Position = options.Position,
        Center = options.Position == nil and options.Anchor == nil,
        CenterTarget = ownerWindow and ownerWindow.Root,
        Modal = true,
        OnClosing = function()
            if not settled then
                settled = true
                invoke(self, options.OnCancel)
            end
        end,
    })
    if not record then return nil end
    function record:Accept()
        if settled or self.Destroyed then return false end
        settled = true
        self:Close(true)
        invoke(library, options.OnConfirm)
        return true
    end
    function record:Cancel()
        return cancel()
    end
    return record
end

function Poncho:SetTheme(values, instant)
    return self.Theme:Import(values, instant)
end

function Poncho:SetAppearance(name)
    if name ~= "Classic" and not self.Theme.Presets[name] then return false, "unknown appearance" end
    local preset = name == "Classic" and "Mono" or name
    local ok, reason = self.Theme:SetPreset(preset, true)
    if not ok then return false, reason end
    if name ~= "Classic" and name ~= "Graphite" and name ~= "Slate" then
        self:SetStyle({Density = "Comfortable", CornerRadius = 14, BorderIntensity = 0.65, ControlBorders = false})
    else
        self:SetStyle({Density = "Compact", CornerRadius = name == "Classic" and 3 or 8, BorderIntensity = name == "Classic" and 1 or 0.85})
    end
    return true
end

function Poncho:GetTheme()
    return self.Theme:Export()
end

function Poncho:SetStyle(values)
    for name, value in pairs(values or {}) do
        if name == "Density" and (value == "Compact" or value == "Comfortable") then self.Style.Density = value
        elseif name == "CornerRadius" then self.Style.CornerRadius = Util.Clamp(Util.Finite(value, 10), 0, 16)
        elseif name == "BorderIntensity" then self.Style.BorderIntensity = Util.Clamp(Util.Finite(value, 0.8), 0, 1)
        elseif name == "BackgroundTransparency" then self.Style.BackgroundTransparency = Util.Clamp(Util.Finite(value, 0), 0, 1)
        elseif name == "Scale" then self.Style.Scale = Util.Clamp(Util.Finite(value, 1), 0.65, 1.5)
        elseif name == "ControlBorders" and type(value) == "boolean" then self.Style.ControlBorders = value
        elseif name == "AnimationSpeed" then self.Flags.AnimationSpeed = Util.Clamp(Util.Finite(value, 1), 0.25, 3)
        elseif name == "DisableAnimations" then self.ManualDisableAnimations = value == true
        elseif name == "RespectReducedMotion" and type(value) == "boolean" then self.Flags.RespectReducedMotion = value end
    end
    self:_RefreshReducedMotion()
    if self.Gui then
        self:_ClosePopups()
        self.Layout:Apply()
        self.StyleChanged:Fire(self.Style)
        for _, window in ipairs(self.Windows) do window:Refresh() end
        self.Toast:_layout()
        self:_QueueSave()
    end
    return Util.Copy(self.Style)
end

function Poncho:_Metadata()
    local windows = {}
    for _, window in ipairs(self.Windows) do windows[window.PersistenceKey] = window:Serialize() end
    local motion = {AnimationSpeed = self.Flags.AnimationSpeed, DisableAnimations = self.ManualDisableAnimations == true, RespectReducedMotion = self.Flags.RespectReducedMotion ~= false}
    return {Style = Util.Merge(self.Style, motion), Theme = self.Theme:Serialize(), Preset = self.Theme.Preset, Windows = windows, ToggleKey = bindingMetadata(self.Input, self.ToggleKey)}
end

function Poncho:_ApplyMetadata(metadata)
    if type(metadata) ~= "table" then return end
    self.Applying = true
    if type(metadata.Style) == "table" then self:SetStyle(metadata.Style) end
    if type(metadata.Theme) == "table" then self.Theme:Import(metadata.Theme, true) end
    if self.Theme.Presets[metadata.Preset] then self.Theme.Preset = metadata.Preset end
    self.LoadedWindows = type(metadata.Windows) == "table" and metadata.Windows or {}
    if metadata.ToggleKey and self.Input then self:SetToggleKey(metadata.ToggleKey) end
    self.Applying = false
end

function Poncho:SaveConfig(profile)
    if self.Saving then return false, "save already in progress" end
    if self.PendingSave then self.PendingSave:Cancel(); self.PendingSave = nil end
    self.Saving = true
    local function finish(ok, detail)
        self.Saving = false
        return ok, detail
    end
    local revision = self.DirtyRevision or 0
    local markerProfile = profile or self.Config.Profile
    local captured, values, metadata = xpcall(function()
        local snapshot = Util.Copy(self.Loaded)
        for _, widget in ipairs(self.Widgets) do
            if widget.Flag and not widget.NoConfig and not widget.Destroyed then snapshot[widget.Flag] = serializedValue(widget) end
        end
        return snapshot, self:_Metadata()
    end, debug.traceback)
    if not captured then self:_Error(values); return finish(false, tostring(values)) end
    local valid, validation = self.Config:SetMetadata(metadata)
    if not valid then self:_Error(validation); return finish(false, validation) end
    local ok, detail = self.Config:Save(values, profile)
    if ok then
        if self.AutoloadEnabled then
            local startup = self.Config:GetAutoload()
            if not startup or not self.Config:IsFile(self.Config:Path(startup)) then
                local marked, reason = self.Config:SetAutoload(markerProfile)
                if not marked then
                    local current = (self.DirtyRevision or 0) == revision
                    if current then self.Loaded = Util.Copy(values) end
                    self.Dirty = true
                    if not current then self:_QueueSave() end
                    detail = "profile saved, autoload update failed: " .. tostring(reason)
                    self:_Error(detail)
                    return finish(false, detail)
                end
            end
        end
        local current = (self.DirtyRevision or 0) == revision
        if current then
            self.Loaded = Util.Copy(values)
            self.Dirty = false
        else
            self.Dirty = true
            self:_QueueSave()
        end
    else self:_Error(detail) end
    return finish(ok, detail)
end

function Poncho:ApplyConfig(values)
    if self.Applying then return false, "configuration transition is already active" end
    local valid, validation = self.Config:Validate(values)
    if not valid then return false, validation end
    local plan = {}
    for _, widget in ipairs(self.Widgets) do
        if widget.Flag and not widget.NoConfig and values[widget.Flag] ~= nil then
            local called, value, detail = pcall(function() return widget:Validate(values[widget.Flag]) end)
            if not called then return false, widget.Name .. ": " .. tostring(value) end
            if detail then return false, widget.Name .. ": " .. detail end
            local captured, old = pcall(serializedValue, widget)
            if not captured then return false, widget.Name .. ": " .. tostring(old) end
            plan[#plan + 1] = {Widget = widget, Value = value, Old = old}
        end
    end
    local previous = Util.Copy(self.Loaded)
    local function rollback(reason, index)
        local failures = {}
        for restore = index, 1, -1 do
            local old = plan[restore]
            local restored, accepted, detail = pcall(old.Widget.Set, old.Widget, old.Old, true)
            if not restored or accepted == false then
                local failure = old.Widget.Name .. ": " .. tostring(restored and detail or accepted)
                failures[#failures + 1] = failure
                self:_Error(failure)
            end
        end
        self.Loaded = previous
        if #failures > 0 then
            for _, planned in ipairs(plan) do
                local captured, value = pcall(serializedValue, planned.Widget)
                if captured then self.Loaded[planned.Widget.Flag] = value
                else self.Loaded[planned.Widget.Flag] = nil; self:_Error(value) end
            end
        end
        self.Applying = false
        self.DeferredFlags = nil
        self.DeferredAutosave = nil
        if #failures > 0 and self.StateChanged then
            for _, planned in ipairs(plan) do self.StateChanged:Fire(planned.Widget.Flag, Util.Copy(self.Loaded[planned.Widget.Flag])) end
        end
        if #failures > 0 then reason ..= "; rollback incomplete: " .. table.concat(failures, "; ") end
        return false, reason
    end
    self.Applying = true
    self.DeferredFlags = nil
    self.DeferredAutosave = nil
    for index, item in ipairs(plan) do
        local called, applied, detail = pcall(item.Widget.Set, item.Widget, item.Value, true)
        if not called or applied == false then return rollback(tostring(called and detail or applied), index) end
    end
    local committed = Util.Copy(values)
    for _, item in ipairs(plan) do
        local captured, value, live = pcall(function() return serializedValue(item.Widget), item.Widget:Get() end)
        if not captured then return rollback(item.Widget.Name .. ": " .. tostring(value), #plan) end
        committed[item.Widget.Flag] = value
        item.Live = Util.Copy(live)
    end
    local accepted, reason = self.Config:Validate(committed)
    if not accepted then return rollback(reason, #plan) end
    self.Loaded = committed
    for _, item in ipairs(plan) do
        if type(item.Widget._Notify) == "function" then
            local notified, detail = pcall(item.Widget._Notify, item.Widget)
            if not notified then self:_Error(detail) end
        end
    end
    for _, item in ipairs(plan) do
        local captured, live = pcall(item.Widget.Get, item.Widget)
        if captured then item.Live = Util.Copy(live) else self:_Error(live) end
    end
    local deferred = self.DeferredFlags
    local deferredAutosave = self.DeferredAutosave
    self.DeferredFlags = nil
    self.DeferredAutosave = nil
    self.Applying = false
    if self.StateChanged then
        local planned = {}
        for _, item in ipairs(plan) do
            planned[item.Widget.Flag] = true
            local value = Util.Copy(self.Loaded[item.Widget.Flag])
            self.StateChanged:Fire(item.Widget.Flag, value)
            self.Changed:Fire(item.Widget.Flag, Util.Copy(value), item.Live)
        end
        for flag in pairs(deferred or {}) do
            if not planned[flag] then self.StateChanged:Fire(flag, Util.Copy(self.Loaded[flag])) end
        end
    end
    if deferredAutosave then self:_QueueSave() end
    return true
end

function Poncho:SetAutoload(profile)
    local ok, detail = self.Config:SetAutoload(profile)
    if ok then self.AutoloadEnabled = true end
    return ok, detail
end

function Poncho:ClearAutoload()
    local ok, detail = self.Config:ClearAutoload()
    if ok then self.AutoloadEnabled = false end
    return ok, detail
end

function Poncho:LoadConfig(profile)
    if self.Saving then return false, "save already in progress" end
    if self.PendingSave or self.Dirty then
        local saved, reason = self:SaveConfig()
        if not saved then return false, "pending save failed: " .. tostring(reason) end
        if self.PendingSave or self.Dirty then return false, "pending save changed during save" end
    end
    self:_ClosePopups(); self.Input:CancelCapture(); self.Input:CancelDrag()
    local previous = {Profile = self.Config.Profile, Values = Util.Copy(self.Config.Values), Metadata = self.Config:GetMetadata(), Migration = self.Config.LastMigration}
    local function restore(reason)
        self.Config.Profile = previous.Profile
        self.Config.Values = previous.Values
        self.Config.Metadata = previous.Metadata
        self.Config.LastMigration = previous.Migration
        self.Config.LastError = reason
        return false, reason
    end
    local values, ok, detail = self.Config:Load(profile)
    if not ok then return false, self.Config.LastError or detail end
    if self.Saving then return restore("save started during load") end
    if self.PendingSave or self.Dirty then return restore("pending save changed during load") end
    local applied, reason = self:ApplyConfig(values)
    if not applied then return restore(reason) end
    self:_ApplyMetadata(self.Config:GetMetadata())
    for _, window in ipairs(self.Windows) do window:Restore(self.LoadedWindows[window.PersistenceKey]) end
    return true
end

function Poncho:CopyConfig()
    local values = {}
    for _, widget in ipairs(self.Widgets) do
        if widget.Flag and not widget.NoConfig then
            local captured, value = pcall(serializedValue, widget)
            if not captured then return false, widget.Name .. ": " .. tostring(value) end
            values[widget.Flag] = value
        end
    end
    return self.Config:CopyClipboard(values)
end

function Poncho:ImportConfig(text)
    local values, detail
    if text ~= nil then
        values = self.Config:Decode(text)
        if values == nil then detail = self.Config.LastError end
    else values, detail = self.Config:PasteClipboard() end
    if values == nil then return false, detail end
    local ok, reason = self:ApplyConfig(values)
    if ok then self:_QueueSave() end
    return ok, reason
end

function Poncho:_Search(query)
    query = tostring(query or ""):match("^%s*(.-)%s*$"):lower()
    if query == "" then return {} end
    local matches = {}
    for _, entry in ipairs(self.SearchEntries) do
        local widget = entry.Widget
        if self.WidgetSet[widget] and not widget.Destroyed and widget.Root and widget.Root.Visible ~= false then
            local name = entry.NameLower:find(query, 1, true)
            local location = entry.LocationLower:find(query, 1, true)
            local terms = entry.Terms:find(query, 1, true)
            if name or location or terms then
                matches[#matches + 1] = {Entry = entry, Rank = name == 1 and 1 or name and 2 or terms and 3 or 4}
            end
        end
    end
    table.sort(matches, function(left, right)
        if left.Rank ~= right.Rank then return left.Rank < right.Rank end
        if left.Entry.NameLower ~= right.Entry.NameLower then return left.Entry.NameLower < right.Entry.NameLower end
        return left.Entry.LocationLower < right.Entry.LocationLower
    end)
    return matches
end

function Poncho:Search(query)
    local items = {}
    for _, match in ipairs(self:_Search(query)) do items[#items + 1] = match.Entry.Widget end
    return items
end

function Poncho:OpenCommandPalette(options)
    options = type(options) == "table" and options or {}
    local active = self.Popup.Active
    if active and active.Kind == "CommandPalette" then
        active:Close()
        return nil
    end
    if not options.Anchor and not options.InputParent and self.Windows[#self.Windows] then return self.Windows[#self.Windows]:OpenSearch() end
    local anchor = options.Anchor
    local icon = options.Icon
    local owner = options.Owner or self
    local library = self
    local inline = options.InputParent
    local width = Util.Clamp(Util.Finite(options.Width, 400), 80, 480)
    local popupAnchor = inline or anchor
    local position = options.Position
    if not position and not anchor then position = Vector2.new(math.max(6, (self.Layer.AbsoluteSize.X - 400) / 2), math.max(6, self.Layer.AbsoluteSize.Y * 0.2)) end
    local function rotate(rotation, duration)
        if not icon then return end
        pcall(function()
            self.Animation:Cancel(icon, "Rotation")
            if self.Flags.DisableAnimations then icon.Rotation = 0
            else self.Animation:Tween(icon, duration, {Rotation = rotation}, Enum.EasingStyle.Quint) end
        end)
    end
    if not self.Visible then self:SetVisible(true) end
    local record = self.Popup:Open(owner, popupAnchor, Vector2.new(width, 80), function(content, scope, popup)
        content.Position = UDim2.fromOffset(12, 12)
        content.Size = UDim2.new(1, -24, 1, -24)
        local input = self.Layout:Text(inline or content, "", {Class = "TextBox", Name = "Search", Role = "TextStrong", Size = 14})
        popup.Input = input
        input.PlaceholderText = "Find a control..."
        input.Size = UDim2.new(1, 0, 0, 34)
        input.BackgroundTransparency = 0
        self.Theme:Bind(input, "Window", "BackgroundColor3")
        self.Layout:Round(input)
        Util.Create("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, input)
        if inline then
            input.Size = UDim2.fromScale(1, 1)
            input.BackgroundTransparency = 1
            scope:Give(function() self:_DisposeTree(input) end)
        end
        local list = Util.Create("ScrollingFrame", {Name = "Results", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42), AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3}, content)
        if inline then list.Position = UDim2.fromOffset(0, 0); list.Size = UDim2.fromScale(1, 1) end
        Util.Create("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, list)
        function popup:ActivateResult(index)
            if not self.Opened or self.Destroyed then return false end
            local match = type(index) == "number" and self.Results and self.Results[index]
            if not match then return false end
            self:Close(true)
            return library:FocusWidget(match.Entry.Widget)
        end
        local rows = Ownership.new(scope)
        local function refresh()
            rows:Destroy(); rows = Ownership.new(scope)
            for _, child in ipairs(list:GetChildren()) do if child:IsA("GuiObject") then self:_DisposeTree(child) end end
            local matches = self:_Search(input.Text)
            popup.Results = matches
            local typed = input.Text:find("%S") ~= nil
            popup.Root.Visible = not inline or typed
            local height = not typed and 80 or (inline and 20 or 62) + math.max(1, math.min(#matches, 6)) * 48
            popup:Resize(Vector2.new(width, height), popup.Built)
            if not input.Text:find("%S") then return end
            if #matches == 0 then
                local empty = self.Layout:Text(list, "NO RESULTS", {Name = "NoResults", Role = "TextMuted", Size = 11, Align = Enum.TextXAlignment.Center})
                empty.Size = UDim2.new(1, -6, 0, 30)
                return
            end
            for index, match in ipairs(matches) do
                if index > 100 then break end
                local entry = match.Entry
                local button = self.Layout:Button(list, "", rows, {Name = "Result", Align = Enum.TextXAlignment.Left, Padding = 0})
                button.LayoutOrder = index
                button.Size = UDim2.new(1, -6, 0, 44)
                local name = self.Layout:Text(button, entry.Name, {Name = "Name", Role = "TextStrong", Size = 12, ZIndex = 2})
                name.Position = UDim2.fromOffset(9, 3)
                name.Size = UDim2.new(1, -18, 0, 19)
                local location = self.Layout:Text(button, #self.Windows > 1 and entry.Location or entry.ShortLocation, {Name = "Location", Role = "TextMuted", Size = 11, ZIndex = 2})
                location.Position = UDim2.fromOffset(9, 21)
                location.Size = UDim2.new(1, -18, 0, 16)
                rows:Give(button.Activated:Connect(function() popup:ActivateResult(index) end))
            end
        end
        scope:Give(input:GetPropertyChangedSignal("Text"):Connect(refresh))
        refresh(); input:CaptureFocus()
    end, {Name = "CommandPalette", Kind = "CommandPalette", Position = position, HitArea = anchor, Align = "End", Gap = 14, OpeningScale = 0.96, OpeningRotation = inline and 0 or 2, OnClosing = function() rotate(0, 0.1); invoke(self, options.OnClosing) end})
    if record then rotate(-45, 0.12) end
    return record
end

function Poncho:_Extra(kind, ...)
    assert(not self.Unloading, "library is unloaded")
    local handle, reason = require("Extras")[kind](self, ...)
    if not handle then return nil, reason end
    return self.Owner:Give(handle)
end

function Poncho:SetCursor(options)
    self.Owner:Clean("cursor-overlay")
    if options == false then return nil end
    local handle, reason = self:_Extra("Cursor", options)
    if handle then self.Owner:Give(handle, "cursor-overlay") end
    return handle, reason
end

function Poncho:CreateWatermark(options) return self:_Extra("Watermark", options) end
function Poncho:CreateKeybindList(options) return self:_Extra("KeybindList", options) end
function Poncho:CreateDevTools(tab, options) return self:_Extra("DevTools", tab, options) end
function Poncho:CreateImage(parent, options) return self:_Extra("Image", parent, options) end
function Poncho:CreateAudio(options) return self:_Extra("Audio", options) end
function Poncho:CreateViewport(parent, options) return self:_Extra("Viewport", parent, options) end

function Poncho:CreateSettings(tab)
    return require("Settings")(self, tab)
end

function Poncho:Animate(target, goals, duration, options)
    options = options or {}
    return self.Animation:Tween(target, duration, goals, options.Style, options.Direction)
end

function Poncho:Sequence(steps) return self.Animation:Sequence(steps) end
function Poncho:Spring(target, property, value, options) return self.Animation:Spring(target, property, value, options) end
function Poncho:Parallax(target, options) return self.Animation:Parallax(target, options) end
function Poncho:Orbit(viewport, model, options) return self.Animation:OrbitViewport(viewport, model, options) end

function Poncho:Capabilities()
    return self.Native:Snapshot()
end

function Poncho:Asset(path)
    return self.Native:Asset(path)
end

function Poncho:Snapshot()
    local visible = {}
    for index, window in ipairs(self.Windows) do visible[index] = window.Visible end
    return {Name = self.Name, Version = Poncho.Version, Windows = #self.Windows, Widgets = #self.Widgets, Flags = Util.Copy(self.Loaded), Visible = visible, Pinned = #self.Pinned, Popups = #self.Popups, Bindings = #self.Input.Binds, ThemeBindings = #self.Theme.Bindings, Runtime = self.Runtime:Snapshot(), Errors = Util.Copy(self.Errors), Unloaded = self.Unloading}
end

function Poncho:Unload()
    if self.Unloading then return end
    if self.Config and self.Theme and self.Input then
        local ok, detail = xpcall(function() self:SaveConfig() end, debug.traceback)
        if not ok then self:_Error(detail) end
    end
    self.Unloading = true
    self.Owner:Destroy()
    table.clear(self.Windows); table.clear(self.Widgets); table.clear(self.WidgetSet); table.clear(self.FlagWidgets); table.clear(self.Pinned); table.clear(self.SearchEntries); table.clear(self.SearchIndex)
    self.RainConnection = nil; self.RainLayer = nil; self.Intro = nil
    if self.SessionKey and self.Environment[self.SessionKey] == self then self.Environment[self.SessionKey] = nil end
end

Poncho.newLibrary = Poncho.new
return Poncho
end
__factories['Extras'] = function(require)
local Util = require("Util")
local Ownership = require("Ownership")

local Extras = {}

local function report(library, detail)
    if library and type(library._Error) == "function" then
        pcall(library._Error, library, tostring(detail))
    end
end

local function makeScope(library)
    if library and type(library.CreateScope) == "function" then
        return library:CreateScope()
    end
    return Ownership.new(library and library.Owner)
end

local function dispose(library, root)
    if not root then return end
    if library and type(library._DisposeTree) == "function" then
        local ok = pcall(library._DisposeTree, library, root)
        if ok then return end
    end
    pcall(function() root:Destroy() end)
end

local function ownedHandle(library, root)
    local scope = makeScope(library)
    local handle = {Library = library, Root = root, Scope = scope, Destroyed = false}
    scope:Give(function() dispose(library, root) end, "root")
    scope:Give(function() handle.Destroyed = true end, "state")
    function handle:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true
        self.Scope:Destroy()
    end
    return handle
end

local function isInstance(value)
    return typeof(value) == "Instance"
end

local function isA(value, className)
    if not isInstance(value) then return false end
    local ok, result = pcall(function() return value:IsA(className) end)
    return ok and result == true
end

local function theme(library, role, fallback)
    if library and library.Theme and type(library.Theme.Get) == "function" then
        local ok, value = pcall(library.Theme.Get, library.Theme, role)
        if ok then return value end
    end
    return fallback
end

local function bindTheme(library, instance, role, property)
    if library and library.Theme and type(library.Theme.Bind) == "function" then
        pcall(library.Theme.Bind, library.Theme, instance, role, property)
    end
end

local function connectSignal(scope, signal, callback, key)
    if signal == nil then return nil end
    local ok, connection = pcall(function()
        if type(signal) == "function" then return signal(callback) end
        return signal:Connect(callback)
    end)
    if ok and connection then return scope:Give(connection, key) end
    return nil
end

local function followVisibility(library, scope, callback)
    local signals = library and library.Signals
    return connectSignal(scope, signals and signals.VisibilityChanged, callback)
end

local function inputService()
    local ok, service = pcall(function() return game:GetService("UserInputService") end)
    return ok and service or nil
end

local function clampNumber(value, fallback, minimum, maximum)
    local numeric = Util.Finite(value, fallback)
    return Util.Clamp(numeric, minimum, maximum)
end

local function setProperty(instance, property, value)
    return pcall(function() instance[property] = value end)
end

local function getProperty(instance, property)
    local ok, value = pcall(function() return instance[property] end)
    return ok and value or nil
end

local function visible(library)
    return not library or library.Visible ~= false
end

local positionNames = {topleft = true, top = true, topright = true, left = true, center = true, right = true, bottomleft = true, bottom = true, bottomright = true}

local function screenBounds(parent)
    local position = getProperty(parent, "AbsolutePosition")
    local size = getProperty(parent, "AbsoluteSize")
    if typeof(position) ~= "Vector2" or typeof(size) ~= "Vector2" then return nil end
    local viewportSize
    pcall(function() viewportSize = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize end)
    if typeof(viewportSize) == "Vector2" and viewportSize.X > 0 and viewportSize.Y > 0 then
        return {left = 0, top = 0, right = viewportSize.X, bottom = viewportSize.Y}
    end
    return {left = math.max(0, position.X), top = math.max(0, position.Y), right = position.X + size.X, bottom = position.Y + size.Y}
end

local function guiRect(root)
    local position = getProperty(root, "AbsolutePosition")
    local size = getProperty(root, "AbsoluteSize")
    if typeof(position) ~= "Vector2" or typeof(size) ~= "Vector2" then return nil end
    return {left = position.X, top = position.Y, right = position.X + size.X, bottom = position.Y + size.Y}
end

local function containsRect(outer, inner, margin)
    margin = margin or 0
    return inner.left >= outer.left + margin and inner.top >= outer.top + margin and inner.right <= outer.right - margin and inner.bottom <= outer.bottom - margin
end

local function overlapsRect(left, right, gap)
    gap = gap or 0
    return left.left < right.right + gap and right.left < left.right + gap and left.top < right.bottom + gap and right.top < left.bottom + gap
end

local function applyPosition(root, position)
    if typeof(position) == "UDim2" then
        root.AnchorPoint = Vector2.new(0, 0)
        root.Position = position
        return true
    end
    local key = type(position) == "string" and position:lower():gsub("[%s_%-]", "") or "topleft"
    local positions = {
        topleft = {Vector2.new(0, 0), 0, 0},
        top = {Vector2.new(0.5, 0), 0.5, 0},
        topright = {Vector2.new(1, 0), 1, 0},
        left = {Vector2.new(0, 0.5), 0, 0.5},
        center = {Vector2.new(0.5, 0.5), 0.5, 0.5},
        right = {Vector2.new(1, 0.5), 1, 0.5},
        bottomleft = {Vector2.new(0, 1), 0, 1},
        bottom = {Vector2.new(0.5, 1), 0.5, 1},
        bottomright = {Vector2.new(1, 1), 1, 1},
    }
    local value = positions[key]
    if not value then return false, "unknown position" end
    local parent = root.Parent
    local parentPosition = parent and getProperty(parent, "AbsolutePosition") or Vector2.new(0, 0)
    local parentSize = parent and getProperty(parent, "AbsoluteSize") or Vector2.new(0, 0)
    if typeof(parentPosition) ~= "Vector2" then parentPosition = Vector2.new(0, 0) end
    if typeof(parentSize) ~= "Vector2" then parentSize = Vector2.new(0, 0) end
    local bounds = screenBounds(parent) or {left = parentPosition.X, top = parentPosition.Y, right = parentPosition.X + parentSize.X, bottom = parentPosition.Y + parentSize.Y}
    local horizontal = value[2] == 0 and bounds.left + 12 or value[2] == 1 and bounds.right - 12 or (bounds.left + bounds.right) * 0.5
    local vertical = value[3] == 0 and bounds.top + 12 or value[3] == 1 and bounds.bottom - 12 or (bounds.top + bounds.bottom) * 0.5
    local anchor = value[1]
    root.AnchorPoint = anchor
    root.Position = UDim2.fromOffset(horizontal - parentPosition.X, vertical - parentPosition.Y)
    return true
end

local function floatingCandidates(preferred)
    local candidates, seen = {}, {}
    if preferred ~= nil and typeof(preferred) ~= "UDim2" and (type(preferred) ~= "string" or not positionNames[preferred:lower():gsub("[%s_%-]", "")]) then return candidates end
    local function add(value)
        local key = type(value) == "string" and value:lower():gsub("[%s_%-]", "") or tostring(value)
        if not seen[key] then seen[key] = true; candidates[#candidates + 1] = value end
    end
    if preferred ~= nil then add(preferred) end
    for _, value in ipairs({"TopRight", "TopLeft", "BottomRight", "BottomLeft", "Right", "Left", "Top", "Bottom", "Center"}) do add(value) end
    return candidates
end

local function overlapsWindow(library, rect)
    for _, window in ipairs(library.Windows or {}) do
        if window and not window.Destroyed then
            local target
            if window.Minimized then
                if window.RestoreHandle and window.RestoreHandle.Visible then target = window.RestoreHandle end
            elseif window.Visible and window.Root and window.Root.Visible then
                target = window.Root
            end
            local windowRect = target and guiRect(target)
            if windowRect and overlapsRect(rect, windowRect, 8) then return true end
        end
    end
    return false
end

local function overlapsFloating(library, handle, rect)
    for _, other in ipairs(library.FloatingExtras or {}) do
        if other ~= handle and not other.Destroyed and other.Root and other.Root.Visible then
            local otherRect = guiRect(other.Root)
            if otherRect and overlapsRect(rect, otherRect, 8) then return true end
        end
    end
    return false
end

local function connectFloatingGeometry(handle, window)
    local root = window and window.Root
    if not root then return end
    for _, property in ipairs({"AbsolutePosition", "AbsoluteSize", "Visible"}) do
        local ok, signal = pcall(function() return root:GetPropertyChangedSignal(property) end)
        if ok then
            connectSignal(handle.PlacementScope, signal, function()
                handle:RefreshPlacement()
                if handle._ApplyVisibility then handle:_ApplyVisibility() end
            end)
        end
    end
end

local function registerFloating(library, handle, options)
    options = type(options) == "table" and options or {}
    library.FloatingExtras = library.FloatingExtras or {}
    library.FloatingExtras[#library.FloatingExtras + 1] = handle
    local root = handle.Root
    handle.PreferredPosition = options.Position or handle.PreferredPosition or "TopLeft"
    handle.PlacementBlocked = #floatingCandidates(handle.PreferredPosition) == 0
    handle.PlacementScope = Ownership.new(handle.Scope)
    handle._WatchWindows = function(self)
        local windows = library.Windows or {}
        local changed = #windows ~= #(self.WatchedWindows or {})
        if not changed then
            for index, window in ipairs(windows) do
                if self.WatchedWindows[index] ~= window then changed = true; break end
            end
        end
        if not changed then return end
        self.PlacementScope:Destroy()
        self.PlacementScope = Ownership.new(self.Scope)
        self.WatchedWindows = table.clone(windows)
        for _, window in ipairs(windows) do connectFloatingGeometry(self, window) end
    end
    function handle:RefreshPlacement(position)
        if self.Destroyed then return false, "overlay is destroyed" end
        self:_WatchWindows()
        local preferred = position or self.PreferredPosition
        local candidates = floatingCandidates(preferred)
        if #candidates == 0 then return false, "unknown position" end
        if position ~= nil then self.PreferredPosition = position end
        if root.Parent ~= library.Layer then
            local ok, reason = applyPosition(root, preferred)
            self.PlacementBlocked = not ok
            return ok, reason
        end
        local safe = screenBounds(library.Layer)
        if not safe then self.PlacementBlocked = true; return false, "viewport bounds are unavailable" end
        for _, candidate in ipairs(candidates) do
            local positioned = applyPosition(root, candidate)
            local rect = positioned and guiRect(root)
            if rect and containsRect(safe, rect, 8) and not overlapsWindow(library, rect) and not overlapsFloating(library, self, rect) then
                self.PreferredPosition = position or self.PreferredPosition
                self.Position = candidate
                self.PlacementBlocked = false
                return true
            end
        end
        self.PlacementBlocked = true
        return false, "no screen space outside the visible windows"
    end
    connectSignal(handle.Scope, library.Layer:GetPropertyChangedSignal("AbsoluteSize"), function()
        handle:RefreshPlacement()
        if handle._ApplyVisibility then handle:_ApplyVisibility() end
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(handle) end
    end, "floating-viewport")
    handle.Scope:Give(function()
        local index = table.find(library.FloatingExtras, handle)
        if index then table.remove(library.FloatingExtras, index) end
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(handle) end
    end, "floating-registry")
    handle:RefreshPlacement()
    return handle.PlacementBlocked == false
end

local function ownedTarget(library, target)
    if not target or not library or not library.Layer then return false end
    local ok, result = pcall(function()
        return target == library.Layer or target:IsDescendantOf(library.Layer)
    end)
    return ok and result == true
end

local function canInteract(library, target, point)
    if not target or not point or not ownedTarget(library, target) or not Util.Visible(target) or not Util.Contains(target, point) then return false end
    if type(library.CanInteract) == "function" then
        local ok, result = pcall(library.CanInteract, library, target, point)
        if ok then return result == true end
    end
    return true
end

function Extras.Cursor(library, options)
    options = type(options) == "table" and options or {}
    local parent = library.CursorLayer or library.TooltipLayer or library.Layer
    local root = Util.Create("Frame", {
        Name = options.Name or "OwnedCursor",
        Active = false,
        Selectable = false,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 0),
        Size = UDim2.fromOffset(18, 22),
        Visible = false,
        ZIndex = math.max(100, math.floor(clampNumber(options.ZIndex, 100, 100, 1000))),
    }, parent)
    for row = 0, 12 do
        local width = math.max(2, math.floor(row * 0.72) + 2)
        Util.Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0),
            Position = UDim2.fromOffset(0, row),
            Size = UDim2.fromOffset(width + 2, 2),
            ZIndex = root.ZIndex,
        }, root)
        if row > 1 then
            Util.Create("Frame", {
                BackgroundColor3 = Color3.new(1, 1, 1),
                Position = UDim2.fromOffset(1, row),
                Size = UDim2.fromOffset(math.max(1, width - 1), 1),
                ZIndex = root.ZIndex + 1,
            }, root)
        end
    end
    local handle = ownedHandle(library, root)
    handle.Enabled = options.Visible ~= false
    handle.Input = inputService()
    handle.MouseIconCaptured = false
    handle.MouseIconEnabled = nil

    function handle:_RestoreMouseIcon()
        if not self.MouseIconCaptured then return end
        if self.Input then setProperty(self.Input, "MouseIconEnabled", self.MouseIconEnabled) end
        self.MouseIconCaptured = false
        self.MouseIconEnabled = nil
    end

    function handle:_HideNativeCursor()
        if self.MouseIconCaptured or not self.Input then return end
        local previous = getProperty(self.Input, "MouseIconEnabled")
        if type(previous) ~= "boolean" then return end
        if setProperty(self.Input, "MouseIconEnabled", false) then
            self.MouseIconCaptured = true
            self.MouseIconEnabled = previous
        end
    end

    function handle:Update(point)
        if self.Destroyed then return false, "cursor is destroyed" end
        if typeof(point) ~= "Vector2" then return false, "expected pointer position" end
        local parentPosition = root.Parent and getProperty(root.Parent, "AbsolutePosition") or Vector2.new(0, 0)
        if typeof(parentPosition) ~= "Vector2" then parentPosition = Vector2.new(0, 0) end
        root.Position = UDim2.fromOffset(point.X - parentPosition.X, point.Y - parentPosition.Y)
        local show = self.Enabled and visible(library)
        root.Visible = show
        if show then self:_HideNativeCursor() else self:_RestoreMouseIcon() end
        return show
    end

    function handle:_UpdateFromMouse()
        local point
        if type(library.PointerPosition) == "function" then
            local resolved, value = pcall(library.PointerPosition, library)
            if resolved and typeof(value) == "Vector2" then point = value end
        end
        if not point and self.Input then
            local resolved, value = pcall(function() return self.Input:GetMouseLocation() end)
            if resolved and typeof(value) == "Vector2" then point = value end
        end
        if point then self:Update(point) end
    end

    function handle:SetVisible(enabled)
        if self.Destroyed then return false, "cursor is destroyed" end
        self.Enabled = enabled == true
        if not self.Enabled then
            root.Visible = false
            self:_RestoreMouseIcon()
        else
            self:_UpdateFromMouse()
        end
        return true
    end

    if handle.Input then
        connectSignal(handle.Scope, handle.Input.InputChanged, function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement then
                handle:_UpdateFromMouse()
            end
        end)
        connectSignal(handle.Scope, handle.Input.WindowFocusReleased, function()
            root.Visible = false
            handle:_RestoreMouseIcon()
        end)
        connectSignal(handle.Scope, handle.Input.WindowFocused, function()
            if handle.Enabled and visible(library) then handle:_UpdateFromMouse() end
        end)
    end
    followVisibility(library, handle.Scope, function(isVisible)
        if not isVisible then
            root.Visible = false
            handle:_RestoreMouseIcon()
        elseif handle.Enabled then
            handle:_UpdateFromMouse()
        end
    end)
    handle.Scope:Give(function() handle:_RestoreMouseIcon() end, "cursor-icon")
    handle:_UpdateFromMouse()
    return handle
end

function Extras.Watermark(library, options)
    options = type(options) == "table" and options or {}
    local root = Util.Create("Frame", {
        Name = options.Name or "Watermark",
        BackgroundColor3 = theme(library, "SurfaceRaised", Color3.fromRGB(28, 28, 32)),
        BackgroundTransparency = options.BackgroundTransparency == nil and 0.12 or clampNumber(options.BackgroundTransparency, 0.12, 0, 1),
        Size = UDim2.fromOffset(180, 28),
        Visible = false,
        ZIndex = options.ZIndex or 60,
    }, library.Layer)
    bindTheme(library, root, "SurfaceRaised", "BackgroundColor3")
    if library.Layout then
        library.Layout:Round(root, options.Radius or 7)
        library.Layout:Stroke(root, "Stroke", 0.55)
    end
    local label = library.Layout:Text(root, "", {Name = "Text", Role = "TextStrong", Size = options.TextSize or 12, ZIndex = root.ZIndex + 1})
    label.Position = UDim2.fromOffset(9, 0)
    label.Size = UDim2.new(1, -18, 1, 0)
    local handle = ownedHandle(library, root)
    handle.Label = label
    handle.Brand = tostring(options.Brand or library.Name or "Poncho")
    handle.Version = options.Version ~= nil and tostring(options.Version) or ""
    handle.Text = options.Text
    handle.Enabled = options.Visible ~= false

    function handle:_Compose()
        if self.Text ~= nil then return tostring(self.Text) end
        if self.Version == "" then return self.Brand end
        return self.Brand .. "  •  " .. self.Version
    end

    function handle:_ApplyVisibility()
        root.Visible = self.Enabled and visible(library) and not self.PlacementBlocked
    end

    function handle:Refresh()
        if self.Destroyed then return false, "watermark is destroyed" end
        label.Text = self:_Compose()
        local width = 180
        if library.Layout and type(library.Layout.Measure) == "function" then
            local ok, measured = pcall(library.Layout.Measure, library.Layout, label.Text, label.TextSize)
            if ok then width = Util.Clamp(math.ceil(measured) + 22, 90, 360) end
        end
        root.Size = UDim2.fromOffset(width, options.Height or 28)
        self:RefreshPlacement()
        self:_ApplyVisibility()
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(self) end
        return true
    end

    function handle:SetText(text)
        if text ~= nil and type(text) ~= "string" then return false, "watermark text must be a string" end
        self.Text = text
        return self:Refresh()
    end

    function handle:SetBrand(brand)
        if type(brand) ~= "string" or brand == "" then return false, "watermark brand must be a nonempty string" end
        self.Brand = brand
        return self:Refresh()
    end

    function handle:SetVersion(version)
        if version ~= nil and type(version) ~= "string" and type(version) ~= "number" then return false, "watermark version must be text or a number" end
        self.Version = version == nil and "" or tostring(version)
        return self:Refresh()
    end

    function handle:SetPosition(position)
        local ok, reason = self:RefreshPlacement(position)
        self:_ApplyVisibility()
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(self) end
        return ok, reason
    end

    function handle:SetVisible(enabled)
        if self.Destroyed then return false, "watermark is destroyed" end
        self.Enabled = enabled == true
        self:_ApplyVisibility()
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(self) end
        return true
    end

    registerFloating(library, handle, options)
    local positioned, reason = handle:RefreshPlacement(options.Position or "TopLeft")
    if not positioned then report(library, reason) end
    handle:Refresh()
    followVisibility(library, handle.Scope, function() handle:Refresh() end)
    return handle
end

local function bindingRows(library)
    local rows = {}
    for _, widget in ipairs(library.Widgets or {}) do
        local kind = widget.Kind
        local handle = widget.BindingConnection
        local record = handle and handle.Record
        if not widget.Destroyed and widget.Enabled ~= false and (kind == "Toggle" or kind == "Keybind") and type(record) == "table" and record.Active == true then
            local binding = record.Binding
            local mode = record.Mode or widget.BindingMode or "Toggle"
            local active = record.ActiveState == true
            if type(handle.GetState) == "function" then
                local ok, state = pcall(handle.GetState, handle)
                if ok then active = state == true end
            end
            if binding ~= nil or (mode == "Always" and active) then
                local key = "None"
                if library.Input and type(library.Input.Label) == "function" then
                    local ok, label = pcall(library.Input.Label, library.Input, binding)
                    if ok and type(label) == "string" then key = label end
                end
                rows[#rows + 1] = {
                    Widget = widget,
                    Name = tostring(widget.Name or kind),
                    Key = key,
                    Mode = mode,
                    Active = active,
                }
            end
        end
    end
    table.sort(rows, function(left, right)
        if left.Name ~= right.Name then return left.Name:lower() < right.Name:lower() end
        return left.Key < right.Key
    end)
    return rows
end

function Extras.KeybindList(library, options)
    options = type(options) == "table" and options or {}
    local root = Util.Create("Frame", {
        Name = options.Name or "KeybindList",
        BackgroundColor3 = theme(library, "SurfaceRaised", Color3.fromRGB(28, 28, 32)),
        BackgroundTransparency = options.BackgroundTransparency == nil and 0.08 or clampNumber(options.BackgroundTransparency, 0.08, 0, 1),
        Size = UDim2.fromOffset(clampNumber(options.Width, 220, 120, 420), 30),
        Visible = false,
        ZIndex = options.ZIndex or 55,
    }, library.Layer)
    bindTheme(library, root, "SurfaceRaised", "BackgroundColor3")
    if library.Layout then
        library.Layout:Round(root, options.Radius or 7)
        library.Layout:Stroke(root, "Stroke", 0.55)
    end
    local title = library.Layout:Text(root, options.Title or "KEYBINDS", {Name = "Title", Role = "TextMuted", Size = 10, ZIndex = root.ZIndex + 1})
    title.Position = UDim2.fromOffset(10, 5)
    title.Size = UDim2.new(1, -20, 0, 16)
    local body = Util.Create("Frame", {Name = "Rows", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 24), Size = UDim2.new(1, -16, 1, -30), ZIndex = root.ZIndex + 1}, root)
    local handle = ownedHandle(library, root)
    handle.Body = body
    handle.Enabled = options.Visible ~= false
    handle.PollInterval = clampNumber(options.PollInterval, 0.65, 0.25, 4)
    handle.Rows = {}
    handle.WatchScope = Ownership.new(handle.Scope)
    registerFloating(library, handle, options)

    function handle:Snapshot()
        local copy = {}
        for index, row in ipairs(self.Rows) do
            copy[index] = {Widget = row.Widget, Name = row.Name, Key = row.Key, Mode = row.Mode, Active = row.Active}
        end
        return copy
    end

    function handle:_WatchRows()
        self.WatchScope:Destroy()
        self.WatchScope = Ownership.new(self.Scope)
        for _, row in ipairs(self.Rows) do
            local widget = row.Widget
            if widget.Changed then connectSignal(self.WatchScope, widget.Changed, function() self:Refresh() end) end
            if widget.Activated then connectSignal(self.WatchScope, widget.Activated, function() self:Refresh() end) end
        end
    end

    function handle:_ScheduleRefresh()
        self.Scope:Clean("keybind-refresh")
        if self.Destroyed or not self.Enabled or not visible(library) or not library.Runtime then return end
        local ticket = library.Runtime:Delay(self.PollInterval, function()
            if self.Destroyed or not self.Enabled or not visible(library) then return end
            self:Refresh(false)
            self:_ScheduleRefresh()
        end)
        self.Scope:Give(ticket, "keybind-refresh")
    end

    function handle:_ApplyVisibility()
        root.Visible = self.Enabled and visible(library) and #self.Rows > 0 and not self.PlacementBlocked
    end

    function handle:Refresh(schedule)
        if self.Destroyed then return false, "keybind list is destroyed" end
        self.Rows = bindingRows(library)
        for _, child in ipairs(body:GetChildren()) do dispose(library, child) end
        local rowHeight, rowGap = 34, 4
        for index, row in ipairs(self.Rows) do
            local top = (index - 1) * (rowHeight + rowGap)
            local rowRoot = Util.Create("Frame", {
                Name = row.Name,
                BackgroundColor3 = theme(library, row.Active and "SurfaceHover" or "Surface", Color3.fromRGB(24, 24, 28)),
                BackgroundTransparency = row.Active and 0.04 or 0.18,
                Position = UDim2.fromOffset(0, top),
                Size = UDim2.new(1, 0, 0, rowHeight),
                ZIndex = root.ZIndex + 1,
            }, body)
            bindTheme(library, rowRoot, row.Active and "SurfaceHover" or "Surface", "BackgroundColor3")
            if library.Layout then
                library.Layout:Round(rowRoot, 5)
                library.Layout:Stroke(rowRoot, "Stroke", 0.78)
            end
            local indicator = Util.Create("Frame", {
                Name = "Indicator",
                BackgroundColor3 = theme(library, row.Active and "Accent" or "TextMuted", Color3.fromRGB(150, 150, 160)),
                BackgroundTransparency = row.Active and 0 or 0.45,
                Position = UDim2.fromOffset(0, 7),
                Size = UDim2.fromOffset(2, rowHeight - 14),
                ZIndex = rowRoot.ZIndex + 1,
            }, rowRoot)
            bindTheme(library, indicator, row.Active and "Accent" or "TextMuted", "BackgroundColor3")
            local name = library.Layout:Text(rowRoot, row.Name, {Name = "Name", Role = row.Active and "TextStrong" or "Text", Size = 11, ZIndex = rowRoot.ZIndex + 1})
            name.Position = UDim2.fromOffset(9, 3)
            name.Size = UDim2.new(1, -102, 0, 16)
            local mode = library.Layout:Text(rowRoot, string.upper(tostring(row.Mode)), {Name = "Mode", Role = "TextMuted", Size = 9, ZIndex = rowRoot.ZIndex + 1})
            mode.Position = UDim2.fromOffset(9, 17)
            mode.Size = UDim2.new(1, -102, 0, 14)
            local key = library.Layout:Text(rowRoot, row.Key, {Name = "Key", Role = "TextStrong", Size = 9, Align = Enum.TextXAlignment.Center, ZIndex = rowRoot.ZIndex + 2})
            key.BackgroundColor3 = theme(library, "SurfaceRaised", Color3.fromRGB(32, 32, 36))
            key.BackgroundTransparency = 0.08
            key.Position = UDim2.new(1, -88, 0.5, -11)
            key.Size = UDim2.fromOffset(48, 22)
            bindTheme(library, key, "SurfaceRaised", "BackgroundColor3")
            if library.Layout then
                library.Layout:Round(key, 4)
                library.Layout:Stroke(key, "Stroke", 0.72)
            end
            local state = library.Layout:Text(rowRoot, row.Active and "ON" or "OFF", {Name = "State", Role = row.Active and "Accent" or "TextMuted", Size = 9, Align = Enum.TextXAlignment.Center, ZIndex = rowRoot.ZIndex + 1})
            state.Position = UDim2.new(1, -37, 0.5, -10)
            state.Size = UDim2.fromOffset(32, 20)
        end
        root.Size = UDim2.fromOffset(root.Size.X.Offset, 34 + #self.Rows * rowHeight + math.max(0, #self.Rows - 1) * rowGap)
        self:RefreshPlacement()
        self:_ApplyVisibility()
        self:_WatchRows()
        if schedule ~= false then self:_ScheduleRefresh() end
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(self) end
        return true
    end

    function handle:SetPosition(position)
        local ok, reason = self:RefreshPlacement(position)
        self:_ApplyVisibility()
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(self) end
        return ok, reason
    end

    function handle:SetVisible(enabled)
        if self.Destroyed then return false, "keybind list is destroyed" end
        self.Enabled = enabled == true
        if self.Enabled then return self:Refresh() end
        self:_ApplyVisibility()
        self.Scope:Clean("keybind-refresh")
        if type(library._RefreshFloatingExtras) == "function" then library:_RefreshFloatingExtras(self) end
        return true
    end

    if library.Changed then connectSignal(handle.Scope, library.Changed, function() handle:Refresh() end) end
    if library.StateChanged then connectSignal(handle.Scope, library.StateChanged, function() handle:Refresh() end) end
    followVisibility(library, handle.Scope, function() handle:Refresh() end)
    handle:Refresh()
    return handle
end

local function boundedText(value, maximum)
    local text = tostring(value)
    maximum = maximum or 72
    if #text > maximum then return text:sub(1, maximum - 1) .. "…" end
    return text
end

local function publicCapabilities(library)
    local result = {}
    if type(library.Capabilities) == "function" then
        local ok, caps = pcall(library.Capabilities, library)
        if ok and type(caps) == "table" then
            for name, value in pairs(caps) do
                if type(value) == "boolean" then result[name] = value end
            end
        end
    end
    return result
end

local function formatDiagnostics(report)
    local lines = {
        string.format("widgets %d   windows %d   popups %d", report.Widgets or 0, report.Windows or 0, report.Popups or 0),
        string.format("runtime %d jobs   layout %d binds", report.Runtime and report.Runtime.Jobs or 0, report.Layout and report.Layout.Bindings or 0),
    }
    local capNames = {}
    for name, enabled in pairs(report.Capabilities or {}) do if enabled then capNames[#capNames + 1] = name end end
    table.sort(capNames)
    lines[#lines + 1] = "caps: " .. (#capNames > 0 and table.concat(capNames, ", ") or "none")
    local flagNames = {}
    for name in pairs(report.Flags or {}) do flagNames[#flagNames + 1] = tostring(name) end
    table.sort(flagNames)
    local shown = {}
    for index, name in ipairs(flagNames) do
        if index > 8 then break end
        shown[#shown + 1] = name .. "=" .. boundedText(report.Flags[name], 28)
    end
    lines[#lines + 1] = "flags: " .. (#shown > 0 and table.concat(shown, "  ") or "none")
    if report.LastInspected then lines[#lines + 1] = "inspect: " .. report.LastInspected end
    if #(report.Errors or {}) > 0 then
        lines[#lines + 1] = "errors: " .. boundedText(report.Errors[#report.Errors], 120)
    else
        lines[#lines + 1] = "errors: none"
    end
    return table.concat(lines, "\n")
end

function Extras.DevTools(library, tab, options)
    options = type(options) == "table" and options or {}
    assert(tab and type(tab.Section) == "function", "DevTools requires a Poncho tab or subtab")
    local section = tab:Section({Name = options.Name or "Developer tools", Columns = 1, Collapsible = options.Collapsible ~= false})
    local scope = makeScope(library)
    local handle = {Library = library, Root = section.Root, Scope = scope, Section = section, NoConfig = true, Destroyed = false, Inspecting = false}
    section.Scope:Give(scope)
    scope:Give(function() handle.Destroyed = true end, "state")
    handle.Output = section:Label({Name = "Live diagnostics", Text = "", Height = options.Height or 112, NoConfig = true})
    handle.RefreshButton = section:Button({Name = "Refresh diagnostics", Text = "Refresh", NoConfig = true, Callback = function() handle:Refresh() end})
    handle.InspectToggle = section:Toggle({Name = "Inspect owned UI", Default = false, NoConfig = true, Callback = function(enabled) handle:_ApplyInspect(enabled) end})

    function handle:Refresh()
        if self.Destroyed then return false, "developer tools are destroyed" end
        local raw = {}
        if type(library.Snapshot) == "function" then
            local ok, snapshot = pcall(library.Snapshot, library)
            if ok and type(snapshot) == "table" then raw = snapshot end
        end
        local layout = {}
        if library.Layout and type(library.Layout.Snapshot) == "function" then
            local ok, snapshot = pcall(library.Layout.Snapshot, library.Layout)
            if ok and type(snapshot) == "table" then layout = snapshot end
        end
        local errors = raw.Errors or library.Errors or {}
        local boundedErrors = {}
        local start = math.max(1, #errors - 7)
        for index = start, #errors do boundedErrors[#boundedErrors + 1] = tostring(errors[index]) end
        self.Report = {
            Widgets = raw.Widgets or #(library.Widgets or {}),
            Windows = raw.Windows or #(library.Windows or {}),
            Popups = raw.Popups or #(library.Popups or {}),
            Runtime = raw.Runtime or {},
            Layout = layout,
            Errors = boundedErrors,
            Flags = raw.Flags or library.Loaded or {},
            Capabilities = publicCapabilities(library),
            LastInspected = self.LastInspected,
        }
        self.Output:Set(formatDiagnostics(self.Report), true)
        section:Refresh()
        return self.Report
    end

    function handle:_ApplyInspect(enabled)
        self.Inspecting = enabled == true
        scope:Clean("inspect-input")
        if not self.Inspecting then return true end
        local input = inputService()
        if not input then
            self.Inspecting = false
            return false, "input service unavailable"
        end
        connectSignal(scope, input.InputBegan, function(event, processed)
            if processed or not handle.Inspecting or event.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            local point = Vector2.new(event.Position.X, event.Position.Y)
            for index = #(library.Widgets or {}), 1, -1 do
                local widget = library.Widgets[index]
                if widget and not widget.Destroyed and widget.Root and canInteract(library, widget.Root, point) then
                    handle.LastInspected = tostring(widget.Kind or "Widget") .. " • " .. tostring(widget.Name or "unnamed")
                    if type(library.FocusWidget) == "function" then pcall(library.FocusWidget, library, widget) end
                    handle:Refresh()
                    break
                end
            end
        end, "inspect-input")
        return true
    end

    function handle:SetInspect(enabled)
        if self.Destroyed then return false, "developer tools are destroyed" end
        local ok, reason = self.InspectToggle:Set(enabled == true)
        if not ok then return false, reason end
        return true
    end

    function handle:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true
        scope:Destroy()
        if not section.Destroyed then section:Destroy() end
    end

    followVisibility(library, scope, function(isVisible)
        if not isVisible and handle.Inspecting then handle:SetInspect(false) end
    end)
    handle:Refresh()
    return handle
end

local function contentId(library, source, kind)
    if type(source) == "number" then
        if source ~= math.floor(source) or source <= 0 then return false, "asset ID must be a positive integer" end
        return true, "rbxassetid://" .. tostring(source)
    end
    if type(source) ~= "string" then return false, kind .. " source must be a Roblox asset ID or workspace-relative file" end
    source = source:match("^%s*(.-)%s*$")
    if source == "" then return false, kind .. " source is empty" end
    local numeric = source:match("^(%d+)$") or source:match("^rbxassetid://(%d+)$")
    if numeric then
        local value = tonumber(numeric)
        if not value or value <= 0 then return false, "asset ID must be a positive integer" end
        return true, "rbxassetid://" .. numeric
    end
    local lower = source:lower()
    local pathOnly = lower:match("^[^%?#]+") or lower
    if kind == "audio" and (lower:find("youtube.com", 1, true) or lower:find("youtu.be", 1, true) or pathOnly:match("%.html$") or pathOnly:match("%.htm$")) then
        return false, "YouTube and HTML pages are unsupported audio sources; use a Roblox audio asset or a permitted local audio file"
    end
    if lower:match("^https?://") then
        return false, "direct HTTPS " .. kind .. " URLs are unsupported; save the file in the executor workspace and pass its relative path"
    end
    if lower:find("://", 1, true) then return false, "remote " .. kind .. " URLs are unsupported" end
    local adapter = library.Adapter or library.Native
    if not adapter or type(adapter.Asset) ~= "function" then
        return false, "local " .. kind .. " assets require the executor local-asset API"
    end
    local ok, result = adapter:Asset(source)
    if not ok then return false, tostring(result) end
    return true, result
end

function Extras.Image(library, parent, options)
    options = type(options) == "table" and options or {}
    local height = math.floor(clampNumber(options.Height, 120, 24, 800))
    local root = Util.Create("Frame", {
        Name = options.Name or "ImagePreview",
        BackgroundColor3 = theme(library, "SurfaceRaised", Color3.fromRGB(28, 28, 32)),
        Size = UDim2.new(1, 0, 0, height),
        ClipsDescendants = true,
    }, parent or library.Layer)
    bindTheme(library, root, "SurfaceRaised", "BackgroundColor3")
    if library.Layout then
        library.Layout:Round(root, options.Radius or 7)
        library.Layout:Stroke(root, "Stroke", 0.55)
    end
    local image = Util.Create("ImageLabel", {
        Name = "Image",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -8, 1, -8),
        Position = UDim2.fromOffset(4, 4),
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
    }, root)
    local handle = ownedHandle(library, root)
    handle.Image = image
    handle.Height = height
    handle.NoConfig = true
    handle.Enabled = options.Visible ~= false

    function handle:Refresh()
        if self.Destroyed then return false, "image preview is destroyed" end
        root.Size = UDim2.new(1, 0, 0, self.Height)
        root.Visible = self.Enabled and visible(library)
        return true
    end

    function handle:SetVisible(enabled)
        if self.Destroyed then return false, "image preview is destroyed" end
        self.Enabled = enabled == true
        return self:Refresh()
    end

    function handle:SetSource(source)
        if self.Destroyed then return false, "image preview is destroyed" end
        local ok, result = contentId(library, source, "image")
        if not ok then self.LastError = result; return false, result end
        local assigned, detail = pcall(function()
            image.Image = result
            image.ImageTransparency = 0
        end)
        if not assigned then self.LastError = tostring(detail); return false, self.LastError end
        self.Source = source
        self.ContentId = result
        self.LastError = nil
        return true, result
    end

    handle.Load = handle.SetSource
    handle:Refresh()
    if options.Source ~= nil then handle:SetSource(options.Source) end
    followVisibility(library, handle.Scope, function() handle:Refresh() end)
    return handle
end

function Extras.Audio(library, options)
    options = type(options) == "table" and options or {}
    local root = Util.Create("Folder", {Name = options.Name or "AudioPreview"}, options.Parent or library.Gui or library.Layer)
    local sound = Util.Create("Sound", {
        Name = "Sound",
        Volume = clampNumber(options.Volume, 0.5, 0, 10),
        Looped = options.Looped == true,
        PlaybackSpeed = clampNumber(options.PlaybackSpeed, 1, 0.05, 4),
    }, root)
    local handle = ownedHandle(library, root)
    handle.Sound = sound
    handle.NoConfig = true

    function handle:Load(source)
        if self.Destroyed then return false, "audio preview is destroyed" end
        self:Stop()
        self.Source, self.ContentId = nil, nil
        setProperty(sound, "SoundId", "")
        local ok, result = contentId(library, source, "audio")
        if not ok then self.LastError = result; return false, result end
        local assigned, detail = pcall(function() sound.SoundId = result end)
        if not assigned then self.LastError = tostring(detail); return false, self.LastError end
        self.Source = source
        self.ContentId = result
        self.LastError = nil
        return true, result
    end

    handle.SetSource = handle.Load

    function handle:Play()
        if self.Destroyed then return false, "audio preview is destroyed" end
        if not visible(library) then return false, "show the interface before playing preview audio" end
        if not self.ContentId then return false, "load an audio asset before playback" end
        local ok, detail = pcall(function() sound:Play() end)
        return ok, ok and nil or tostring(detail)
    end

    function handle:Stop()
        if self.Destroyed then return false, "audio preview is destroyed" end
        local ok, detail = pcall(function() sound:Stop() end)
        return ok, ok and nil or tostring(detail)
    end

    function handle:SetVolume(value)
        if self.Destroyed then return false, "audio preview is destroyed" end
        local numeric = Util.Finite(value, nil)
        if not numeric then return false, "volume must be finite" end
        sound.Volume = Util.Clamp(numeric, 0, 10)
        return true
    end

    function handle:SetLooped(looped)
        if self.Destroyed then return false, "audio preview is destroyed" end
        if type(looped) ~= "boolean" then return false, "looped must be a boolean" end
        sound.Looped = looped
        return true
    end

    handle.Scope:Give(function() pcall(function() sound:Stop() end) end, "stop-audio")
    followVisibility(library, handle.Scope, function(shown) if not shown then handle:Stop() end end)
    if options.Source ~= nil then handle:Load(options.Source) end
    if options.Play == true and handle.ContentId then handle:Play() end
    return handle
end

local function resolvePreviewSource(source)
    if isA(source, "Player") then
        local character = getProperty(source, "Character")
        if not character then return false, "player has no Character to preview" end
        source = character
    end
    if isA(source, "Model") or isA(source, "BasePart") then return true, source end
    return false, "viewport source must be an explicit Player Character, Model, or BasePart"
end

local function copyVisualPart(source)
    local className = getProperty(source, "ClassName") or "Part"
    local created, part = pcall(function() return Instance.new(className) end)
    if not created or not isA(part, "BasePart") then part = Instance.new("Part") end
    for _, property in ipairs({"Name", "Size", "CFrame", "Color", "Material", "Transparency", "Reflectance", "CastShadow", "Shape", "MeshId", "TextureID", "TextureId", "VertexColor"}) do
        local value = getProperty(source, property)
        if value ~= nil then setProperty(part, property, value) end
    end
    return part
end

local function copyVisualNode(source, budget)
    if budget.Count >= budget.Maximum then return nil, "viewport source exceeds the " .. tostring(budget.Maximum) .. " descendant limit" end
    budget.Count += 1
    if isA(source, "Script") or isA(source, "LocalScript") or isA(source, "ModuleScript") then return nil end
    local target
    if isA(source, "BasePart") then
        target = copyVisualPart(source)
    elseif isA(source, "Model") or isA(source, "Folder") or isA(source, "Accessory") then
        target = Instance.new("Model")
        target.Name = tostring(getProperty(source, "Name") or "Model")
    elseif isA(source, "Decal") or isA(source, "Texture") or isA(source, "SpecialMesh") or isA(source, "SurfaceAppearance") then
        local className = getProperty(source, "ClassName")
        local created, copy = pcall(function() return Instance.new(className) end)
        if not created then return nil end
        target = copy
        target.Name = tostring(getProperty(source, "Name") or className)
        for _, property in ipairs({"Texture", "TextureId", "Color3", "Transparency", "Face", "Scale", "Offset", "VertexColor", "MeshId"}) do
            local value = getProperty(source, property)
            if value ~= nil then setProperty(target, property, value) end
        end
    else
        return nil
    end
    for _, child in ipairs(source:GetChildren()) do
        local copied, reason = copyVisualNode(child, budget)
        if reason then target:Destroy(); return nil, reason end
        if copied then copied.Parent = target end
    end
    return target
end

local function manualVisualClone(source, maximum)
    local copied, reason = copyVisualNode(source, {Count = 0, Maximum = maximum})
    if not copied then return false, reason or "viewport source could not be copied as a visual clone" end
    return true, copied
end

local function sanitizeClone(source, maximum)
    local count = 1
    local okCount, descendants = pcall(function() return source:GetDescendants() end)
    if okCount then count += #descendants end
    if count > maximum then return false, "viewport source exceeds the " .. tostring(maximum) .. " descendant limit" end
    local cloned, clone = pcall(function() return source:Clone() end)
    if not cloned or not clone then
        local copied, fallback = manualVisualClone(source, maximum)
        if not copied then
            return false, fallback or "viewport source could not be cloned; previews never alter its Archivable state"
        end
        clone = fallback
    end
    local cloneDescendants = clone:GetDescendants()
    if #cloneDescendants + 1 > maximum then
        clone:Destroy()
        return false, "viewport clone exceeds the " .. tostring(maximum) .. " descendant limit"
    end
    table.insert(cloneDescendants, 1, clone)
    for _, descendant in ipairs(cloneDescendants) do
        if isA(descendant, "Script") or isA(descendant, "LocalScript") or isA(descendant, "ModuleScript") then
            descendant:Destroy()
        elseif isA(descendant, "BasePart") then
            setProperty(descendant, "Anchored", true)
            setProperty(descendant, "CanCollide", false)
            setProperty(descendant, "CanTouch", false)
            setProperty(descendant, "CanQuery", false)
        end
    end
    if isA(clone, "BasePart") then
        local wrapper = Instance.new("Model")
        clone.Parent = wrapper
        clone = wrapper
    end
    return true, clone
end

function Extras.Viewport(library, parent, options)
    options = type(options) == "table" and options or {}
    local height = math.floor(clampNumber(options.Height, 160, 48, 800))
    local root = Util.Create("Frame", {
        Name = options.Name or "ViewportPreview",
        BackgroundColor3 = theme(library, "SurfaceRaised", Color3.fromRGB(28, 28, 32)),
        Size = UDim2.new(1, 0, 0, height),
        ClipsDescendants = true,
    }, parent or library.Layer)
    bindTheme(library, root, "SurfaceRaised", "BackgroundColor3")
    if library.Layout then
        library.Layout:Round(root, options.Radius or 7)
        library.Layout:Stroke(root, "Stroke", 0.55)
    end
    local frame = Util.Create("ViewportFrame", {
        Name = "Viewport",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(2, 2),
        Size = UDim2.new(1, -4, 1, -4),
        Ambient = options.Ambient or Color3.fromRGB(180, 180, 180),
        LightColor = options.LightColor or Color3.new(1, 1, 1),
        LightDirection = options.LightDirection or Vector3.new(-1, -1, -1),
    }, root)
    local world = Instance.new("WorldModel")
    world.Name = "World"
    world.Parent = frame
    local camera = Instance.new("Camera")
    camera.Name = "Camera"
    camera.Parent = frame
    pcall(function() frame.CurrentCamera = camera end)
    local handle = ownedHandle(library, root)
    handle.Frame = frame
    handle.World = world
    handle.Camera = camera
    handle.Height = height
    handle.NoConfig = true
    handle.Enabled = options.Visible ~= false
    handle.MaxDescendants = math.floor(clampNumber(options.MaxDescendants, 300, 1, 1000))
    handle.Primitives = {}
    handle.AutoRotateRequested = options.AutoRotate == true or options.Orbit == true
    handle.OrbitOptions = type(options.OrbitOptions) == "table" and options.OrbitOptions or {}
    handle.OrbitState = nil

    function handle:_StopOrbit()
        local orbit = self.OrbitHandle
        if orbit then
            self.OrbitState = {
                Center = orbit.Center,
                Distance = orbit.Distance,
                MinDistance = orbit.MinDistance,
                MaxDistance = orbit.MaxDistance,
                Yaw = orbit.Yaw,
                Pitch = orbit.Pitch,
                CameraCFrame = orbit.CameraOverride,
            }
        end
        self.Scope:Clean("viewport-orbit")
        self.OrbitHandle = nil
    end

    function handle:_StartOrbit()
        if self.Destroyed or self.OrbitHandle or not root.Visible or not visible(library) then return true end
        if type(library.Orbit) ~= "function" then return false, "Poncho orbit support is unavailable" end
        local settings = {}
        for name, value in pairs(self.OrbitOptions) do settings[name] = value end
        if self.OrbitState then
            for _, name in ipairs({"Center", "Distance", "MinDistance", "MaxDistance"}) do
                if self.OrbitState[name] ~= nil then settings[name] = self.OrbitState[name] end
            end
            settings.YawRadians = self.OrbitState.Yaw
            settings.PitchRadians = self.OrbitState.Pitch
            settings.CameraCFrame = self.OrbitState.CameraCFrame
        end
        settings.Camera = camera
        settings.CloneModel = false
        settings.AutoRotate = self.AutoRotateRequested
        local orbit = library:Orbit(frame, self.Model, settings)
        if not orbit then return false, "viewport orbit could not start" end
        self.OrbitHandle = orbit
        self.Scope:Give(orbit, "viewport-orbit")
        return true
    end

    function handle:Refresh()
        if self.Destroyed then return false, "viewport preview is destroyed" end
        root.Size = UDim2.new(1, 0, 0, self.Height)
        root.Visible = self.Enabled and visible(library)
        if root.Visible then self:_StartOrbit() else self:_StopOrbit() end
        return true
    end

    function handle:SetVisible(enabled)
        if self.Destroyed then return false, "viewport preview is destroyed" end
        self.Enabled = enabled == true
        return self:Refresh()
    end

    function handle:Clear()
        self:_StopOrbit()
        if self.Model then
            pcall(function() self.Model:Destroy() end)
            self.Model = nil
        end
        self.Source = nil
        return true
    end

    function handle:Load(source)
        if self.Destroyed then return false, "viewport preview is destroyed" end
        local resolved, subject = resolvePreviewSource(source)
        if not resolved then self.LastError = subject; return false, subject end
        local copied, clone = sanitizeClone(subject, self.MaxDescendants)
        if not copied then self.LastError = clone; return false, clone end
        local parented, detail = pcall(function() clone.Parent = world end)
        if not parented then
            clone:Destroy()
            self.LastError = tostring(detail)
            return false, self.LastError
        end
        self:_StopOrbit()
        if self.Model then pcall(function() self.Model:Destroy() end) end
        self.Model = clone
        self.Source = subject
        self.LastError = nil
        self:Fit()
        local orbit, reason = self:_StartOrbit()
        if not orbit then self.LastError = reason end
        return true, clone
    end

    handle.SetSource = handle.Load
    handle.Import = handle.Load

    function handle:Fit()
        if self.Destroyed then return false, "viewport preview is destroyed" end
        local minimum, maximum
        local function include(center, size)
            if typeof(center) ~= "Vector3" or typeof(size) ~= "Vector3" then return end
            local half = size * 0.5
            local lower, upper = center - half, center + half
            if minimum then
                minimum = Vector3.new(math.min(minimum.X, lower.X), math.min(minimum.Y, lower.Y), math.min(minimum.Z, lower.Z))
                maximum = Vector3.new(math.max(maximum.X, upper.X), math.max(maximum.Y, upper.Y), math.max(maximum.Z, upper.Z))
            else
                minimum, maximum = lower, upper
            end
        end
        local function includePart(part)
            local center = getProperty(part, "Position")
            if typeof(center) ~= "Vector3" then
                local cframe = getProperty(part, "CFrame")
                center = typeof(cframe) == "CFrame" and cframe.Position or nil
            end
            include(center, getProperty(part, "Size"))
        end
        if self.Model then
            local ok, cframe, bounds = pcall(function() return self.Model:GetBoundingBox() end)
            if ok and typeof(cframe) == "CFrame" and typeof(bounds) == "Vector3" then
                include(cframe.Position, bounds)
            else
                local descendants = self.Model:GetDescendants()
                for _, descendant in ipairs(descendants) do if isA(descendant, "BasePart") then includePart(descendant) end end
            end
        end
        for _, primitive in ipairs(self.Primitives) do
            if primitive.Parent and isA(primitive, "BasePart") then includePart(primitive) end
        end
        local center, size = Vector3.new(0, 0, 0), Vector3.new(4, 4, 4)
        if minimum then
            center = (minimum + maximum) * 0.5
            size = maximum - minimum
        end
        pcall(function() frame.CurrentCamera = camera end)
        local fieldOfView = clampNumber(getProperty(camera, "FieldOfView"), 70, 20, 110)
        local focusOffset = Vector3.new(0, size.Y * 0.08, 0)
        local focus = center + focusOffset
        local verticalHalf = math.rad(fieldOfView * 0.5)
        local viewportSize = getProperty(frame, "AbsoluteSize")
        local aspect = 1
        if typeof(viewportSize) == "Vector2" and viewportSize.X > 0 and viewportSize.Y > 0 then aspect = viewportSize.X / viewportSize.Y end
        local horizontalHalf = math.atan(math.tan(verticalHalf) * aspect)
        local viewHalf = math.max(math.rad(1), math.min(verticalHalf, horizontalHalf))
        local radius = math.max(1, size.Magnitude * 0.5 + focusOffset.Magnitude)
        local distance = radius / math.sin(viewHalf) * 1.05
        local started = self:_StartOrbit()
        if started and self.OrbitHandle then
            local maximumDistance = tonumber(self.OrbitHandle.MaxDistance) or distance
            self.OrbitHandle.MaxDistance = math.max(maximumDistance, distance)
            local centered, centerDetail = self.OrbitHandle:SetCenter(focus)
            if not centered then return false, tostring(centerDetail) end
            local fitted, distanceDetail = self.OrbitHandle:SetDistance(distance)
            if not fitted then return false, tostring(distanceDetail) end
            return true
        end
        local position = focus + Vector3.new(distance, distance * 0.18, distance)
        local cframe = CFrame.new(position, focus)
        local offset = position - focus
        local fallbackDistance = offset.Magnitude
        local state = self.OrbitState or {}
        state.Center = focus
        state.Distance = fallbackDistance
        state.MinDistance = math.min(Util.Finite(state.MinDistance, fallbackDistance), fallbackDistance)
        state.MaxDistance = math.max(Util.Finite(state.MaxDistance, fallbackDistance), fallbackDistance)
        state.Yaw = math.atan2(offset.Z, offset.X)
        state.Pitch = math.asin(Util.Clamp(offset.Y / math.max(fallbackDistance, 0.1), -1, 1))
        state.CameraCFrame = cframe
        self.OrbitState = state
        local ok, detail = pcall(function() camera.CFrame = cframe end)
        return ok, ok and nil or tostring(detail)
    end

    function handle:SetCamera(cframe)
        if self.Destroyed then return false, "viewport preview is destroyed" end
        if typeof(cframe) ~= "CFrame" then return false, "camera must be a CFrame" end
        self:_StopOrbit()
        local state = self.OrbitState or {}
        local distance = Util.Finite(state.Distance, 4)
        distance = math.max(0.1, distance)
        local position, lookVector = cframe.Position, cframe.LookVector
        if typeof(position) == "Vector3" and typeof(lookVector) == "Vector3" then
            local center = position + lookVector * distance
            local offset = position - center
            state.Center = center
            state.Distance = distance
            state.MaxDistance = math.max(Util.Finite(state.MaxDistance, distance), distance)
            state.Yaw = math.atan2(offset.Z, offset.X)
            state.Pitch = math.asin(Util.Clamp(offset.Y / distance, -1, 1))
            state.CameraCFrame = cframe
            self.OrbitState = state
        end
        local ok, detail = pcall(function() camera.CFrame = cframe end)
        return ok, ok and nil or tostring(detail)
    end

    function handle:SetOrbit(enabled, settings)
        if self.Destroyed then return false, "viewport preview is destroyed" end
        if settings ~= nil and type(settings) ~= "table" then return false, "orbit settings must be a table" end
        if settings then
            self:_StopOrbit()
            self.OrbitOptions = settings
            self.OrbitState = nil
        end
        self.AutoRotateRequested = enabled == true
        local started, reason = self:_StartOrbit()
        if not started then return false, reason end
        if self.OrbitHandle and type(self.OrbitHandle.SetAutoRotate) == "function" then
            return self.OrbitHandle:SetAutoRotate(self.AutoRotateRequested)
        end
        return true
    end

    function handle:SetLighting(settings)
        if self.Destroyed then return false, "viewport preview is destroyed" end
        if type(settings) ~= "table" then return false, "lighting settings must be a table" end
        for _, name in ipairs({"Ambient", "LightColor", "LightDirection"}) do
            if settings[name] ~= nil then
                local ok, detail = setProperty(frame, name, settings[name])
                if not ok then return false, tostring(detail) end
            end
        end
        return true
    end

    function handle:AddPrimitive(kind, primitiveOptions)
        if self.Destroyed then return nil, "viewport preview is destroyed" end
        primitiveOptions = type(primitiveOptions) == "table" and primitiveOptions or {}
        kind = tostring(kind or "Box")
        local className = kind == "Wedge" and "WedgePart" or "Part"
        if kind ~= "Box" and kind ~= "Ball" and kind ~= "Sphere" and kind ~= "Cylinder" and kind ~= "Wedge" then
            return nil, "unknown primitive"
        end
        local part = Instance.new(className)
        part.Name = primitiveOptions.Name or kind
        part.Anchored = true
        part.CanCollide = false
        setProperty(part, "CanTouch", false)
        setProperty(part, "CanQuery", false)
        part.Size = typeof(primitiveOptions.Size) == "Vector3" and primitiveOptions.Size or Vector3.new(2, 2, 2)
        if kind == "Ball" or kind == "Sphere" then setProperty(part, "Shape", Enum.PartType.Ball) end
        if kind == "Cylinder" then setProperty(part, "Shape", Enum.PartType.Cylinder) end
        if typeof(primitiveOptions.Color) == "Color3" then part.Color = primitiveOptions.Color end
        if typeof(primitiveOptions.CFrame) == "CFrame" then part.CFrame = primitiveOptions.CFrame
        elseif typeof(primitiveOptions.Position) == "Vector3" then part.Position = primitiveOptions.Position end
        part.Parent = world
        self.Primitives[#self.Primitives + 1] = part
        self:Fit()
        return part
    end

    function handle:ClearPrimitives()
        for _, primitive in ipairs(self.Primitives) do pcall(function() primitive:Destroy() end) end
        table.clear(self.Primitives)
        return true
    end

    handle:Refresh()
    if options.Source ~= nil then handle:Load(options.Source) end
    followVisibility(library, handle.Scope, function() handle:Refresh() end)
    return handle
end

return Extras
end
__factories['Init'] = function(require)
local Poncho = require("Core")
return Poncho
end
__factories['Input'] = function(require)
local Signal = require("Signal")

local Input = {}
Input.__index = Input

local USER_INPUT_TYPES = {
    MouseButton1 = true,
    MouseButton2 = true,
    MouseButton3 = true,
    Touch = true,
}

local MODIFIER_ALIASES = {
    ctrl = "LeftControl",
    control = "LeftControl",
    lctrl = "LeftControl",
    rctrl = "RightControl",
    shift = "LeftShift",
    lshift = "LeftShift",
    rshift = "RightShift",
    alt = "LeftAlt",
    lalt = "LeftAlt",
    ralt = "RightAlt",
    ["right ctrl"] = "RightControl",
    ["right shift"] = "RightShift",
    ["right alt"] = "RightAlt",
}

local MODIFIER_NAMES = {
    LeftControl = true,
    RightControl = true,
    LeftShift = true,
    RightShift = true,
    LeftAlt = true,
    RightAlt = true,
}

local MODIFIER_DISPLAY = {
    LeftControl = "Ctrl",
    RightControl = "Right Ctrl",
    LeftShift = "Shift",
    RightShift = "Right Shift",
    LeftAlt = "Alt",
    RightAlt = "Right Alt",
}

local MODIFIER_RANK = {
    LeftControl = 1,
    RightControl = 2,
    LeftShift = 3,
    RightShift = 4,
    LeftAlt = 5,
    RightAlt = 6,
}

local MODES = {
    press = "Press",
    toggle = "Toggle",
    hold = "Hold",
    always = "Always",
    disabled = "Disabled",
}

local function enumDetails(value)
    if value == nil then
        return nil, nil
    end
    if typeof(value) == "EnumItem" or type(value) == "table" then
        local name = value.Name
        local enumType = value.EnumType
        if type(name) ~= "string" or enumType == nil then
            return nil, nil
        end
        local typeName = tostring(enumType):match("^Enum%.(.+)$") or tostring(enumType)
        return typeName, name
    end
    return nil, nil
end

local function enumItem(category, name)
    if type(name) ~= "string" then
        return nil
    end
    local group = Enum and Enum[category]
    if group == nil then
        return nil
    end
    local ok, value = pcall(function()
        return group[name]
    end)
    if ok then
        return value
    end
    return nil
end

local function isModifier(value)
    local category, name = enumDetails(value)
    return category == "KeyCode" and MODIFIER_NAMES[name] == true
end

local function isBindable(value)
    local category, name = enumDetails(value)
    if category == "KeyCode" then
        return name ~= "Unknown" and value.Value ~= 0
    end
    return category == "UserInputType" and USER_INPUT_TYPES[name] == true
end

local function modifierRank(value)
    local _, name = enumDetails(value)
    return MODIFIER_RANK[name] or math.huge
end

local function sortModifiers(modifiers)
    table.sort(modifiers, function(left, right)
        return modifierRank(left) < modifierRank(right)
    end)
end

local function parseSingle(value)
    local category = enumDetails(value)
    if category ~= nil then
        return isBindable(value) and value or nil
    end
    if type(value) ~= "string" then
        return nil
    end
    local text = value:match("^%s*(.-)%s*$")
    if text == "" then
        return nil
    end
    local lower = string.lower(text)
    local alias = MODIFIER_ALIASES[lower]
    if alias then
        return enumItem("KeyCode", alias)
    end
    if lower == "m1" then
        return enumItem("UserInputType", "MouseButton1")
    end
    if lower == "m2" then
        return enumItem("UserInputType", "MouseButton2")
    end
    if lower == "m3" then
        return enumItem("UserInputType", "MouseButton3")
    end
    local keyName = text:gsub("^Enum%.KeyCode%.", ""):gsub("^KeyCode%.", "")
    local key = enumItem("KeyCode", keyName)
    if key and isBindable(key) then
        return key
    end
    local inputTypeName = text:gsub("^Enum%.UserInputType%.", ""):gsub("^UserInputType%.", "")
    local inputType = enumItem("UserInputType", inputTypeName)
    if inputType and isBindable(inputType) then
        return inputType
    end
    return nil
end

local function parseModifiers(value)
    if value == nil then
        return {}
    end
    if type(value) ~= "table" then
        return nil
    end
    local modifiers = {}
    local seen = {}
    local count = 0
    for index, modifier in ipairs(value) do
        count = index
        local parsed = parseSingle(modifier)
        if not parsed or not isModifier(parsed) then
            return nil
        end
        if not seen[parsed] then
            seen[parsed] = true
            table.insert(modifiers, parsed)
        end
    end
    for index in pairs(value) do
        if type(index) ~= "number" or index < 1 or index ~= math.floor(index) or index > count then
            return nil
        end
    end
    sortModifiers(modifiers)
    return modifiers
end

local function parseBinding(value)
    if type(value) == "table" and enumDetails(value) == nil then
        local key = parseSingle(value.Key)
        if not key then
            return nil
        end
        local modifiers = parseModifiers(value.Modifiers)
        if modifiers == nil then
            return nil
        end
        if #modifiers == 0 then
            return key
        end
        return {Key = key, Modifiers = modifiers}
    end
    if type(value) ~= "string" then
        return parseSingle(value)
    end
    local parts = {}
    local start = 1
    while start <= #value + 1 do
        local divider = string.find(value, "+", start, true)
        local finish = divider and divider - 1 or #value
        local part = value:sub(start, finish):match("^%s*(.-)%s*$")
        if part == "" then
            return nil
        end
        table.insert(parts, part)
        if not divider then
            break
        end
        start = divider + 1
    end
    if #parts == 1 then
        return parseSingle(parts[1])
    end
    local modifiers = parseModifiers(table.move(parts, 1, #parts - 1, 1, {}))
    if modifiers == nil then
        return nil
    end
    local key = parseSingle(parts[#parts])
    if not key then
        return nil
    end
    return {Key = key, Modifiers = modifiers}
end

local function bindingParts(binding)
    local parsed = parseBinding(binding)
    if type(parsed) == "table" and enumDetails(parsed) == nil then
        return parsed.Key, parsed.Modifiers
    end
    return parsed, {}
end

local function sameBinding(left, right)
    local leftKey, leftModifiers = bindingParts(left)
    local rightKey, rightModifiers = bindingParts(right)
    if leftKey == nil or leftKey ~= rightKey or #leftModifiers ~= #rightModifiers then
        return false
    end
    for index, modifier in ipairs(leftModifiers) do
        if modifier ~= rightModifiers[index] then
            return false
        end
    end
    return true
end

local function normalizeMode(mode)
    if type(mode) ~= "string" then
        return "Press"
    end
    return MODES[string.lower(mode)] or "Press"
end

local function isDispatcher(value)
    return type(value) == "table" and getmetatable(value) == Input
end

local function traceError(err)
    if debug and type(debug.traceback) == "function" then
        return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
end

local function reportError(err)
    if type(warn) == "function" then
        warn(err)
    else
        print(err)
    end
end

local function invoke(callback, ...)
    if type(callback) ~= "function" then
        return
    end
    local args = table.pack(...)
    local ok, err = xpcall(function()
        callback(table.unpack(args, 1, args.n))
    end, traceError)
    if not ok then
        reportError(err)
    end
end

local function release(handle)
    if handle == nil then
        return
    end
    if typeof(handle) == "RBXScriptConnection" then
        handle:Disconnect()
        return
    end
    if type(handle) == "thread" then
        pcall(task.cancel, handle)
        return
    end
    if type(handle) == "function" then
        pcall(handle)
        return
    end
    if type(handle) == "table" then
        if type(handle.Cancel) == "function" then
            pcall(function()
                handle:Cancel()
            end)
        elseif type(handle.Disconnect) == "function" then
            pcall(function()
                handle:Disconnect()
            end)
        elseif type(handle.Destroy) == "function" then
            pcall(function()
                handle:Destroy()
            end)
        end
    end
end

local function getUserInputService(runtime)
    if runtime ~= nil then
        if runtime.UserInputService ~= nil then
            return runtime.UserInputService
        end
        if type(runtime.GetService) == "function" then
            local ok, service = pcall(function()
                return runtime:GetService("UserInputService")
            end)
            if ok and service ~= nil then
                return service
            end
        end
    end
    return game:GetService("UserInputService")
end

local function inputPosition(input)
    if input == nil then
        return nil
    end
    return input.Position
end

function Input.new(runtime)
    local moved = Signal.new()
    return setmetatable({
        Runtime = runtime,
        UserInputService = getUserInputService(runtime),
        Binds = {},
        Connections = {},
        Capturing = nil,
        Dragging = nil,
        Held = {},
        Started = false,
        Destroyed = false,
        TextFocused = false,
        Began = Signal.new(),
        Ended = Signal.new(),
        Moved = moved,
        Blurred = Signal.new(),
        Changed = moved,
    }, Input)
end

function Input.Parse(self, value)
    if value == nil and self ~= Input and not isDispatcher(self) then
        value = self
    end
    return parseBinding(value)
end

function Input.Normalize(self, value)
    if value == nil and self ~= Input and not isDispatcher(self) then
        value = self
    end
    if value == nil then
        return nil
    end
    if enumDetails(value) ~= nil then
        return value
    end
    local userInputType = value.UserInputType
    local category = enumDetails(userInputType)
    if category == "UserInputType" then
        local keyCode = value.KeyCode
        if isBindable(keyCode) then
            return keyCode
        end
        return userInputType
    end
    if enumDetails(value.KeyCode) ~= nil then
        return value.KeyCode
    end
    return nil
end

function Input.Label(self, value)
    if value == nil and self ~= Input and not isDispatcher(self) then
        value = self
    end
    local parsed = parseBinding(value)
    if parsed == nil then
        return "None"
    end
    local function labelItem(item)
        local category, name = enumDetails(item)
        if category == "UserInputType" then
            if name == "MouseButton1" then
                return "M1"
            end
            if name == "MouseButton2" then
                return "M2"
            end
            if name == "MouseButton3" then
                return "M3"
            end
            return name:gsub("([a-z0-9])([A-Z])", "%1 %2")
        end
        return MODIFIER_DISPLAY[name] or name:gsub("([a-z0-9])([A-Z])", "%1 %2")
    end
    if type(parsed) == "table" and enumDetails(parsed) == nil then
        local labels = {}
        for _, modifier in ipairs(parsed.Modifiers) do
            table.insert(labels, labelItem(modifier))
        end
        table.insert(labels, labelItem(parsed.Key))
        return table.concat(labels, " + ")
    end
    return labelItem(parsed)
end

function Input:_defer(callback, owner)
    local runtime = self.Runtime
    if runtime and type(runtime.Defer) == "function" then
        local ok, handle = pcall(function()
            return runtime:Defer(callback, owner)
        end)
        if ok then
            return handle
        end
    end
    if task and type(task.spawn) == "function" then
        task.spawn(callback)
        return nil
    end
    callback()
    return nil
end

function Input:_delay(seconds, callback, owner)
    local runtime = self.Runtime
    if runtime and type(runtime.Delay) == "function" then
        local ok, handle = pcall(function()
            return runtime:Delay(seconds, callback, owner)
        end)
        if ok then
            return handle
        end
    end
    if task and type(task.delay) == "function" then
        return task.delay(seconds, callback)
    end
    return nil
end

function Input:_connect(signal, callback)
    if signal == nil or type(signal.Connect) ~= "function" then
        return nil
    end
    local connection = signal:Connect(callback)
    if connection ~= nil then
        table.insert(self.Connections, connection)
    end
    return connection
end

function Input:_queue(record, slot, input, processed, phase, state)
    if self.Destroyed or not record.Active then
        return
    end
    local generation = record.Generation
    self:_defer(function()
        if self.Destroyed or not record.Active or record.Generation ~= generation then
            return
        end
        local callback = record[slot]
        if slot == "OnEnded" and callback == record.Callback then
            return
        end
        invoke(callback, input, processed, record.Metadata, phase, state)
    end, record)
end

function Input:_setHeld(input, held)
    local normalized = self:Normalize(input)
    if normalized == nil then
        return
    end
    if held then
        self.Held[normalized] = true
    else
        self.Held[normalized] = nil
    end
end

function Input:_isHeld(key)
    if self.Held[key] then
        return true
    end
    local service = self.UserInputService
    if service and type(service.IsKeyDown) == "function" then
        local ok, held = pcall(function()
            return service:IsKeyDown(key)
        end)
        if ok and held then
            return true
        end
    end
    return false
end

function Input:_isTextFocused()
    if self.TextFocused then
        return true
    end
    local service = self.UserInputService
    if service and type(service.GetFocusedTextBox) == "function" then
        local ok, focused = pcall(function()
            return service:GetFocusedTextBox()
        end)
        return ok and focused ~= nil
    end
    return false
end

function Input:Matches(input, binding)
    if input == nil or binding == nil then
        return false
    end
    local key, modifiers = bindingParts(binding)
    if key == nil or self:Normalize(input) ~= key then
        return false
    end
    for _, modifier in ipairs(modifiers) do
        if not self:_isHeld(modifier) then
            return false
        end
    end
    return true
end

function Input:_bindingHeld(binding)
    local key, modifiers = bindingParts(binding)
    if key == nil or not self:_isHeld(key) then
        return false
    end
    for _, modifier in ipairs(modifiers) do
        if not self:_isHeld(modifier) then
            return false
        end
    end
    return true
end

function Input:_bindingIncludes(input, binding)
    local key, modifiers = bindingParts(binding)
    local normalized = self:Normalize(input)
    if key == nil or normalized == nil then
        return false
    end
    if normalized == key then
        return true
    end
    for _, modifier in ipairs(modifiers) do
        if normalized == modifier then
            return true
        end
    end
    return false
end

function Input:_primaryMatches(input, binding)
    local key = bindingParts(binding)
    return key ~= nil and self:Normalize(input) == key
end

function Input:_stopHold(record, input, processed)
    if not record.ActiveState and not record.Down then
        return
    end
    record.ActiveState = false
    record.Down = false
    record.LastInput = nil
    record.LastProcessed = nil
    self:_queue(record, "Callback", input, processed, "Ended", false)
    if record.OnEnded ~= nil and record.OnEnded ~= record.Callback then
        self:_queue(record, "OnEnded", input, processed, "Ended", false)
    end
end

function Input:_releaseHolds(input, processed)
    local records = {}
    for _, record in ipairs(self.Binds) do
        table.insert(records, record)
    end
    for _, record in ipairs(records) do
        if record.Active and record.Mode == "Hold" and record.ActiveState then
            self:_stopHold(record, input or record.LastInput, processed)
        end
    end
end

function Input:_disconnectRecord(record)
    if not record.Active then
        return false
    end
    record.Active = false
    record.Generation += 1
    record.ActiveState = false
    record.Down = false
    record.Binding = nil
    record.Callback = nil
    record.OnEnded = nil
    record.Metadata = nil
    record.LastInput = nil
    record.LastProcessed = nil
    for index = #self.Binds, 1, -1 do
        if self.Binds[index] == record then
            table.remove(self.Binds, index)
            break
        end
    end
    return true
end

function Input:_setRecordBinding(record, value)
    if self.Destroyed or not record.Active then
        return nil
    end
    if record.Mode == "Hold" and record.ActiveState then
        self:_stopHold(record, record.LastInput, record.LastProcessed)
    end
    record.Generation += 1
    record.Binding = parseBinding(value)
    return record.Binding
end

function Input:_setRecordMode(record, mode)
    if self.Destroyed or not record.Active then
        return false
    end
    local normalized = normalizeMode(mode)
    if record.Mode == "Hold" and record.ActiveState and normalized ~= "Hold" then
        self:_stopHold(record, record.LastInput, record.LastProcessed)
    end
    record.Generation += 1
    record.Mode = normalized
    record.Metadata.Mode = normalized
    record.Down = false
    if normalized == "Always" then
        record.ActiveState = true
        self:_queue(record, "Callback", nil, false, "Initial", true)
    else
        record.ActiveState = false
    end
    return normalized
end

function Input:Bind(binding, callback, metadata)
    metadata = metadata or {}
    local mode = normalizeMode(metadata.Mode)
    metadata.Mode = mode
    local record = {
        Binding = parseBinding(binding),
        Callback = callback,
        OnEnded = metadata.OnEnded,
        Metadata = metadata,
        Mode = mode,
        Active = true,
        ActiveState = mode == "Always",
        Down = false,
        Generation = 0,
    }
    table.insert(self.Binds, record)
    local selfDispatcher = self
    local handle = {Record = record}
    function handle:Disconnect()
        return selfDispatcher:_disconnectRecord(record)
    end
    function handle:Destroy()
        return self:Disconnect()
    end
    function handle:GetState()
        return not selfDispatcher.Destroyed and record.Active and record.ActiveState == true
    end
    function handle:SetBinding(value)
        return selfDispatcher:_setRecordBinding(record, value)
    end
    function handle:SetMode(value)
        return selfDispatcher:_setRecordMode(record, value)
    end
    if mode == "Always" then
        self:_queue(record, "Callback", nil, false, "Initial", true)
    end
    return handle
end

function Input:Conflicts(binding, exceptRecord)
    local target = parseBinding(binding)
    if target == nil then
        return {}
    end
    if type(exceptRecord) == "table" and exceptRecord.Record ~= nil then
        exceptRecord = exceptRecord.Record
    end
    local conflicts = {}
    for _, record in ipairs(self.Binds) do
        if record.Active and record ~= exceptRecord and sameBinding(record.Binding, target) then
            table.insert(conflicts, record)
        end
    end
    return conflicts
end

function Input:_blacklisted(blacklist, binding)
    if type(blacklist) ~= "table" then
        return false
    end
    if blacklist[binding] == true then
        return true
    end
    for key, value in pairs(blacklist) do
        local candidate = value
        if type(key) ~= "number" then
            candidate = key
        end
        if sameBinding(candidate, binding) then
            return true
        end
    end
    return false
end

function Input:_finishCapture(capture, cancelled, binding, input, reason)
    if capture == nil or not capture.Active then
        return false
    end
    if self.Capturing == capture then
        self.Capturing = nil
    end
    capture.Active = false
    release(capture.Timeout)
    capture.Timeout = nil
    local callback = capture.Callback
    local onCancel = capture.OnCancel
    local previous = capture.Previous
    capture.Callback = nil
    capture.OnCancel = nil
    capture.Blacklist = nil
    if cancelled then
        invoke(onCancel, previous, reason)
    else
        invoke(callback, binding, input)
    end
    return true
end

function Input:Capture(callback, blacklist, options)
    options = options or {}
    local capture = {
        Callback = callback,
        Blacklist = blacklist or {},
        OnCancel = options.OnCancel,
        Previous = options.Previous,
        Active = not self.Destroyed,
    }
    local previous = self.Capturing
    if capture.Active then
        self.Capturing = capture
        local timeout = tonumber(options.Timeout) or 8
        if timeout > 0 then
            capture.Timeout = self:_delay(timeout, function()
                self:_finishCapture(capture, true, nil, nil, "Timeout")
            end, capture)
        end
        if previous ~= nil then
            self:_finishCapture(previous, true, nil, nil, "Replaced")
        end
    end
    local selfDispatcher = self
    local token = {Capture = capture}
    function token:Cancel()
        if selfDispatcher.Capturing == capture then
            return selfDispatcher:CancelCapture("Cancelled")
        end
        return false
    end
    function token:Destroy()
        return self:Cancel()
    end
    return token
end

function Input:CancelCapture(reason)
    return self:_finishCapture(self.Capturing, true, nil, nil, reason or "Cancelled")
end

function Input:_heldModifiers()
    local modifiers = {}
    for name in pairs(MODIFIER_NAMES) do
        local modifier = enumItem("KeyCode", name)
        if modifier and self:_isHeld(modifier) then
            table.insert(modifiers, modifier)
        end
    end
    sortModifiers(modifiers)
    return modifiers
end

function Input:_handleCaptureBegan(input)
    local capture = self.Capturing
    if capture == nil or not capture.Active then
        return false
    end
    local binding = self:Normalize(input)
    if binding == enumItem("KeyCode", "Escape") then
        self:CancelCapture("Escape")
        return true
    end
    if binding == enumItem("KeyCode", "Backspace") or binding == enumItem("KeyCode", "Delete") then
        self:_finishCapture(capture, false, nil, input, "Cleared")
        return true
    end
    if binding == nil or not isBindable(binding) or self:_blacklisted(capture.Blacklist, binding) then
        return true
    end
    if isModifier(binding) then
        return true
    end
    local modifiers = self:_heldModifiers()
    if #modifiers > 0 then
        binding = {Key = binding, Modifiers = modifiers}
    end
    self:_finishCapture(capture, false, binding, input, "Captured")
    return true
end

function Input:_sameTouch(drag, input)
    return input == drag.Input
end

function Input:_matchesDragMove(drag, input)
    local category, name = enumDetails(input and input.UserInputType)
    if category ~= "UserInputType" then
        return false
    end
    if drag.IsTouch then
        return name == "Touch" and self:_sameTouch(drag, input)
    end
    return name == "MouseMovement" or input.UserInputType == drag.InputType
end

function Input:_matchesDragEnd(drag, input)
    if drag.IsTouch then
        local _, name = enumDetails(input and input.UserInputType)
        return name == "Touch" and self:_sameTouch(drag, input)
    end
    return input and input.UserInputType == drag.InputType
end

function Input:_finishDrag(drag, input, cancelled)
    if drag == nil or not drag.Active then
        return false
    end
    if self.Dragging == drag then
        self.Dragging = nil
    end
    drag.Active = false
    if inputPosition(input) ~= nil then
        drag.LastPosition = inputPosition(input)
    end
    local onEnd = drag.OnEnd
    drag.OnMove = nil
    drag.OnEnd = nil
    drag.Input = nil
    drag.Owner = nil
    invoke(onEnd, drag.LastPosition, input, cancelled == true)
    return true
end

function Input:Drag(owner, initialInput, onMove, onEnd)
    self:CancelDrag()
    local _, name = enumDetails(initialInput and initialInput.UserInputType)
    local drag = {
        Owner = owner,
        Input = initialInput,
        InputType = initialInput and initialInput.UserInputType,
        IsTouch = name == "Touch",
        OnMove = onMove,
        OnEnd = onEnd,
        LastPosition = inputPosition(initialInput),
        Active = not self.Destroyed,
    }
    if drag.Active then
        self.Dragging = drag
    end
    local selfDispatcher = self
    local token = {Drag = drag}
    function token:Cancel()
        if selfDispatcher.Dragging == drag then
            return selfDispatcher:CancelDrag()
        end
        return false
    end
    function token:Disconnect()
        return self:Cancel()
    end
    function token:Destroy()
        return self:Cancel()
    end
    return token
end

function Input:CancelDrag(owner)
    local drag = self.Dragging
    if drag == nil or (owner ~= nil and drag.Owner ~= owner) then
        return false
    end
    return self:_finishDrag(drag, nil, true)
end

function Input:_handleBegan(input, processed)
    if self.Destroyed then
        return
    end
    self:_setHeld(input, true)
    self.Began:Fire(input, processed)
    if self.Capturing then
        self:_handleCaptureBegan(input)
        return
    end
    local suppressed = processed == true or self:_isTextFocused()
    local records = {}
    for _, record in ipairs(self.Binds) do
        table.insert(records, record)
    end
    for _, record in ipairs(records) do
        if record.Active and record.Binding ~= nil and (not suppressed or record.Metadata.AllowProcessed == true) then
            if record.Mode == "Hold" then
                if not record.Down and self:_bindingIncludes(input, record.Binding) and self:_bindingHeld(record.Binding) then
                    record.Down = true
                    record.ActiveState = true
                    record.LastInput = input
                    record.LastProcessed = processed
                    self:_queue(record, "Callback", input, processed, "Began", true)
                end
            elseif self:Matches(input, record.Binding) then
                if record.Mode == "Press" then
                    self:_queue(record, "Callback", input, processed, "Began", true)
                elseif record.Mode == "Toggle" and not record.Down then
                    record.Down = true
                    record.ActiveState = not record.ActiveState
                    self:_queue(record, "Callback", input, processed, "Began", record.ActiveState)
                end
            end
        end
    end
end

function Input:_handleEnded(input, processed)
    if self.Destroyed then
        return
    end
    self.Ended:Fire(input, processed)
    local records = {}
    for _, record in ipairs(self.Binds) do
        table.insert(records, record)
    end
    for _, record in ipairs(records) do
        if record.Active and record.Mode == "Hold" and record.ActiveState then
            local shouldRelease = self:_primaryMatches(input, record.Binding)
            if not shouldRelease then
                local _, modifiers = bindingParts(record.Binding)
                local released = self:Normalize(input)
                for _, modifier in ipairs(modifiers) do
                    if modifier == released then
                        shouldRelease = true
                        break
                    end
                end
            end
            if shouldRelease then
                self:_stopHold(record, input, processed)
            end
        elseif record.Active and record.Mode == "Toggle" and self:_primaryMatches(input, record.Binding) then
            record.Down = false
        end
    end
    self:_setHeld(input, false)
    local drag = self.Dragging
    if drag and self:_matchesDragEnd(drag, input) then
        self:_finishDrag(drag, input, false)
    end
end

function Input:_handleMoved(input, processed)
    if self.Destroyed then
        return
    end
    self.Moved:Fire(input, processed)
    local drag = self.Dragging
    if drag and drag.Active and self:_matchesDragMove(drag, input) then
        if inputPosition(input) ~= nil then
            drag.LastPosition = inputPosition(input)
        end
        invoke(drag.OnMove, drag.LastPosition, input, processed)
    end
end

function Input:_handleBlurred(...)
    if self.Destroyed then
        return
    end
    self.TextFocused = false
    self.Blurred:Fire(...)
    self:_releaseHolds(nil, true)
    for _, record in ipairs(self.Binds) do
        record.Down = false
    end
    self:CancelCapture("Blurred")
    self:CancelDrag()
    table.clear(self.Held)
end

function Input:_Handle(input, processed, began)
    if began then
        self:_handleBegan(input, processed)
    else
        self:_handleEnded(input, processed)
    end
end

function Input:Start()
    if self.Destroyed or self.Started then
        return self
    end
    self.Started = true
    local service = self.UserInputService
    self:_connect(service.InputBegan, function(input, processed)
        self:_handleBegan(input, processed)
    end)
    self:_connect(service.InputEnded, function(input, processed)
        self:_handleEnded(input, processed)
    end)
    self:_connect(service.InputChanged, function(input, processed)
        self:_handleMoved(input, processed)
    end)
    self:_connect(service.WindowFocusReleased, function(...)
        self:_handleBlurred(...)
    end)
    self:_connect(service.TextBoxFocused, function()
        self.TextFocused = true
    end)
    self:_connect(service.TextBoxFocusReleased, function()
        self.TextFocused = false
    end)
    return self
end

function Input:UnbindAll()
    self:CancelCapture("Unbound")
    self:CancelDrag()
    while #self.Binds > 0 do
        self:_disconnectRecord(self.Binds[#self.Binds])
    end
end

function Input:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    self:_releaseHolds(nil, true)
    self:CancelCapture("Destroyed")
    self:CancelDrag()
    for _, connection in ipairs(self.Connections) do
        release(connection)
    end
    table.clear(self.Connections)
    self.Started = false
    while #self.Binds > 0 do
        self:_disconnectRecord(self.Binds[#self.Binds])
    end
    table.clear(self.Held)
    self.Began:Destroy()
    self.Ended:Destroy()
    self.Moved:Destroy()
    self.Blurred:Destroy()
end

return Input
end
__factories['Layout'] = function(require)
local Util = require("Util")

local Layout = {}
Layout.__index = Layout

function Layout.new(library)
    return setmetatable({Library = library, Bindings = {}, Buttons = {}, Hovered = {}, MeasureCache = {}, MeasureKeys = {}, CacheHits = 0, Measurements = 0}, Layout)
end

function Layout:Tokens()
    local style = self.Library.Style
    local compact = style.Density == "Compact"
    return {Row = compact and 32 or 38, Control = compact and 24 or 28, Gap = compact and 6 or 8, Padding = compact and 10 or 14, Header = compact and 30 or 34, Font = compact and 12 or 13, Radius = style.CornerRadius}
end

function Layout:Round(instance, radius)
    local corner = Util.Create("UICorner", {CornerRadius = UDim.new(0, radius or self.Library.Style.CornerRadius)}, instance)
    self.Bindings[corner] = {Kind = "Corner", Factor = radius == nil and 1 or radius / math.max(1, self.Library.Style.CornerRadius)}
    return corner
end

function Layout:Stroke(instance, role, transparency, control)
    local opacity = Util.Clamp(1 - (1 - (transparency or 0.35)) * self.Library.Style.BorderIntensity, 0, 1)
    if control and not self.Library.Style.ControlBorders then opacity = 1 end
    local stroke = Util.Create("UIStroke", {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1, Transparency = opacity, Color = self.Library.Theme:Get(role or "Stroke")}, instance)
    self.Library.Theme:Bind(stroke, role or "Stroke", "Color")
    self.Bindings[stroke] = {Kind = "Stroke", Transparency = transparency or 0.35, Control = control == true}
    return stroke
end

function Layout:Text(parent, text, options)
    options = options or {}
    local label = Util.Create(options.Class or "TextLabel", {
        Name = options.Name or "Text",
        BackgroundTransparency = 1,
        FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", options.Weight or Enum.FontWeight.Medium, Enum.FontStyle.Normal),
        Text = tostring(text or ""),
        TextSize = options.Size or self:Tokens().Font,
        TextColor3 = self.Library.Theme:Get(options.Role or "Text"),
        TextXAlignment = options.Align or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = options.Wrap and Enum.TextTruncate.None or Enum.TextTruncate.AtEnd,
        TextWrapped = options.Wrap == true,
        Size = options.Bounds or UDim2.fromScale(1, 1),
        ZIndex = options.ZIndex or 1,
    }, parent)
    self.Library.Theme:Bind(label, options.Role or "Text", "TextColor3")
    if label:IsA("TextBox") then
        label.ClearTextOnFocus = false
    end
    return label
end

function Layout:Measure(text, size, weight)
    text = tostring(text)
    size = size or self:Tokens().Font
    weight = weight or Enum.FontWeight.Medium
    local key = tostring(size) .. ":" .. tostring(weight) .. ":" .. text
    if self.MeasureCache[key] ~= nil then
        self.CacheHits += 1
        return self.MeasureCache[key]
    end
    self.Measurements += 1
    local params = Instance.new("GetTextBoundsParams")
    params.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", weight, Enum.FontStyle.Normal)
    params.Size = size
    params.Width = 100000
    params.Text = tostring(text)
    local ok, bounds = pcall(function()
        return game:GetService("TextService"):GetTextBoundsAsync(params)
    end)
    params:Destroy()
    local width = ok and bounds.X or game:GetService("TextService"):GetTextSize(text, size, Enum.Font.SourceSans, Vector2.new(100000, 1000)).X
    if #text <= 512 then
        if #self.MeasureKeys >= 256 then self.MeasureCache[table.remove(self.MeasureKeys, 1)] = nil end
        self.MeasureKeys[#self.MeasureKeys + 1] = key
        self.MeasureCache[key] = width
    end
    return width
end

function Layout:MeasureWrapped(text, width, size)
    text = tostring(text)
    width = math.max(1, Util.Finite(width, 1))
    size = size or self:Tokens().Font
    local key = "wrapped:" .. tostring(width) .. ":" .. tostring(size) .. ":" .. text
    if self.MeasureCache[key] then self.CacheHits += 1; return self.MeasureCache[key] end
    self.Measurements += 1
    local params = Instance.new("GetTextBoundsParams")
    params.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
    params.Text = text
    params.Size = size
    params.Width = width
    local ok, bounds = pcall(function() return game:GetService("TextService"):GetTextBoundsAsync(params) end)
    params:Destroy()
    if not ok then bounds = game:GetService("TextService"):GetTextSize(text, size, Enum.Font.SourceSans, Vector2.new(width, 100000)) end
    if #text <= 512 then
        if #self.MeasureKeys >= 256 then self.MeasureCache[table.remove(self.MeasureKeys, 1)] = nil end
        self.MeasureKeys[#self.MeasureKeys + 1] = key
        self.MeasureCache[key] = bounds
    end
    return bounds
end

function Layout:SetHovered(button, hovered, point)
    local record = self.Buttons[button]
    if not record or not button.Parent then return false end
    hovered = hovered == true and button.Selectable
    if hovered and self.Library.CanInteract and not self.Library:CanInteract(button, point) then hovered = false end
    self.Hovered[button] = hovered and true or nil
    local background = record.Background
    local color = background.Override or self.Library.Theme:Get(background.Role)
    local goal = color
    if hovered then goal = background.Role == "SurfaceRaised" and not background.Override and self.Library.Theme:Get("SurfaceHover") or color:Lerp(self.Library.Theme:Get("White"), 0.12) end
    self.Library.Animation:Tween(button, 0.1, {BackgroundColor3 = goal})
    return hovered
end

function Layout:ResetHovered()
    local pending = {}
    for button in pairs(self.Hovered) do pending[#pending + 1] = button end
    for _, button in ipairs(pending) do self:SetHovered(button, false) end
end

function Layout:Button(parent, text, scope, options)
    options = options or {}
    local button = self:Text(parent, text, {Class = "TextButton", Role = options.Role or "TextStrong", Weight = options.Weight or Enum.FontWeight.SemiBold, Size = options.TextSize, Align = options.Align or Enum.TextXAlignment.Center, Name = options.Name or "Button"})
    button.BackgroundTransparency = options.Transparent and 1 or 0
    button.BackgroundColor3 = self.Library.Theme:Get("SurfaceRaised")
    button.Selectable = true
    local background = self.Library.Theme:Bind(button, "SurfaceRaised", "BackgroundColor3")
    self:Round(button)
    local border
    if options.Border ~= false then border = self:Stroke(button, "Stroke", options.Transparent and 1 or 0.55, options.Border ~= true) end
    if not options.Transparent and options.Motion ~= false then Util.Create("UIScale", {Name = "ButtonMotion", Scale = 1}, button) end
    self.Buttons[button] = {Background = background}
    scope:Give(function() self.Hovered[button] = nil; self.Buttons[button] = nil end)
    local inset = Util.Clamp(Util.Finite(options.Padding, 8), 0, 24)
    local padding = Util.Create("UIPadding", {PaddingLeft = UDim.new(0, inset), PaddingRight = UDim.new(0, inset)}, button)
    scope:Give(button.MouseEnter:Connect(function()
        self:SetHovered(button, true, self.Library.PointerPosition and self.Library:PointerPosition())
    end))
    scope:Give(button.MouseLeave:Connect(function()
        self:SetHovered(button, false)
    end))
    scope:Give(button.SelectionGained:Connect(function()
        if border and (options.Border == true or self.Library.Style.ControlBorders) then
            border.Color = self.Library.Theme:Get("Accent")
            border.Transparency = 0
        end
    end))
    scope:Give(button.SelectionLost:Connect(function()
        if not border or not border.Parent then return end
        local record = self.Bindings[border]
        if not record then return end
        border.Color = self.Library.Theme:Get("Stroke")
        border.Transparency = record.Control and not self.Library.Style.ControlBorders and 1 or Util.Clamp(1 - (1 - record.Transparency) * self.Library.Style.BorderIntensity, 0, 1)
    end))
    return button, border, padding
end

function Layout:Apply()
    for instance, record in pairs(self.Bindings) do
        if not instance.Parent then
            self.Bindings[instance] = nil
        elseif record.Kind == "Corner" then
            instance.CornerRadius = UDim.new(0, self.Library.Style.CornerRadius * record.Factor)
        elseif record.Kind == "Stroke" then
            instance.Transparency = record.Control and not self.Library.Style.ControlBorders and 1 or Util.Clamp(1 - (1 - record.Transparency) * self.Library.Style.BorderIntensity, 0, 1)
        end
    end
end

function Layout:UnbindTree(root)
    for instance in pairs(self.Bindings) do
        if instance == root or instance:IsDescendantOf(root) then
            self.Bindings[instance] = nil
        end
    end
end

function Layout:Snapshot()
    local count = 0
    for _ in pairs(self.Bindings) do count += 1 end
    return {Bindings = count, CacheEntries = #self.MeasureKeys, CacheHits = self.CacheHits, Measurements = self.Measurements}
end

function Layout:Destroy()
    table.clear(self.Bindings)
    table.clear(self.Buttons)
    table.clear(self.Hovered)
    table.clear(self.MeasureCache)
    table.clear(self.MeasureKeys)
end

return Layout
end
__factories['Ownership'] = function(require)
local Ownership = {}
Ownership.__index = Ownership

local function release(item)
    local kind = typeof(item)
    if type(item) == "function" then
        item()
    elseif kind == "Instance" then
        item:Destroy()
    elseif kind == "RBXScriptConnection" then
        item:Disconnect()
    elseif type(item) == "thread" then
        if coroutine.status(item) ~= "dead" then
            task.cancel(item)
        end
    elseif type(item) == "table" then
        if type(item.Destroy) == "function" then
            item:Destroy()
        elseif type(item.Disconnect) == "function" then
            item:Disconnect()
        elseif type(item.Cancel) == "function" then
            item:Cancel()
        elseif type(item.Stop) == "function" then
            item:Stop()
        end
    end
end

function Ownership.new(parent, onError)
    local self = setmetatable({Parent = parent, Items = {}, ByItem = {}, ByKey = {}, Replacing = {}, Destroyed = false, Errors = {}, OnError = onError}, Ownership)
    if parent then
        parent:Give(self)
    end
    return self
end

function Ownership:_release(item)
    local ok, detail = xpcall(function()
        release(item)
    end, debug.traceback)
    if not ok then
        self.Errors[#self.Errors + 1] = tostring(detail)
        if self.OnError then
            pcall(self.OnError, detail)
        end
    end
end

function Ownership:Give(item, key)
    if item == nil then
        return nil
    end
    if self.Destroyed then
        self:_release(item)
        return item
    end
    local existing = self.ByItem[item]
    if existing then
        if key == nil or existing.Key == key then return item end
        self:Remove(item)
    end
    if key ~= nil and self.Replacing[key] ~= nil then
        if self.Replacing[key] ~= item then self:_release(item) end
        return item
    end
    if key ~= nil and self.ByKey[key] then
        local old = self.ByKey[key].Item
        self:Remove(old)
        self.Replacing[key] = item
        self:_release(old)
        self.Replacing[key] = nil
        if self.Destroyed then self:_release(item); return item end
    end
    local reentrant = self.ByItem[item]
    if reentrant then
        if key == nil or reentrant.Key == key then return item end
        self:Remove(item)
    end
    local record = {Item = item, Key = key}
    self.Items[#self.Items + 1] = record
    self.ByItem[item] = record
    if key ~= nil then
        self.ByKey[key] = record
    end
    return item
end

function Ownership:GiveConnection(connection, key)
    return self:Give(connection, key)
end

function Ownership:GiveTask(cancel, key)
    return self:Give({Cancel = cancel}, key)
end

function Ownership:Remove(item)
    local record = self.ByItem[item] or self.ByKey[item]
    if not record then
        return false
    end
    self.ByItem[record.Item] = nil
    if record.Key ~= nil then
        self.ByKey[record.Key] = nil
    end
    local index = table.find(self.Items, record)
    if index then
        table.remove(self.Items, index)
    end
    return true
end

function Ownership:Clean(key)
    local record = self.ByItem[key] or self.ByKey[key]
    if record then
        self:Remove(record.Item)
        self:_release(record.Item)
    end
end

function Ownership:Count()
    return #self.Items
end

function Ownership:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    if self.Parent then
        self.Parent:Remove(self)
        self.Parent = nil
    end
    while #self.Items > 0 do
        local item = self.Items[#self.Items].Item
        self:Remove(item)
        self:_release(item)
    end
end

return Ownership
end
__factories['Popup'] = function(require)
local Util = require("Util")
local Ownership = require("Ownership")

local Popup = {}
Popup.__index = Popup

function Popup.new(library)
    local self = setmetatable({Library = library, Scope = Ownership.new(), Entries = {}, Active = nil, Destroyed = false}, Popup)
    self.Scope:Give(library.Input.Began:Connect(function(input)
        local active = self.Active
        if not active then
            return
        end
        if input.KeyCode == Enum.KeyCode.Escape then
            self:Close()
        elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
            if not Util.Contains(active.Root, input.Position) and not Util.Contains(active.Anchor, input.Position) and not Util.Contains(active.HitArea, input.Position) then
                self:Close()
            end
        end
    end))
    return self
end

function Popup:_effectiveScale(size)
    local viewport = self.Library.Layer.AbsoluteSize
    local width = math.max(1, tonumber(size.X) or 1)
    local height = math.max(1, tonumber(size.Y) or 1)
    local styleScale = tonumber(self.Library.Style.Scale) or 1
    return math.min(styleScale, math.max(0.1, (viewport.X - 12) / width), math.max(0.1, (viewport.Y - 12) / height))
end

function Popup:_refresh(record)
    record.BaseScale = self:_effectiveScale(record.RequestedSize or Vector2.new(record.Root.Size.X.Offset, record.Root.Size.Y.Offset))
    local scale = record.Scale
    if scale then
        self.Library.Animation:Cancel(scale, "Scale")
        scale.Scale = record.BaseScale * (record.Closing and 0.98 or 1)
    end
    self:_position(record)
    local target = record.CenterTarget
    if record.Backdrop and target and target.Parent then
        record.Backdrop.Position = UDim2.fromOffset(target.AbsolutePosition.X - self.Library.PopupLayer.AbsolutePosition.X, target.AbsolutePosition.Y - self.Library.PopupLayer.AbsolutePosition.Y)
        record.Backdrop.Size = UDim2.fromOffset(target.AbsoluteSize.X, target.AbsoluteSize.Y)
    end
end

function Popup:_position(record)
    local viewport = self.Library.Layer.AbsoluteSize
    local size = record.RequestedSize
    local width, height = size.X * record.BaseScale, size.Y * record.BaseScale
    local anchor = record.Anchor
    local anchorPosition = anchor and anchor.AbsolutePosition - self.Library.PopupLayer.AbsolutePosition
    local gap = (record.Gap or 6) * record.BaseScale
    local position = record.Position or (anchorPosition and anchorPosition + Vector2.new(record.Align == "End" and anchor.AbsoluteSize.X - width or 0, anchor.AbsoluteSize.Y + gap)) or Vector2.new(16, 16)
    if record.Center then
        local target = record.CenterTarget
        if target and target.Parent then position = target.AbsolutePosition - self.Library.PopupLayer.AbsolutePosition + (target.AbsoluteSize - Vector2.new(width, height)) / 2
        else position = Vector2.new((viewport.X - width) / 2, (viewport.Y - height) / 2) end
    end
    local x = Util.Clamp(position.X, 6, math.max(6, viewport.X - width - 6))
    local y = position.Y
    if y + height > viewport.Y - 6 and anchor then
        y = anchorPosition.Y - height - gap
    end
    record.Root.Position = UDim2.fromOffset(math.floor(x), math.floor(Util.Clamp(y, 6, math.max(6, viewport.Y - height - 6))))
end

function Popup:Open(owner, anchor, size, builder, options)
    local function valid()
        return not self.Destroyed and not (owner and (owner.Destroyed or owner.Scope and owner.Scope.Destroyed))
    end
    if not valid() then
        return nil
    end
    self:Close(true)
    for _, record in ipairs(table.clone(self.Entries)) do
        record:Destroy()
    end
    if not valid() then
        return nil
    end
    options = options or {}
    local library = self.Library
    if library.Layout.ResetHovered then library.Layout:ResetHovered() end
    local scope = Ownership.new()
    local reveal = options.RevealFrom == "Top"
    local backdrop
    if options.Modal then
        backdrop = Util.Create("Frame", {Name = "ModalBackdrop", Active = true, BackgroundColor3 = library.Theme:Get("Black"), BackgroundTransparency = 0.5, Size = UDim2.fromScale(1, 1), ZIndex = 0}, library.PopupLayer)
        if options.CenterTarget then
            backdrop.Position = UDim2.fromOffset(options.CenterTarget.AbsolutePosition.X - library.PopupLayer.AbsolutePosition.X, options.CenterTarget.AbsolutePosition.Y - library.PopupLayer.AbsolutePosition.Y)
            backdrop.Size = UDim2.fromOffset(options.CenterTarget.AbsoluteSize.X, options.CenterTarget.AbsoluteSize.Y)
            library.Layout:Round(backdrop)
        end
        scope:Give(function() library:_DisposeTree(backdrop) end)
    end
    local baseScale = self:_effectiveScale(size)
    local openingScale = Util.Clamp(Util.Finite(options.OpeningScale, 0.98), 0.8, 1)
    local openingRotation = Util.Clamp(Util.Finite(options.OpeningRotation, 0), -12, 12)
    local root = Util.Create("Frame", {Name = options.Name or "Popup", Active = true, BackgroundColor3 = library.Theme:Get("SurfaceRaised"), Rotation = library.Flags.DisableAnimations and 0 or openingRotation, Size = UDim2.fromOffset(size.X, size.Y), ZIndex = 1}, library.PopupLayer)
    if reveal then root.ClipsDescendants = true; root.Rotation = 0 end
    library.Theme:Bind(root, "SurfaceRaised", "BackgroundColor3")
    library.Layout:Round(root, library.Style.CornerRadius)
    library.Layout:Stroke(root, "StrokeStrong", options.Attached and 1 or 0.2)
    local content = Util.Create("Frame", {Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), ClipsDescendants = true}, root)
    if options.Attached then content.Position = UDim2.fromOffset(4, 4); content.Size = UDim2.new(1, -8, 1, -8) end
    local scale = Util.Create("UIScale", {Scale = baseScale * (library.Flags.DisableAnimations and 1 or openingScale)}, root)
    local manager = self
    local record = {Root = root, Content = content, Backdrop = backdrop, Scope = scope, Owner = owner, Anchor = anchor, HitArea = options.HitArea, Position = options.Position, Center = options.Center == true, CenterTarget = options.CenterTarget, Attached = options.Attached == true, RevealFrom = reveal and "Top" or nil, Align = options.Align, Gap = Util.Clamp(Util.Finite(options.Gap, 6), 0, 32), RequestedSize = size, BaseScale = baseScale, Scale = scale, Name = options.Name, Kind = options.Kind, Opened = true, Destroyed = false}
    local function notifyClosing()
        if record.ClosingNotified then return end
        record.ClosingNotified = true
        if options.OnClosing then
            local ok, detail = xpcall(options.OnClosing, debug.traceback)
            if not ok then library:_Error(detail) end
        end
    end
    function record:Destroy()
        if self.Destroyed then
            return
        end
        notifyClosing()
        if self.Destroyed then return end
        self.Destroyed = true
        self.Opened = false
        if manager.Active == self then
            manager.Active = nil
        end
        Util.Remove(manager.Entries, self)
        if self.Owner and self.Owner.Scope then
            self.Owner.Scope:Remove(self)
        end
        manager.Scope:Remove(self)
        self.Scope:Destroy()
        library:_DisposeTree(self.Root)
        if options.OnClose then
            local ok, detail = xpcall(options.OnClose, debug.traceback)
            if not ok then
                library:_Error(detail)
            end
        end
    end
    function record:Close(instant)
        if not self.Opened then
            if instant then
                self:Destroy()
            end
            return
        end
        self.Opened = false
        notifyClosing()
        if manager.Active == self then
            manager.Active = nil
        end
        if instant or library.Flags.DisableAnimations then
            self:Destroy()
        else
            self.Closing = true
            if reveal then library.Animation:Tween(root, 0.16, {Size = UDim2.fromOffset(self.RequestedSize.X, 0)}, Enum.EasingStyle.Quint)
            else library.Animation:Tween(scale, 0.1, {Scale = self.BaseScale * 0.98}) end
            library.Runtime:Delay((reveal and 0.18 or 0.11) / library.Flags.AnimationSpeed, function()
                self:Destroy()
            end, scope)
        end
    end
    function record:Resize(nextSize, animate)
        self.RequestedSize = Vector2.new(math.max(80, nextSize.X), math.max(self.Attached and 24 or 80, nextSize.Y))
        local goal = UDim2.fromOffset(self.RequestedSize.X, self.RequestedSize.Y)
        if animate and not library.Flags.DisableAnimations then library.Animation:Tween(self.Root, 0.12, {Size = goal}, Enum.EasingStyle.Quint)
        else self.Root.Size = goal end
        manager:_refresh(self)
    end
    self.Entries[#self.Entries + 1] = record
    self.Active = record
    if owner and owner.Scope then
        owner.Scope:Give(record)
    else
        self.Scope:Give(record)
    end
    if not valid() or record.Destroyed then
        if not record.Destroyed then record:Destroy() end
        return nil
    end
    self:_position(record)
    local ok, detail = xpcall(function()
        builder(content, scope, record)
    end, debug.traceback)
    if not ok then
        record:Destroy()
        library:_Error(detail)
        return nil
    end
    record.Built = true
    if reveal then
        scale.Scale = record.BaseScale
        local goal = UDim2.fromOffset(record.RequestedSize.X, record.RequestedSize.Y)
        if not library.Flags.DisableAnimations then root.Size = UDim2.fromOffset(record.RequestedSize.X, 0) end
        library.Animation:Tween(root, 0.18, {Size = goal}, Enum.EasingStyle.Quint)
    else
        scale.Scale = record.BaseScale * (library.Flags.DisableAnimations and 1 or openingScale)
        library.Animation:Tween(scale, 0.12, {Scale = record.BaseScale})
        if not library.Flags.DisableAnimations and openingRotation ~= 0 then library.Animation:Tween(root, 0.16, {Rotation = 0}, Enum.EasingStyle.Quint) end
    end
    return record
end

function Popup:Close(instant)
    if self.Active then
        self.Active:Close(instant)
    end
end

function Popup:CloseOwner(owner)
    for _, record in ipairs(table.clone(self.Entries)) do
        local candidate = record.Owner
        while candidate do
            if candidate == owner then
                record:Destroy()
                break
            end
            candidate = candidate.Section or candidate.Owner or candidate.Tab or candidate.Window
            if candidate and getmetatable(candidate) == Ownership then
                break
            end
        end
    end
end

function Popup:Reflow()
    if self.Active then
        self:_refresh(self.Active)
    end
end

function Popup:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    for _, record in ipairs(table.clone(self.Entries)) do
        record:Destroy()
    end
    self.Scope:Destroy()
end

return Popup
end
__factories['Runtime'] = function(require)
local Runtime = {}
Runtime.__index = Runtime

function Runtime.new(signal, onError)
    return setmetatable({Signal = signal or game:GetService("RunService").Heartbeat, OnError = onError, Jobs = {}, NextId = 0, Time = 0, Connection = nil, Destroyed = false}, Runtime)
end

function Runtime:_connect()
    if not self.Connection then
        self.Connection = self.Signal:Connect(function(delta)
            self:Step(delta)
        end)
    end
end

function Runtime:_job(callback, delay, owner)
    if self.Destroyed or (owner and owner.Destroyed) then
        return {Active = false, Disconnect = function() end, Cancel = function() end, Destroy = function() end}
    end
    local scope = type(owner) == "table" and type(owner.Give) == "function" and owner or nil
    self.NextId += 1
    local runtime = self
    local job = {Id = self.NextId, Active = true, Callback = callback, Due = delay and self.Time + math.max(0, delay), Owner = scope}
    function job:Disconnect()
        if not self.Active then
            return
        end
        self.Active = false
        runtime.Jobs[self.Id] = nil
        if self.Owner then
            self.Owner:Remove(self)
            self.Owner = nil
        end
        self.Callback = nil
        if next(runtime.Jobs) == nil and runtime.Connection then
            runtime.Connection:Disconnect()
            runtime.Connection = nil
        end
    end
    job.Cancel = job.Disconnect
    job.Destroy = job.Disconnect
    self.Jobs[job.Id] = job
    if scope then
        scope:Give(job)
    end
    self:_connect()
    return job
end

function Runtime:Every(callback, owner)
    return self:_job(callback, nil, owner)
end

function Runtime:Delay(duration, callback, owner)
    return self:_job(callback, duration, owner)
end

function Runtime:Step(delta)
    if self.Destroyed then
        return
    end
    delta = tonumber(delta) or 0
    if delta ~= delta or delta == math.huge or delta == -math.huge then
        delta = 0
    else
        delta = math.max(0, delta)
    end
    self.Time += delta
    local jobs = {}
    for _, job in pairs(self.Jobs) do
        jobs[#jobs + 1] = job
    end
    table.sort(jobs, function(left, right)
        return left.Id < right.Id
    end)
    for _, job in ipairs(jobs) do
        if job.Active and (not job.Due or self.Time >= job.Due) then
            local callback = job.Callback
            if job.Due then
                job:Disconnect()
            end
            if not job.Owner or not job.Owner.Destroyed then
                local ok, detail = xpcall(function()
                    callback(delta, self.Time)
                end, debug.traceback)
                if not ok then
                    job:Disconnect()
                    if self.OnError then
                        pcall(self.OnError, detail)
                    else
                        warn(detail)
                    end
                end
            end
        end
    end
end

function Runtime:Snapshot()
    local timers, frames = 0, 0
    for _, job in pairs(self.Jobs) do
        if job.Due then
            timers += 1
        else
            frames += 1
        end
    end
    return {Jobs = timers + frames, Timers = timers, FrameTasks = frames, Connected = self.Connection ~= nil}
end

function Runtime:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    local jobs = table.clone(self.Jobs)
    for _, job in pairs(jobs) do
        job:Disconnect()
    end
    if self.Connection then
        self.Connection:Disconnect()
        self.Connection = nil
    end
end

return Runtime
end
__factories['RuntimeAdapter'] = function(require)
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
end
__factories['Settings'] = function(require)
local Util = require("Util")

return function(library, tab)
    local controls = {}
    local profiles = tab:Section({Name = "Profiles"})
    local initial = library.Config.Profile
    controls.Name = profiles:Input({Name = "Profile name", Default = initial, NoConfig = true, MaxLength = 48, Validate = function(value)
        return library.Config:NormalizeProfile(value) ~= nil, "Use a safe profile name (letters, numbers, underscore, hyphen)."
    end})
    local names = library.Config:List()
    if not table.find(names, initial) then names[#names + 1] = initial end
    controls.Profiles = profiles:Dropdown({Name = "Saved profiles", Options = names, Default = initial, Search = true, NoConfig = true})
    controls.Status = profiles:Label({Name = "Profile status", Text = "Active: " .. initial .. " • " .. library.Config.Folder, NoConfig = true, Height = 42})
    local function refresh(message)
        local available = library.Config:List()
        if #available == 0 then available = {library.Config.Profile} end
        controls.Profiles:SetOptions(available)
        controls.Status:Set(message or ("Active: " .. library.Config.Profile .. " • " .. library.Config.Folder), true)
    end
    local function report(ok, detail)
        library:Notify({Title = ok and "Configuration" or "Configuration failed", Type = ok and "Info" or "Warning", Text = tostring(detail or (ok and "Completed" or "Operation was rejected"))})
        refresh()
    end
    local function confirm(title, callback)
        return library:Confirm({Owner = controls.Status, Title = "Confirm profile action", Text = title, ConfirmText = "Confirm", Destructive = true, OnConfirm = callback})
    end
    controls.Save = profiles:Button({Name = "Save profile", Text = "Save", Callback = function() report(library:SaveConfig(controls.Name:Get())) end})
    controls.Reload = profiles:Button({Name = "Load selected", Text = "Load", Callback = function()
        local name = controls.Profiles:Get()
        local ok, detail = library:LoadConfig(name)
        if ok then controls.Name:Set(name, true) end
        report(ok, detail or (ok and "Loaded " .. name))
    end})
    controls.Duplicate = profiles:Button({Name = "Duplicate as name", Text = "Duplicate", Callback = function()
        report(library.Config:Duplicate(controls.Profiles:Get(), controls.Name:Get()))
    end})
    controls.Reset = profiles:Button({Name = "Reset controls", Text = "Reset...", Callback = function()
        confirm("Reset this profile to control defaults?", function()
            local defaults = {}
            for _, widget in ipairs(library.Widgets) do
                if widget.Flag and not widget.NoConfig then defaults[widget.Flag] = Util.Copy(widget.Default) end
            end
            local ok, detail = library:ApplyConfig(defaults)
            if ok then ok, detail = library:SaveConfig() end
            report(ok, detail)
        end)
    end})
    controls.Delete = profiles:Button({Name = "Delete selected", Text = "Delete...", Callback = function()
        local selected = controls.Profiles:Get()
        confirm("Delete profile '" .. selected .. "'?", function()
            local active = library.Config.Profile
            if string.lower(active) == string.lower(selected) then
                report(false, "Load another profile before deleting the active profile")
                return
            end
            local ok = library.Config:Delete(selected)
            if ok and library.Config:GetAutoload() == selected then
                local cleared, reason = library:ClearAutoload()
                if not cleared then report(false, "Profile deleted, but the startup marker could not be cleared: " .. tostring(reason)); return end
            end
            report(ok, ok and ("Deleted " .. selected) or "Profile deletion was not verified")
        end)
    end})
    profiles:Button({Name = "Autoload selected", Text = "Set autoload", Callback = function() local ok, detail = library:SetAutoload(controls.Profiles:Get()); report(ok, ok and "Autoload marker updated" or detail) end})
    profiles:Button({Name = "Disable autoload", Text = "Clear marker", Callback = function() local ok, detail = library:ClearAutoload(); report(ok, ok and "Autoload marker cleared" or detail) end})
    if library.Native:Has("setclipboard") then profiles:Button({Name = "Export profile", Text = "Copy config", Callback = function() local ok, detail = library:CopyConfig(); report(ok, ok and "Configuration copied" or detail) end}) end
    controls.Import = profiles:Button({Name = "Import profile", Text = "Import JSON...", Callback = function()
        library.Popup:Open(controls.Status, controls.Import.Root, Vector2.new(330, 220), function(content, scope, record)
            local title = library.Layout:Text(content, "Paste configuration JSON", {Role = "TextStrong", Weight = Enum.FontWeight.SemiBold})
            title.Size = UDim2.new(1, 0, 0, 26)
            local input = library.Layout:Text(content, "", {Class = "TextBox", Name = "ImportJSON", Role = "TextStrong", Wrap = true})
            input.MultiLine = true; input.TextYAlignment = Enum.TextYAlignment.Top
            input.Position = UDim2.fromOffset(0, 34); input.Size = UDim2.new(1, 0, 0, 112)
            local errorText = library.Layout:Text(content, "", {Role = "Error", Size = 11})
            errorText.Position = UDim2.fromOffset(0, 150); errorText.Size = UDim2.new(1, 0, 0, 20)
            local apply = library.Layout:Button(content, "Validate and import", scope)
            apply.Position = UDim2.fromOffset(0, 174); apply.Size = UDim2.new(1, 0, 0, 28)
            scope:Give(apply.Activated:Connect(function()
                local ok, detail = library:ImportConfig(input.Text)
                if ok then record:Close(true); report(true, "Configuration imported") else errorText.Text = tostring(detail) end
            end))
            input:CaptureFocus()
        end, {Name = "ImportConfig"})
    end})
    local appearance = tab:Section({Name = "Appearance"})
    local palettes = {}
    for name in pairs(library.Theme.Presets) do palettes[#palettes + 1] = name end
    table.sort(palettes)
    controls.Preset = appearance:Dropdown({Name = "Palette", Options = palettes, Search = true, Default = library.Theme.Preset or "Poncho", NoConfig = true, Callback = function(value)
        library.Theme:SetPreset(value); library:_QueueSave()
    end})
    controls.Density = appearance:Dropdown({Name = "Density", Options = {"Comfortable", "Compact"}, Default = library.Style.Density, NoConfig = true, Callback = function(value) library:SetStyle({Density = value}) end})
    controls.Radius = appearance:Slider({Name = "Corner radius", Min = 0, Max = 16, Default = library.Style.CornerRadius, NoConfig = true, Callback = function(value) library:SetStyle({CornerRadius = value}) end})
    controls.Borders = appearance:Slider({Name = "Border intensity", Min = 0, Max = 1, Step = 0.05, Decimals = 2, Default = library.Style.BorderIntensity, NoConfig = true, Callback = function(value) library:SetStyle({BorderIntensity = value}) end})
    controls.ControlBorders = appearance:Toggle({Name = "Control outlines", Default = library.Style.ControlBorders == true, NoConfig = true, Callback = function(value) library:SetStyle({ControlBorders = value}) end})
    controls.Scale = appearance:Slider({Name = "Interface scale", Min = 0.65, Max = 1.5, Step = 0.05, Decimals = 2, Default = library.Style.Scale, NoConfig = true, Callback = function(value) library:SetStyle({Scale = value}) end})
    controls.Transparency = appearance:Slider({Name = "Background transparency", Min = 0, Max = 0.9, Step = 0.05, Decimals = 2, Default = library.Style.BackgroundTransparency or 0, NoConfig = true, Callback = function(value) library:SetStyle({BackgroundTransparency = value}) end})
    controls.Accent = appearance:ColorPicker({Name = "Accent color", Default = library.Theme:Get("Accent"), NoConfig = true, Callback = function(value) library.Theme:Set("Accent", Color3.new(value.R, value.G, value.B), true) end})
    controls.Background = appearance:ColorPicker({Name = "Window color", Default = library.Theme:Get("Window"), NoConfig = true, Callback = function(value) library.Theme:Set("Window", Color3.new(value.R, value.G, value.B), true) end})
    local input = tab:Section({Name = "Input and motion"})
    controls.MenuKey = input:Keybind({Name = "Menu key", Default = library.ToggleKey, NoConfig = true})
    controls.MenuKey:OnChanged(function() library:SetToggleKey(controls.MenuKey:GetBinding()) end)
    controls.Speed = input:Slider({Name = "Motion speed", Min = 0.25, Max = 3, Step = 0.05, Decimals = 2, Default = library.Flags.AnimationSpeed, NoConfig = true, Callback = function(value) library:SetStyle({AnimationSpeed = value}) end})
    controls.RespectReducedMotion = input:Toggle({Name = "Respect Roblox reduced motion", Default = library.Flags.RespectReducedMotion ~= false, NoConfig = true, Callback = function(value) library:SetStyle({RespectReducedMotion = value}) end})
    controls.ReducedMotion = input:Toggle({Name = "Reduced motion", Default = library.ManualDisableAnimations == true, NoConfig = true, Callback = function(value) library:SetStyle({DisableAnimations = value}) end})
    input:Button({Name = "Find any control", Text = "Search...", Callback = function() library:OpenCommandPalette() end})
    local diagnostics = tab:Section({Name = "Diagnostics"})
    controls.Diagnostics = diagnostics:Label({Name = "Resources", Text = "Resource counters", Height = 60})
    local scope = controls.Diagnostics.Scope
    local function updateDiagnostics()
        scope:Clean("diagnostic-refresh")
        if controls.Diagnostics.Destroyed or not controls.Diagnostics:IsVisible() then return end
        local snapshot = library:Snapshot()
        local text = string.format("%d windows • %d controls • %d bindings\n%d clock jobs • %d popups • %d errors\nVersion %s", snapshot.Windows, snapshot.Widgets, snapshot.Bindings, snapshot.Runtime.Jobs, snapshot.Popups, #snapshot.Errors, snapshot.Version)
        if controls.Diagnostics:Get() ~= text then controls.Diagnostics:Set(text, true) end
        scope:Give(library.Runtime:Delay(0.5, updateDiagnostics, scope), "diagnostic-refresh")
    end
    local visibility = {tab.Page, tab.Window.Root, tab.Window.Body, diagnostics.Body, controls.Diagnostics.Root}
    if tab.Tab then visibility[#visibility + 1] = tab.Tab.Page end
    for _, instance in ipairs(visibility) do scope:Give(instance:GetPropertyChangedSignal("Visible"):Connect(updateDiagnostics)) end
    updateDiagnostics()
    scope:Give(library.Signals.ToggleKeyChanged:Connect(function(binding)
        controls.MenuKey:SetKeybind(binding, true)
    end))
    scope:Give(library.Theme.Changed:Connect(function()
        controls.Preset:Set(library.Theme.Preset, true)
        controls.Accent:Set(library.Theme:Get("Accent"), true)
        controls.Background:Set(library.Theme:Get("Window"), true)
    end))
    scope:Give(library.StyleChanged:Connect(function()
        controls.Density:Set(library.Style.Density, true)
        controls.Radius:Set(library.Style.CornerRadius, true)
        controls.Borders:Set(library.Style.BorderIntensity, true)
        controls.ControlBorders:Set(library.Style.ControlBorders == true, true)
        controls.Scale:Set(library.Style.Scale, true)
        controls.Transparency:Set(library.Style.BackgroundTransparency or 0, true)
        controls.Speed:Set(library.Flags.AnimationSpeed, true)
        controls.RespectReducedMotion:Set(library.Flags.RespectReducedMotion ~= false, true)
        controls.ReducedMotion:Set(library.ManualDisableAnimations == true, true)
    end))
    return controls
end
end
__factories['Signal'] = function(require)
local Signal = {}
Signal.__index = Signal

function Signal.new()
    return setmetatable({Listeners = {}, Waiters = {}, Destroyed = false}, Signal)
end

function Signal:Connect(callback)
    assert(type(callback) == "function", "Signal callback must be a function")
    local signal = self
    local record = {Callback = callback, Connected = not self.Destroyed}
    function record:Disconnect()
        if not self.Connected then
            return
        end
        self.Connected = false
        local index = table.find(signal.Listeners, self)
        if index then
            table.remove(signal.Listeners, index)
        end
        self.Callback = nil
    end
    record.Destroy = record.Disconnect
    if record.Connected then
        self.Listeners[#self.Listeners + 1] = record
    end
    return record
end

function Signal:Fire(...)
    if self.Destroyed then
        return
    end
    local args = table.pack(...)
    for _, record in ipairs(table.clone(self.Listeners)) do
        if record.Connected then
            task.spawn(function()
                if record.Connected and not self.Destroyed then
                    local ok, detail = xpcall(function()
                        record.Callback(table.unpack(args, 1, args.n))
                    end, debug.traceback)
                    if not ok then
                        warn(detail)
                    end
                end
            end)
        end
    end
end

function Signal:Wait()
    if self.Destroyed then
        return nil
    end
    local thread = coroutine.running()
    local connection
    local waiter = {Thread = thread, Active = true}
    self.Waiters[waiter] = true
    connection = self:Connect(function(...)
        if not waiter.Active then
            return
        end
        waiter.Active = false
        self.Waiters[waiter] = nil
        connection:Disconnect()
        task.spawn(thread, ...)
    end)
    waiter.Connection = connection
    return coroutine.yield()
end

function Signal:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    local waiters = {}
    for waiter in pairs(self.Waiters) do
        waiters[#waiters + 1] = waiter
    end
    for _, waiter in ipairs(waiters) do
        if waiter.Active then
            waiter.Active = false
            self.Waiters[waiter] = nil
            waiter.Connection:Disconnect()
            task.spawn(waiter.Thread)
        end
    end
    for _, record in ipairs(table.clone(self.Listeners)) do
        record:Disconnect()
    end
end

return Signal
end
__factories['Theme'] = function(require)
local Signal = require("Signal")
local Util = require("Util")

local Theme = {}
Theme.__index = Theme

local defaults = {
    Window = "#0D0D10", Surface = "#141417", SurfaceRaised = "#202024", SurfaceHover = "#2B2B31",
    Stroke = "#44444B", StrokeStrong = "#72727C", Accent = "#F2F2F5", AccentSoft = "#34343B", AccentWarm = "#F2DFC0",
    Rain = "#D8D8E1", Text = "#D2D2DB", TextStrong = "#F8F8FB", TextMuted = "#9898A6", TextDisabled = "#60606A",
    Success = "#A5D6B6", Warning = "#FFD166", Error = "#FF5C5C", Info = "#E6E6EB", Black = "#000000", White = "#FFFFFF", Transparent = "#FFFFFF",
}

Theme.Presets = {
    Poncho = {Window = "#101010", Surface = "#181818", SurfaceRaised = "#262626", SurfaceHover = "#323232", Stroke = "#454545", StrokeStrong = "#787878", Accent = "#F4F4F4", AccentSoft = "#353535", AccentWarm = "#F2DFC0", Rain = "#DADADA", Text = "#D4D4D4", TextStrong = "#F8F8F8", TextMuted = "#A0A0A0", TextDisabled = "#686868", Info = "#8FB9E8"},
    Mono = {},
    Graphite = {Window = "#111214", Surface = "#191B1E", SurfaceRaised = "#222429", SurfaceHover = "#2C2F35", Stroke = "#3C3F45", StrokeStrong = "#626873", Accent = "#ECEEF2", AccentSoft = "#30343B", Text = "#D1D5DC", TextStrong = "#F4F6F8", TextMuted = "#A0A6B0", TextDisabled = "#6D737E"},
    Slate = {Window = "#101318", Surface = "#191E26", SurfaceRaised = "#232A35", SurfaceHover = "#2D3745", Stroke = "#3D4858", StrokeStrong = "#63748D", Accent = "#8FB9E8", AccentSoft = "#293C52", Text = "#D1D8E2", TextStrong = "#F2F5FA", TextMuted = "#A2ADBD"},
    Sky = {Accent = "#85D6FF", AccentSoft = "#233641", AccentWarm = "#E8EDF5", Rain = "#C2E9FF", Info = "#85D6FF"},
    Warm = {Accent = "#FFD166", AccentSoft = "#3E3420", AccentWarm = "#FFE2A3", Rain = "#F3E4C0", Info = "#FFE2A3"},
    Obsidian = {Window = "#080808", Surface = "#101010", SurfaceRaised = "#1C1C1C", SurfaceHover = "#303030", Stroke = "#393939", StrokeStrong = "#858585", Accent = "#FFFFFF", AccentSoft = "#363636", Text = "#D8D8D8", TextStrong = "#FAFAFA", TextMuted = "#ABABAB", TextDisabled = "#737373"},
    Paper = {Window = "#FAFAFC", Surface = "#F0F0F4", SurfaceRaised = "#FFFFFF", SurfaceHover = "#E3E3EA", Stroke = "#C7C7D1", StrokeStrong = "#858593", Accent = "#23232B", AccentSoft = "#DBDBE5", AccentWarm = "#4E4E60", Text = "#363642", TextStrong = "#171720", TextMuted = "#5E5E70", TextDisabled = "#9393A0", Info = "#315E91", Success = "#3D7650", Warning = "#946613", Error = "#A23737"},
    Nord = {Window = "#171C24", Surface = "#202733", SurfaceRaised = "#2A3443", SurfaceHover = "#364457", Stroke = "#46556B", StrokeStrong = "#7E93AB", Accent = "#A9CBDD", AccentSoft = "#324D60", Text = "#D0D8E3", TextStrong = "#F3F6FA", TextMuted = "#A5B2C4", TextDisabled = "#738198", Info = "#A9CBDD"},
    Rose = {Window = "#181316", Surface = "#221A20", SurfaceRaised = "#30242C", SurfaceHover = "#44323D", Stroke = "#5C4353", StrokeStrong = "#94758A", Accent = "#EDB5CD", AccentSoft = "#4F3041", Text = "#E3D1DB", TextStrong = "#FCF5F9", TextMuted = "#B79BAA", TextDisabled = "#816A78", Info = "#D8BBD7"},
    Crimson = {Window = "#151112", Surface = "#21191B", SurfaceRaised = "#302327", SurfaceHover = "#453036", Stroke = "#5C3D45", StrokeStrong = "#986672", Accent = "#ED8E9F", AccentSoft = "#502F38", Text = "#E3D3D7", TextStrong = "#FFF5F7", TextMuted = "#BB9EA6", TextDisabled = "#816D73", Info = "#D7B2C7"},
    Forest = {Window = "#101713", Surface = "#18221C", SurfaceRaised = "#23322A", SurfaceHover = "#304539", Stroke = "#40594A", StrokeStrong = "#6F957E", Accent = "#AED5B9", AccentSoft = "#304C3B", Text = "#D1DFD5", TextStrong = "#F1FCF5", TextMuted = "#9EB5A6", TextDisabled = "#6C8274", Info = "#A3CFC3"},
    Amber = {Window = "#17140E", Surface = "#231E14", SurfaceRaised = "#342C1D", SurfaceHover = "#473C28", Stroke = "#5D4E32", StrokeStrong = "#9B8258", Accent = "#EAC486", AccentSoft = "#4F4029", Text = "#E0D8C8", TextStrong = "#FFF8E9", TextMuted = "#B9AA8C", TextDisabled = "#82765F", Info = "#DCC9A6"},
    Violet = {Window = "#15121D", Surface = "#201B2C", SurfaceRaised = "#2E263E", SurfaceHover = "#403556", Stroke = "#57476F", StrokeStrong = "#8F77B2", Accent = "#C7A9EC", AccentSoft = "#49355F", Text = "#DBD1E8", TextStrong = "#F9F4FF", TextMuted = "#AF9DC4", TextDisabled = "#7B6B90", Info = "#B8BAEC"},
}

function Theme.new(animation)
    local values = {}
    for name, hex in pairs(defaults) do
        values[name] = Util.ColorFromHex(hex)
    end
    return setmetatable({Values = values, Animation = animation, Bindings = {}, BindingIndex = {}, Changed = Signal.new(), Destroyed = false, Preset = "Mono"}, Theme)
end

function Theme:Get(name)
    return self.Values[name] or self.Values.Text
end

function Theme:Set(name, value, instant)
    if self.Destroyed or defaults[name] == nil then
        return false, "unknown theme role"
    end
    value = type(value) == "string" and Util.ColorFromHex(value) or value
    if typeof(value) ~= "Color3" then
        return false, "expected color or hex"
    end
    if self.Values[name] == value then return true end
    self.Values[name] = value
    for _, binding in ipairs(table.clone(self.Bindings)) do
        if not binding.Instance.Parent then
            binding:Disconnect()
        elseif binding.Role == name then
            local nextValue = binding.Override or value
            if instant then
                self.Animation:Cancel(binding.Instance, binding.Property)
                binding.Instance[binding.Property] = nextValue
            else
                self.Animation:Tween(binding.Instance, 0.14, {[binding.Property] = nextValue})
            end
        end
    end
    self.Changed:Fire(name, value)
    return true
end

function Theme:Import(values, instant)
    if self.Destroyed then return false, "theme is destroyed" end
    if type(values) ~= "table" then return false, "expected theme values" end
    local changed = {}
    for name, value in pairs(values) do
        if defaults[name] == nil then return false, "unknown theme role" end
        local color = type(value) == "string" and Util.ColorFromHex(value) or value
        if typeof(color) ~= "Color3" then return false, "expected color or hex" end
        if self.Values[name] ~= color then changed[name] = color end
    end
    if next(changed) == nil then return true, nil, false end
    for name, color in pairs(changed) do self.Values[name] = color end
    for _, binding in ipairs(table.clone(self.Bindings)) do
        if not binding.Instance.Parent then binding:Disconnect()
        elseif changed[binding.Role] then
            local value = binding.Override or changed[binding.Role]
            if instant then
                self.Animation:Cancel(binding.Instance, binding.Property)
                binding.Instance[binding.Property] = value
            else self.Animation:Tween(binding.Instance, 0.14, {[binding.Property] = value}) end
        end
    end
    self.Changed:Fire(nil, Util.Copy(changed))
    return true, nil, true
end

function Theme:SetPreset(name, instant)
    if self.Destroyed or not Theme.Presets[name] then
        return false, "unknown preset"
    end
    local previous = self.Preset
    self.Preset = name
    local values = Util.Merge(defaults, Theme.Presets[name])
    local ok, detail, changed = self:Import(values, instant)
    if not ok then self.Preset = previous; return false, detail end
    if not changed and previous ~= name then self.Changed:Fire("Preset", name) end
    return true
end

function Theme:Export()
    return Util.Copy(self.Values)
end

function Theme:Serialize()
    local values = {}
    for name, color in pairs(self.Values) do
        values[name] = Util.ColorToHex(color)
    end
    return values
end

function Theme:Bind(instance, role, property, override)
    local properties = self.BindingIndex[instance]
    local existing = properties and properties[property]
    if existing then
        existing.Role = role
        existing.Override = override
        instance[property] = override or self:Get(role)
        return existing
    end
    local theme = self
    local binding = {Instance = instance, Role = role, Property = property, Override = override, Connected = true, Index = #self.Bindings + 1}
    function binding:Disconnect()
        if not self.Connected then
            return
        end
        self.Connected = false
        local last = table.remove(theme.Bindings)
        if last ~= self then theme.Bindings[self.Index] = last; last.Index = self.Index end
        self.Index = nil
        local indexed = theme.BindingIndex[self.Instance]
        if indexed then
            indexed[self.Property] = nil
            if next(indexed) == nil then theme.BindingIndex[self.Instance] = nil end
        end
    end
    binding.Destroy = binding.Disconnect
    properties = properties or {}
    self.BindingIndex[instance] = properties
    properties[property] = binding
    self.Bindings[#self.Bindings + 1] = binding
    instance[property] = override or self:Get(role)
    return binding
end

function Theme:Override(instance, property, value, instant)
    local properties = self.BindingIndex[instance]
    local binding = properties and properties[property]
    if not binding then return end
    binding.Override = value
    if instant then instance[property] = value or self:Get(binding.Role)
    else self.Animation:Tween(instance, 0.14, {[property] = value or self:Get(binding.Role)}) end
end

function Theme:Unbind(instance)
    local properties = self.BindingIndex[instance]
    if not properties then return end
    for _, binding in pairs(table.clone(properties)) do binding:Disconnect() end
end

function Theme:UnbindTree(root)
    self:Unbind(root)
    for _, instance in ipairs(root:GetDescendants()) do self:Unbind(instance) end
end

function Theme:Destroy()
    self.Destroyed = true
    for _, binding in ipairs(table.clone(self.Bindings)) do
        binding:Disconnect()
    end
    self.Changed:Destroy()
end

return Theme
end
__factories['Toast'] = function(require)
local Util = require("Util")
local Ownership = require("Ownership")

local Toast = {}
Toast.__index = Toast

local function viewportBounds(library)
    local size
    pcall(function() size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize end)
    if typeof(size) ~= "Vector2" or size.X <= 0 or size.Y <= 0 then size = library.Layer.AbsoluteSize end
    local position = library.Layer.AbsolutePosition
    if typeof(position) ~= "Vector2" then position = Vector2.new(0, 0) end
    return {left = 0, top = 0, right = size.X, bottom = size.Y}, position
end

local function rectangle(instance)
    local ok, position, size = pcall(function() return instance.AbsolutePosition, instance.AbsoluteSize end)
    if not ok or typeof(position) ~= "Vector2" or typeof(size) ~= "Vector2" then return nil end
    return {left = position.X, top = position.Y, right = position.X + size.X, bottom = position.Y + size.Y}
end

local function contains(outer, inner, margin)
    return inner.left >= outer.left + margin and inner.top >= outer.top + margin and inner.right <= outer.right - margin and inner.bottom <= outer.bottom - margin
end

local function overlaps(left, right, gap)
    return left.left < right.right + gap and right.left < left.right + gap and left.top < right.bottom + gap and right.top < left.bottom + gap
end

local function blocked(library, rect)
    for _, window in ipairs(library.Windows or {}) do
        if window and not window.Destroyed then
            local target
            if window.Minimized then
                if window.RestoreHandle and window.RestoreHandle.Visible then target = window.RestoreHandle end
            elseif window.Visible and window.Root and window.Root.Visible then
                target = window.Root
            end
            local bounds = target and rectangle(target)
            if bounds and overlaps(rect, bounds, 8) then return true end
        end
    end
    for _, extra in ipairs(library.FloatingExtras or {}) do
        if extra and not extra.Destroyed and extra.Root and extra.Root.Visible then
            local bounds = rectangle(extra.Root)
            if bounds and overlaps(rect, bounds, 8) then return true end
        end
    end
    return false
end

local positions = {TopRight = true, TopCenter = true, TopLeft = true, Right = true, Left = true, BottomRight = true, BottomCenter = true, BottomLeft = true}

local function candidatePositions(preferred)
    local candidates, seen = {}, {}
    local function add(value)
        if positions[value] and not seen[value] then seen[value] = true; candidates[#candidates + 1] = value end
    end
    add(preferred)
    for _, value in ipairs({"BottomRight", "TopRight", "BottomLeft", "TopLeft", "TopCenter", "BottomCenter", "Right", "Left"}) do add(value) end
    return candidates
end

local function stackRects(entries, viewport, position, gap)
    local totalHeight = 0
    local dimensions = {}
    for index, entry in ipairs(entries) do
        local scale = entry.UIScale.Scale
        local root = entry.Root
        local width = root.Size.X.Offset * scale
        local height = root.Size.Y.Offset * scale
        dimensions[index] = {width = width, height = height}
        totalHeight += height
        if index > 1 then totalHeight += gap end
    end
    local topAligned = position:sub(1, 3) == "Top"
    local bottomAligned = position:sub(1, 6) == "Bottom"
    local rightAligned = position:find("Right", 1, true) ~= nil
    local leftAligned = position:find("Left", 1, true) ~= nil
    local x
    if rightAligned then x = viewport.right - 16
    elseif leftAligned then x = viewport.left + 16
    else x = (viewport.left + viewport.right) * 0.5 end
    local y
    if topAligned then y = viewport.top + 16
    elseif bottomAligned then y = viewport.bottom - 16
    else y = (viewport.top + viewport.bottom - totalHeight) * 0.5 end
    local rects = {}
    if bottomAligned then
        y = viewport.bottom - 16
        for index, dimension in ipairs(dimensions) do
            local left
            if rightAligned then left = x - dimension.width
            elseif leftAligned then left = x
            else left = x - dimension.width * 0.5 end
            y -= dimension.height
            rects[index] = {left = left, top = y, right = left + dimension.width, bottom = y + dimension.height}
            y -= gap
        end
        return rects
    end
    for index, dimension in ipairs(dimensions) do
        local left
        if rightAligned then left = x - dimension.width
        elseif leftAligned then left = x
        else left = x - dimension.width * 0.5 end
        rects[index] = {left = left, top = y, right = left + dimension.width, bottom = y + dimension.height}
        y += dimension.height + gap
    end
    return rects
end

function Toast.new(library)
    local self = setmetatable({Library = library, Scope = Ownership.new(), Entries = {}, AllEntries = {}, Counter = 0, Limit = 3, Position = "BottomRight", PreferredPosition = "BottomRight", Destroyed = false, PlacementBlocked = false}, Toast)
    for _, property in ipairs({"AbsolutePosition", "AbsoluteSize"}) do
        local ok, signal = pcall(function() return library.Layer:GetPropertyChangedSignal(property) end)
        if ok then self.Scope:Give(signal:Connect(function() self:_layout() end)) end
    end
    if library.StyleChanged then self.Scope:Give(library.StyleChanged:Connect(function() self:_layout() end)) end
    return self
end

function Toast:_layout()
    local library = self.Library
    local viewport, parentPosition = viewportBounds(library)
    local count = #self.Entries
    if count == 0 then self.PlacementBlocked = false; return true end
    for _, entry in ipairs(self.Entries) do
        entry.UIScale.Scale = math.min(library.Style.Scale, math.max(0.1, (viewport.right - viewport.left - 32) / entry.Root.Size.X.Offset))
    end
    local selected, selectedRects, visibleCount
    for limit = count, 1, -1 do
        local visibleEntries = {}
        for index = 1, limit do visibleEntries[index] = self.Entries[index] end
        for _, position in ipairs(candidatePositions(self.PreferredPosition)) do
            local rects = stackRects(visibleEntries, viewport, position, 18)
            local clear = true
            for _, rect in ipairs(rects) do
                if not contains(viewport, rect, 8) or blocked(library, rect) then clear = false; break end
            end
            if clear then
                selected, selectedRects, visibleCount = position, rects, limit
                break
            end
        end
        if selected then break end
    end
    self.PlacementBlocked = selected == nil
    for index, entry in ipairs(self.Entries) do
        local rect = selected and index <= visibleCount and selectedRects[index]
        if rect then
            entry.Root.AnchorPoint = Vector2.new(0, 0)
            entry.Root.Position = UDim2.fromOffset(rect.left - parentPosition.X, rect.top - parentPosition.Y)
            entry.Root.Visible = true
            entry.PlacementBlocked = false
        else
            entry.Root.Visible = false
            entry.PlacementBlocked = true
        end
    end
    if selected then self.Position = selected end
    return selected ~= nil
end

function Toast:_remove(entry)
    if not entry or entry.Removed or entry.Destroyed then return end
    entry.Removed = true
    Util.Remove(self.Entries, entry)
    entry.Root.Visible = false
    if self.Library.Flags.DisableAnimations then entry:Destroy()
    else self.Library.Runtime:Delay(0.17 / self.Library.Flags.AnimationSpeed, function() entry:Destroy() end, entry.Scope) end
    self:_layout()
end

function Toast:Push(options)
    if self.Destroyed then return nil end
    options = type(options) == "string" and {Text = options} or options or {}
    local library = self.Library
    if type(options.Position) == "string" and positions[options.Position] then self.PreferredPosition = options.Position end
    local width = math.min(320, math.max(120, (library.Layer.AbsoluteSize.X - 32) / library.Style.Scale))
    local text = tostring(options.Text or "")
    local bodyHeight = math.max(17, math.ceil(library.Layout:MeasureWrapped(text, math.max(1, width - 32), 12).Y))
    local height = 52 + bodyHeight
    local scope = Ownership.new()
    local root = Util.Create("Frame", {Name = "Toast", BackgroundColor3 = library.Theme:Get("Black"), Size = UDim2.fromOffset(width, height), Position = UDim2.fromOffset(library.Layer.AbsoluteSize.X + width + 16, library.Layer.AbsoluteSize.Y - 16), Visible = false}, library.NotificationLayer)
    library.Theme:Bind(root, "Black", "BackgroundColor3")
    library.Layout:Round(root, 16)
    library.Layout:Stroke(root, "Stroke", 0.5)
    local kind = tostring(options.Type or "Info"):lower()
    local role = (kind == "warning" or kind == "caution") and "Warning" or kind == "error" and "Error" or kind == "success" and "Success" or "Info"
    local symbol = role == "Warning" and "⚠" or role == "Error" and "!" or role == "Success" and "✓" or "i"
    local icon = library.Layout:Text(root, symbol, {Name = "TypeIcon", Role = role, Size = 17, Align = Enum.TextXAlignment.Center})
    icon.Position = UDim2.fromOffset(12, 10); icon.Size = UDim2.fromOffset(24, 24)
    local title = library.Layout:Text(root, options.Title or options.Type or "Notification", {Role = "TextStrong", Size = 13, Weight = Enum.FontWeight.SemiBold})
    title.Position = UDim2.fromOffset(44, 12); title.Size = UDim2.new(1, -86, 0, 18)
    local body = library.Layout:Text(root, text, {Role = "Text", Size = 12, Wrap = true})
    body.Position = UDim2.fromOffset(16, 36); body.Size = UDim2.new(1, -32, 0, bodyHeight)
    body.TextYAlignment = Enum.TextYAlignment.Top
    local close = library.Layout:Text(root, "×", {Class = "TextButton", Name = "Dismiss", Size = 15, Align = Enum.TextXAlignment.Center})
    close.BackgroundTransparency = 0
    library.Layout:Round(close, 6)
    close.Position = UDim2.new(1, -32, 0, 9); close.Size = UDim2.fromOffset(22, 22)
    library.Theme:Unbind(close)
    close.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    close.TextColor3 = Color3.new(1, 1, 1)
    local rail = Util.Create("Frame", {Name = "DurationTrack", BackgroundColor3 = Color3.fromRGB(36, 36, 40), Position = UDim2.new(0, 14, 1, -7), Size = UDim2.new(1, -28, 0, 2)}, root)
    local progress = Util.Create("Frame", {Name = "Duration", BackgroundColor3 = library.Theme:Get("White"), Size = UDim2.fromScale(1, 1)}, rail)
    library.Theme:Bind(progress, "White", "BackgroundColor3")
    local uiScale = Util.Create("UIScale", {Scale = library.Style.Scale}, root)
    self.Counter += 1
    local manager = self
    local entry = {Id = self.Counter, Root = root, Progress = progress, Scope = scope, UIScale = uiScale, Priority = options.Priority == true, Removed = false, Destroyed = false}
    function entry:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true; self.Removed = true
        Util.Remove(manager.Entries, self)
        manager.AllEntries[self] = nil
        manager.Scope:Remove(self)
        self.Scope:Destroy()
        library:_DisposeTree(self.Root)
    end
    function entry:Dismiss() manager:_remove(self) end
    self.Scope:Give(entry)
    self.AllEntries[entry] = true
    table.insert(self.Entries, 1, entry)
    scope:Give(close.Activated:Connect(function() entry:Dismiss() end))
    local duration = math.max(0, Util.Finite(options.Duration, 4))
    if duration > 0 then
        entry.Remaining = duration
        library.Runtime:Every(function(delta)
            if entry.PlacementBlocked or library.Visible == false then return end
            entry.Remaining = math.max(0, entry.Remaining - delta)
            progress.Size = UDim2.fromScale(Util.Clamp(entry.Remaining / duration, 0, 1), 1)
            if entry.Remaining <= 0 then entry:Dismiss() end
        end, scope)
    else rail.Visible = false end
    local normal = 0
    for _, item in ipairs(self.Entries) do if not item.Priority then normal += 1 end end
    for index = #self.Entries, 1, -1 do
        if normal <= self.Limit then break end
        local item = self.Entries[index]
        if not item.Priority then self:_remove(item); normal -= 1 end
    end
    self:_layout()
    return entry
end

function Toast:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Scope:Destroy()
    table.clear(self.Entries); table.clear(self.AllEntries)
end

return Toast
end
__factories['Util'] = function(require)
local Util = {}

function Util.Finite(value, fallback)
    local numeric = tonumber(value)
    if not numeric or numeric ~= numeric or math.abs(numeric) == math.huge then
        return fallback
    end
    return numeric
end

function Util.Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function Util.Round(value, decimals)
    local scale = 10 ^ (decimals or 0)
    return math.floor(value * scale + 0.5) / scale
end

function Util.Copy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local result = {}
    seen[value] = result
    for key, item in pairs(value) do
        result[Util.Copy(key, seen)] = Util.Copy(item, seen)
    end
    return result
end

function Util.Merge(base, overlay)
    local result = Util.Copy(base or {})
    for key, value in pairs(overlay or {}) do
        if type(value) == "table" and type(result[key]) == "table" then
            result[key] = Util.Merge(result[key], value)
        else
            result[key] = Util.Copy(value)
        end
    end
    return result
end

function Util.Safe(callback, ...)
    if type(callback) ~= "function" then
        return nil
    end
    local args = table.pack(...)
    local ok, result = xpcall(function()
        return callback(table.unpack(args, 1, args.n))
    end, debug.traceback)
    if not ok then
        warn(result)
        return nil, result
    end
    return result
end

function Util.Create(className, properties, parent)
    local instance = Instance.new(className)
    local finalParent = parent
    if instance:IsA("GuiObject") then
        instance.BorderSizePixel = 0
        instance.ZIndex = 1
    end
    if instance:IsA("GuiButton") then
        instance.AutoButtonColor = false
    end
    for key, value in pairs(properties or {}) do
        if key == "Parent" then
            finalParent = value
        else
            instance[key] = value
        end
    end
    instance.Parent = finalParent
    return instance
end

function Util.Bind(instance, eventName, callback)
    return instance[eventName]:Connect(callback)
end

function Util.ColorFromHex(value)
    if type(value) ~= "string" then
        return nil
    end
    local hex = value:match("^#?(%x+)$")
    if not hex then
        return nil
    end
    if #hex == 3 then
        hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2)
    end
    if #hex ~= 6 then
        return nil
    end
    return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end

function Util.ColorToHex(color)
    return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

function Util.FormatNumber(value, decimals)
    return string.format("%." .. tostring(decimals or 0) .. "f", value)
end

function Util.GetViewport()
    local camera = workspace.CurrentCamera
    return camera and camera.ViewportSize or Vector2.new(1920, 1080)
end

function Util.Contains(instance, position)
    if not instance or not instance.Parent or not instance.Visible then
        return false
    end
    local origin, size = instance.AbsolutePosition, instance.AbsoluteSize
    return position.X >= origin.X and position.Y >= origin.Y and position.X <= origin.X + size.X and position.Y <= origin.Y + size.Y
end

function Util.Visible(instance)
    while instance and not instance:IsA("ScreenGui") do
        if instance:IsA("GuiObject") and not instance.Visible then
            return false
        end
        instance = instance.Parent
    end
    return instance ~= nil
end

function Util.Remove(list, value)
    local index = table.find(list, value)
    if index then
        table.remove(list, index)
    end
end

function Util.GetOrCreate(parent, className, name)
    return parent:FindFirstChild(name) or Util.Create(className, {Name = name}, parent)
end

return Util
end
__factories['Widgets'] = function(require)
local Signal = require("Signal")
local Util = require("Util")
local Ownership = require("Ownership")
local ColorWheel = require("ColorWheel")

local Widgets = {}
local Base = {}
Base.__index = Base

local function pressing(input)
    return input and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch)
end

local function position(input)
    if not input or not input.Position then return nil end
    return Vector2.new(input.Position.X, input.Position.Y)
end

local function canInteract(self, target, point, resolvePointer)
    local check = self.Library.CanInteract
    if type(check) ~= "function" then return true end
    if point == nil and resolvePointer ~= false and type(self.Library.PointerPosition) == "function" then
        local ok, current = pcall(self.Library.PointerPosition, self.Library)
        if ok then point = current end
    end
    if point == nil and resolvePointer ~= false and self.Library.Input and self.Library.Input.UserInputService then
        local ok, current = pcall(function() return self.Library.Input.UserInputService:GetMouseLocation() end)
        if ok then point = current end
    end
    return check(self.Library, target, point) ~= false
end

function Base.new(context, options, kind)
    local library = context.Library
    local self = setmetatable({Library = library, Section = context.Section, Context = context, Kind = kind, Name = options.Name or kind, Flag = options.Flag, Default = options.Default, Value = options.Default, NoConfig = options.NoConfig == true, Scope = Ownership.new(nil, function(detail) library:_Error(detail) end), Changed = Signal.new(), Enabled = options.Disabled ~= true, Destroyed = false, Pinned = false, Tooltip = options.Tooltip, Callback = options.Callback, OptionsSpec = options, Height = options.Height, ControlWidth = options.ControlWidth or 160}, Base)
    self.Root = Util.Create("Frame", {Name = self.Name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, library.Layout:Tokens().Row)}, context.Container)
    self.Title = library.Layout:Text(self.Root, self.Name, {Role = "Text", Size = library.Layout:Tokens().Font})
    self.ControlContainer = Util.Create("Frame", {Name = "ControlArea", BackgroundTransparency = 1}, self.Root)
    self.Info = library.Layout:Button(self.Root, "i", self.Scope, {Name = "Info", TextSize = 10, Border = false, Motion = false, Padding = 0})
    self.Info.AnchorPoint = Vector2.new(1, 0.5)
    self.Info.Size = UDim2.fromOffset(16, 16)
    self.Info.Selectable = false
    self.Info.ZIndex = 2
    self.Info.Visible = self.Tooltip ~= nil and self.Tooltip ~= ""
    self.Scope:Give(self.Changed)
    self.Scope:Give(self.Info.MouseEnter:Connect(function()
        if self:_CanInteract(self.Info) then library:_ShowTooltip(self.Tooltip, self.Info) end
    end))
    self.Scope:Give(self.Info.MouseLeave:Connect(function()
        if library.TooltipAnchor == self.Info then library:_HideTooltip() end
    end))
    self.Scope:Give(library.Theme.Changed:Connect(function() if self.Render then self:Render() end end))
    self.Scope:Give(library.Context:Attach(self.Root, self))
    if context.Section then context.Section.Scope:Give(self) end
    library:_RegisterWidget(self)
    return self
end

function Base:_connect(connection) return self.Scope:Give(connection) end
function Base:_CanInteract(target, point, resolvePointer) return canInteract(self, target or self.Control or self.Root, point, resolvePointer) end
function Base:OnChanged(callback) return self.Changed:Connect(callback) end
function Base:Get() return Util.Copy(self.Value) end
function Base:Serialize() return self:Get() end
function Base:Validate(value) return value end

function Base:_Initial(fallback)
    self.Default = Util.Copy(fallback)
    local value = self.PendingValue
    self.PendingValue = nil
    if value == nil then return fallback end
    local normalized, detail = self:Validate(value)
    if detail then self.Library:_Error(self.Name .. ": " .. detail); return fallback end
    return normalized
end

function Base:_Notify()
    if self.Destroyed then return end
    self.Changed:Fire(self:Get(), self)
    Util.Safe(self.Callback, self:Get(), self)
end

function Base:_emit(value, silent)
    if self.Destroyed then return false, "widget is destroyed" end
    self.Value = Util.Copy(value)
    if self.Flag then self.Library:_SetFlag(self.Flag, self:Serialize(), self.NoConfig, silent) end
    if not silent then self:_Notify() end
    return true
end

function Base:Refresh(width)
    if self.Destroyed then return end
    local tokens = self.Library.Layout:Tokens()
    width = width or self.Root.AbsoluteSize.X
    self.Width = width
    self.Title.TextSize = tokens.Font
    self.Title.TextColor3 = self.Library.Theme:Get(self.Enabled and "Text" or "TextDisabled")
    if self.Info then self.Info.Visible = self.Tooltip ~= nil and self.Tooltip ~= "" end
    local infoInset = self.Info and self.Info.Visible and 24 or 0
    local available = math.max(1, width)
    local control = math.min(self.ControlWidth, available)
    local stacked = self.FullWidth or available < control + 102
    if self.Kind == "Label" then
        self.Title.Visible = false
        self.ControlContainer.Position = UDim2.fromOffset(0, 0)
        self.ControlContainer.Size = UDim2.new(1, -infoInset, 1, 0)
        if self.Info then self.Info.Position = UDim2.new(1, 0, 0.5, 0) end
        self.Root.Size = UDim2.new(1, 0, 0, self.Height or tokens.Row)
    elseif stacked then
        self.Title.Size = UDim2.new(1, -infoInset, 0, 20)
        self.ControlContainer.Position = UDim2.fromOffset(0, 24)
        self.ControlContainer.Size = UDim2.new(1, 0, 0, self.ControlHeight or tokens.Control)
        if self.Info then self.Info.Position = UDim2.new(1, 0, 0, 10) end
        self.Root.Size = UDim2.new(1, 0, 0, self.Height or (24 + (self.ControlHeight or tokens.Control)))
    else
        self.Title.Size = UDim2.new(1, -control - 12 - infoInset, 1, 0)
        self.ControlContainer.Position = UDim2.new(1, -control, 0.5, -(self.ControlHeight or tokens.Control) / 2)
        self.ControlContainer.Size = UDim2.fromOffset(control, self.ControlHeight or tokens.Control)
        if self.Info then self.Info.Position = UDim2.new(1, -control - 4, 0.5, 0) end
        self.Root.Size = UDim2.new(1, 0, 0, self.Height or math.max(tokens.Row, self.ControlHeight or tokens.Control))
    end
    if self.Control and (self.Control:IsA("TextButton") or self.Control:IsA("TextBox")) then
        self.Library.Theme:Bind(self.Control, self.Enabled and "TextStrong" or "TextDisabled", "TextColor3")
        self.Library.Theme:Bind(self.Control, self.Control:IsA("TextBox") and "Window" or self.Enabled and "SurfaceRaised" or "Surface", "BackgroundColor3")
    end
end

function Base:SetVisible(visible)
    self.RequestedVisible = visible == true
    return self:_RefreshDependencies()
end

function Base:_RefreshDependencies()
    if self.Destroyed then return end
    local visible = self.RequestedVisible ~= false
    for flag, condition in pairs(self.Dependencies or {}) do
        local value = self.Library:GetFlag(flag)
        if type(condition) == "function" then
            local ok, result = pcall(condition, value)
            if not ok then self.Library:_Error(result) end
            visible = visible and ok and result == true
        else visible = visible and value == condition end
    end
    self.Root.Visible = visible
    if not visible then
        self.Library.Popup:CloseOwner(self)
        self.Library.Input:CancelDrag(self)
        if self._CancelPointer then self:_CancelPointer() end
        self.Scope:Clean("capture")
        self.Library:_HideTooltip()
    end
    if self.Section then self.Section:Refresh() end
end

function Base:DependsOn(flag, condition)
    assert(type(flag) == "string", "dependency flag must be a string")
    self.Dependencies = self.Dependencies or {}
    self.Dependencies[flag] = condition == nil and true or condition
    if not self.DependencyObserver then
        self.DependencyObserver = self.Library.StateChanged:Connect(function(changed)
            if self.Dependencies and self.Dependencies[changed] ~= nil then self:_RefreshDependencies() end
        end)
        self.Scope:Give(self.DependencyObserver, "dependency-observer")
    end
    self:_RefreshDependencies()
    return self
end

function Base:ClearDependencies()
    self.Scope:Clean("dependency-observer")
    self.DependencyObserver = nil
    self.Dependencies = nil
    self:_RefreshDependencies()
    return self
end

function Base:IsVisible() return not self.Destroyed and Util.Visible(self.Root) end
function Base:SetTooltip(text)
    self.Tooltip = text
    self:Refresh(self.Width)
    if self.Library.TooltipAnchor == self.Info or self.Library.TooltipAnchor == self.Root then self.Library:_ShowTooltip(text, self.Info) end
end
function Base:SetEnabled(enabled)
    self.Enabled = enabled == true
    if not self.Enabled then
        self.Library.Popup:CloseOwner(self)
        self.Library.Input:CancelDrag(self)
        if self._CancelPointer then self:_CancelPointer() end
        self.Scope:Clean("capture")
        if self._ReleaseBinding then self:_ReleaseBinding(true) end
        self.Scope:Clean("binding")
        self.BindingConnection = nil
    elseif self._BindInput then
        self:_BindInput()
    end
    if self.Control and self.Control:IsA("TextBox") then self.Control.TextEditable = self.Enabled end
    if self.Control and self.Control:IsA("GuiButton") then self.Control.Selectable = self.Enabled end
    self:Refresh(self.Width)
    if self.Render then self:Render() end
end

function Base:Destroy()
    if self.Destroyed or self.Destroying then return end
    self.Destroying = true
    if self._ReleaseBinding then self:_ReleaseBinding(true) end
    if self._CancelPointer then self:_CancelPointer() end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Library.Input:CancelDrag(self)
    if self.Section then
        self.Section.Scope:Remove(self)
        Util.Remove(self.Section.Widgets, self)
    end
    self.Scope:Destroy()
    self.Library:_UnregisterWidget(self)
    self.Library:_DisposeTree(self.Root)
    if self.Section and not self.Section.Destroyed then self.Section:Refresh() end
end

local function field(self, className, text, options)
    local control
    if className == "TextButton" then
        control = self.Library.Layout:Button(self.ControlContainer, text or "", self.Scope, Util.Merge({Name = "Control", TextSize = 13, Border = self.OptionsSpec.Border, Motion = self.OptionsSpec.Motion, Padding = self.OptionsSpec.Padding}, options or {}))
    else
        control = self.Library.Layout:Text(self.ControlContainer, text or "", {Class = className, Name = "Control", Role = "TextStrong", Size = 13})
        control.BackgroundTransparency = 0
        self.Library.Theme:Bind(control, "Window", "BackgroundColor3")
        self.Library.Layout:Round(control)
        self.Library.Layout:Stroke(control, "Stroke", 0.55, true)
        Util.Create("UIPadding", {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)}, control)
    end
    control.Size = UDim2.fromScale(1, 1)
    if control:IsA("TextBox") then control.TextEditable = self.Enabled end
    if control:IsA("GuiButton") then control.Selectable = self.Enabled end
    self.Control = control
    return control
end

local function bindingSpec(self)
    local binding = self.Binding
    local key, modifiers = binding, {}
    if type(binding) == "table" then key = binding.Key; modifiers = binding.Modifiers or {} end
    local names = {}
    for _, modifier in ipairs(modifiers) do names[#names + 1] = modifier.Name end
    return {Key = key and key.Name or "None", Modifiers = names, Mode = self.BindingMode}
end

local BINDING_MODES = {Toggle = true, Hold = true, Always = true, Disabled = true}

local function parseToggleBinding(library, value)
    local mode = "Toggle"
    if type(value) == "table" and rawget(value, "Mode") ~= nil then mode = value.Mode end
    if not BINDING_MODES[mode] then return nil, nil, "invalid keybind mode" end
    if value == "None" then return nil, mode end
    if type(value) == "table" and value.Key == "None" then
        local modifiers = value.Modifiers
        if modifiers ~= nil and (type(modifiers) ~= "table" or next(modifiers) ~= nil) then return nil, nil, "invalid keybind" end
        return nil, mode
    end
    local parsed = library.Input:Parse(value)
    if not parsed then return nil, nil, "invalid keybind" end
    return parsed, mode
end

local function bindable(self, options)
    self.BindingMode = options.Mode or "Toggle"
    self.Binding = self.Library.Input:Parse(options.Keybind or options.Binding)
    self.Active = self.BindingMode == "Always"
    self.Activated = self.Scope:Give(Signal.new())
    function self:GetBinding() return Util.Copy(self.Binding) end
    function self:BindingSpec() return bindingSpec(self) end
    function self:GetMode() return self.BindingMode end
    function self:_ReleaseBinding(force, silent)
        local handle = self.BindingConnection
        local mode = handle and handle.Record.Mode
        local release = mode == "Hold" or (mode == "Always" and (force or self.BindingMode ~= "Always"))
        if release and (self.Active or handle:GetState()) then
            self.Active = false
            if self.Kind == "Toggle" then self:Set(false, silent)
            elseif not silent then
                self.Activated:Fire(false, self)
                Util.Safe(self.ActivationCallback, false, self)
            end
        end
    end
    function self:_BindInput(silent)
        self:_ReleaseBinding(false, silent)
        self.Scope:Clean("binding")
        self.BindingConnection = nil
        self.Active = false
        if not self.Enabled then return end
        local mode = self.BindingMode
        if mode == "Disabled" then self.Active = false end
        if self.Binding or mode == "Always" then
            local handle = self.Library.Input:Bind(self.Binding, function(_, _, _, phase, active)
                if self.Destroyed or not self.Enabled then return end
                if mode == "Toggle" and phase ~= "Ended" and self.Kind == "Toggle" then
                    self:Set(not self.Value)
                    self.Active = self.Value
                else
                    self.Active = active == true
                    if self.Kind == "Toggle" then self:Set(self.Active) end
                end
                if self.Kind == "Keybind" and not (silent and phase == "Initial") then
                    self.Activated:Fire(self.Active, self)
                    Util.Safe(self.ActivationCallback, self.Active, self)
                end
                if self.Render then self:Render() end
            end, {Mode = mode})
            self.Scope:Give(handle, "binding")
            self.BindingConnection = handle
            self.Active = handle:GetState()
        end
    end
    function self:SetKeybind(value, silent)
        local parsed = self.Library.Input:Parse(value)
        if value ~= nil and value ~= "None" and not parsed then return false, "invalid keybind" end
        self.Binding = parsed
        self:_BindInput(silent)
        if self.Kind == "Keybind" then self:_emit(self.Library.Input:Label(parsed), silent)
        else self:_emit(self.Value, silent) end
        if self.Render then self:Render() end
        return true
    end
    function self:SetMode(mode, silent)
        if mode ~= "Toggle" and mode ~= "Hold" and mode ~= "Always" and mode ~= "Disabled" then return false, "invalid mode" end
        self.BindingMode = mode
        self:_BindInput(silent)
        self:_emit(self.Value, silent)
        if self.Render then self:Render() end
        return true
    end
    function self:Clear() return self:SetKeybind(nil) end
    function self:Capture()
        if not self.Enabled then return nil end
        self.Scope:Clean("capture")
        self.Capturing = true
        if self.Render then self:Render() end
        local token
        token = self.Library.Input:Capture(function(value)
            self.Scope:Remove(token)
            self.Capturing = false
            self:SetKeybind(value)
            local conflicts = self.Library.Input:Conflicts(value, self.BindingConnection and self.BindingConnection.Record)
            if #conflicts > 0 then self.Library:Notify({Title = "Shared keybind", Text = "This key is already used. Both actions remain explicit.", Type = "Warning"}) end
        end, nil, {Timeout = 8, OnCancel = function()
            self.Capturing = false
            if not self.Destroyed and self.Render then self:Render() end
        end})
        self.Scope:Give(token, "capture")
        return token
    end
end

function Widgets.Toggle(context, options)
    options = options or {}
    local self = Base.new(context, options, "Toggle")
    self.ControlWidth = options.Keybind and 130 or 38
    local switch = field(self, "TextButton", "", {Transparent = true, Border = false, Motion = false, Padding = 0})
    local track = Util.Create("Frame", {Name = "Track", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(34, 18)}, switch)
    self.Library.Layout:Round(track, 9)
    local knob = Util.Create("Frame", {Name = "Knob", BackgroundColor3 = self.Library.Theme:Get("Window"), Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(12, 12)}, track)
    self.Library.Layout:Round(knob, 6)
    local badge = self.Library.Layout:Text(switch, "", {Name = "BindingBadge", Role = "TextMuted", Size = 11})
    badge.Size = UDim2.new(1, -42, 1, 0)
    bindable(self, options)
    function self:Render()
        track.BackgroundColor3 = self.Library.Theme:Get(not self.Enabled and "SurfaceRaised" or self.Value and "Accent" or "SurfaceHover")
        knob.BackgroundColor3 = self.Library.Theme:Get(not self.Enabled and "TextDisabled" or self.Value and "Window" or "TextMuted")
        local goal = UDim2.fromOffset(self.Value and 19 or 3, 3)
        if knob.Position ~= goal then self.Library.Animation:Spring(knob, "Position", goal, {Stiffness = 300, Damping = 24}) end
        badge.Text = self.Capturing and "Press key..." or (self.Binding and self.Library.Input:Label(self.Binding) or "")
        self.ControlWidth = self.Binding and math.min(160, self.Library.Layout:Measure(badge.Text, 11) + 48) or 38
    end
    function self:Validate(value)
        if type(value) == "boolean" then return value end
        if type(value) == "table" and type(value.Value) == "boolean" then
            if rawget(value, "Binding") ~= nil then
                local _, _, detail = parseToggleBinding(self.Library, value.Binding)
                if detail then return nil, detail end
            end
            return value
        end
        return nil, "expected boolean"
    end
    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        if type(normalized) == "table" then
            if rawget(normalized, "Binding") ~= nil then
                local binding, mode, bindingDetail = parseToggleBinding(self.Library, normalized.Binding)
                if bindingDetail then return false, bindingDetail end
                self.BindingMode = mode
                self.Binding = binding
                self:_BindInput(silent)
            end
            normalized = normalized.Value
        end
        self:_emit(normalized, silent); self:Render()
        return true
    end
    function self:Serialize()
        if self.Binding or self.BindingMode ~= "Toggle" then return {Value = self.BindingMode ~= "Hold" and self.Value or false, Binding = self:BindingSpec()} end
        return self.Value
    end
    self:Set(self:_Initial(options.Default == true), true)
    self:_BindInput()
    self.Scope:Give(switch.Activated:Connect(function() if self.Enabled then self:Set(not self.Value) end end))
    return self
end

function Widgets.Button(context, options)
    options = options or {}
    local self = Base.new(context, options, "Button")
    self.Callback = nil
    local button = field(self, "TextButton", options.Text or self.Name)
    local holdDuration = options.HoldDuration ~= nil and math.max(0, Util.Finite(options.HoldDuration, 0)) or nil
    local wash, glow, halo, caption, washCaption
    if holdDuration ~= nil then
        button.ClipsDescendants = true
        wash = Util.Create("Frame", {Name = "HoldWash", Active = false, BackgroundColor3 = self.Library.Theme:Get("AccentWarm"), BackgroundTransparency = 0.22, ClipsDescendants = true, Size = UDim2.fromScale(0, 1), ZIndex = button.ZIndex + 1}, button)
        self.Library.Theme:Bind(wash, "AccentWarm", "BackgroundColor3")
        self.Library.Layout:Round(wash)
        Util.Create("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0)})}, wash)
        glow = Util.Create("Frame", {Name = "HoldGlow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 24, 1, 0), BackgroundColor3 = self.Library.Theme:Get("AccentWarm"), BackgroundTransparency = 0.18, Visible = false, ZIndex = button.ZIndex + 1}, button)
        self.Library.Theme:Bind(glow, "AccentWarm", "BackgroundColor3")
        Util.Create("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1)})}, glow)
        halo = Util.Create("UIStroke", {Name = "HoldHalo", Color = self.Library.Theme:Get("AccentWarm"), Thickness = 1.5, Transparency = 1}, button)
        self.Library.Theme:Bind(halo, "AccentWarm", "Color")
        caption = self.Library.Layout:Text(button, button.Text, {Name = "HoldCaption", Role = "TextStrong", Size = button.TextSize, Weight = Enum.FontWeight.SemiBold, Align = Enum.TextXAlignment.Center, ZIndex = button.ZIndex + 2})
        caption.Size = UDim2.fromScale(1, 1)
        washCaption = self.Library.Layout:Text(wash, button.Text, {Name = "HoldWashCaption", Role = "Window", Size = button.TextSize, Weight = Enum.FontWeight.SemiBold, Align = Enum.TextXAlignment.Center, ZIndex = button.ZIndex + 3})
        washCaption.Size = UDim2.fromScale(1, 1)
        button.TextTransparency = 1
        local refresh = self.Refresh
        function self:Refresh(width)
            refresh(self, width)
            self.Library.Theme:Bind(caption, self.Enabled and "TextStrong" or "TextDisabled", "TextColor3")
            self.Library.Theme:Bind(washCaption, "Window", "TextColor3")
        end
    end
    local singleStamp
    function self:Activate(held)
        if not self.Enabled or self.Destroyed then return false end
        if holdDuration ~= nil and (held or 0) < holdDuration then return false end
        if options.DoubleAction then
            local now = os.clock()
            local threshold = Util.Finite(options.DoubleAction.Window, 0.28)
            if singleStamp and now - singleStamp <= threshold then
                self.Scope:Clean("single-action"); singleStamp = nil
                Util.Safe(options.DoubleAction.Callback, self)
            else
                singleStamp = now
                self.Scope:Give(self.Library.Runtime:Delay(threshold, function()
                    singleStamp = nil; Util.Safe(options.Callback, self)
                end, self.Scope), "single-action")
            end
        else Util.Safe(options.Callback, self) end
        return true
    end
    function self:_SetHoldProgress(progress)
        if wash then
            local value = Util.Clamp(progress, 0, 1)
            wash.Size = UDim2.fromScale(value, 1)
            washCaption.Size = UDim2.new(value > 0 and 1 / value or 1, 0, 1, 0)
            glow.Position = UDim2.fromScale(value, 0.5)
            glow.Visible = value > 0
            halo.Transparency = value > 0 and 0.65 - value * 0.3 or 1
        end
    end
    function self:_CancelHold()
        self.Scope:Clean("hold-progress")
        self.Hold = nil
        self:_SetHoldProgress(0)
    end
    function self:_CompleteHold(hold)
        if self.Hold ~= hold or hold.Activated then return false end
        if hold.Pointer and (not hold.Point or not Util.Contains(button, hold.Point) or not self:_CanInteract(button, hold.Point, false)) then
            self:_CancelHold()
            return false
        end
        hold.Activated = true
        self.Scope:Clean("hold-progress")
        self:_SetHoldProgress(1)
        return self:Activate(math.max(hold.Elapsed, holdDuration or 0))
    end
    function self:_BeginHold(input)
        if not self.Enabled or self.Destroyed or holdDuration == nil then return false end
        self:_CancelHold()
        local hold = {Elapsed = 0, StartedAt = os.clock(), Activated = false, Pointer = input ~= nil, Point = position(input)}
        self.Hold = hold
        self:_SetHoldProgress(0)
        if holdDuration > 0 then
            self.Scope:Give(self.Library.Runtime:Every(function(delta)
                if self.Hold ~= hold then return end
                hold.Elapsed = math.max(hold.Elapsed + math.max(0, delta or 0), os.clock() - hold.StartedAt)
                self:_SetHoldProgress(hold.Elapsed / holdDuration)
                if hold.Elapsed >= holdDuration then self:_CompleteHold(hold) end
            end), "hold-progress")
        end
        if input then
            self.Library.Input:Drag(self, input, function(point)
                if self.Hold ~= hold then return end
                local allowed = point and Util.Contains(button, point) and self:_CanInteract(button, point, false)
                if self.Hold ~= hold then return end
                if not allowed then self:_CancelHold()
                else hold.Point = point end
            end, function(point, _, cancelled)
                if self.Hold ~= hold then return end
                local active = hold
                if cancelled or not point or not Util.Contains(button, point) then
                    self:_CancelHold()
                    return
                end
                active.Point = point
                if holdDuration == 0 then
                    self:_CompleteHold(active)
                else
                    active.Elapsed = math.max(active.Elapsed, os.clock() - active.StartedAt)
                    self:_SetHoldProgress(active.Elapsed / holdDuration)
                    if active.Elapsed >= holdDuration then self:_CompleteHold(active) end
                end
                self:_CancelHold()
            end)
        end
        return true
    end
    self._CancelPointer = function() self:_CancelHold() end
    if holdDuration ~= nil then
        self.Scope:Give(button.InputBegan:Connect(function(input)
            local point = position(input)
            if not pressing(input) or not self.Enabled or not self:_CanInteract(button, point) then return end
            self:_BeginHold(input)
        end))
    else self.Scope:Give(button.Activated:Connect(function(input)
        local pointer = pressing(input) and position(input) or nil
        if self:_CanInteract(button, pointer, pointer ~= nil) then self:Activate() end
    end)) end
    function self:Set(value, silent) return self:_emit(value, silent) end
    return self
end

function Widgets.Slider(context, options)
    options = options or {}
    local self = Base.new(context, options, "Slider")
    self.Min = Util.Finite(options.Min or options.Minimum, 0)
    self.Max = Util.Finite(options.Max or options.Maximum, 100)
    self.Step = Util.Finite(options.Step, 1)
    assert(self.Max >= self.Min and self.Step > 0, "invalid slider range or step")
    self.Decimals = math.floor(Util.Clamp(Util.Finite(options.Decimals, self.Step < 1 and 2 or 0), 0, 6))
    self.Suffix = options.Suffix or (options.Percent and "%" or "")
    self.ControlWidth = 100
    self.ControlHeight = 24
    local valueBox = field(self, "TextBox", "")
    valueBox.TextXAlignment = Enum.TextXAlignment.Right
    local bar = Util.Create("TextButton", {Name = "SliderBar", Text = "", BackgroundColor3 = self.Library.Theme:Get("SurfaceHover"), Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 5)}, self.Root)
    self.Library.Layout:Round(bar, 3)
    self.Library.Theme:Bind(bar, "SurfaceHover", "BackgroundColor3")
    local fill = Util.Create("Frame", {Name = "Fill", BackgroundColor3 = self.Library.Theme:Get("Accent"), Size = UDim2.fromScale(0, 1)}, bar)
    self.Library.Layout:Round(fill, 3)
    self.Library.Theme:Bind(fill, "Accent", "BackgroundColor3")
    local thumb = Util.Create("Frame", {Name = "Thumb", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = self.Library.Theme:Get("White"), Position = UDim2.fromScale(0, 0.5)}, bar)
    self.Library.Layout:Round(thumb, 5)
    local thumbScale = Util.Create("UIScale", {Name = "DragScale", Scale = 1}, thumb)
    local hit = Util.Create("TextButton", {Name = "SliderHitbox", Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -8), Size = UDim2.new(1, 0, 0, 22), ZIndex = 3}, bar)
    function self:_SetDragging(active)
        active = active == true and self.Enabled
        if self.Dragging == active then return end
        self.Dragging = active
        thumbScale.Scale = active and 1.35 or 1
    end
    self._CancelPointer = function() self:_SetDragging(false) end
    function self:Validate(value)
        local numeric = Util.Finite(value, nil)
        if not numeric then return nil, "expected a finite number" end
        return Util.Clamp(Util.Round(math.floor((numeric - self.Min) / self.Step + 0.5) * self.Step + self.Min, self.Decimals), self.Min, self.Max)
    end
    function self:GetAlpha() return self.Max == self.Min and 0 or (self.Value - self.Min) / (self.Max - self.Min) end
    function self:Render()
        fill.Size = UDim2.fromScale(self:GetAlpha(), 1)
        thumb.Position = UDim2.fromScale(self:GetAlpha(), 0.5)
        valueBox.Text = Util.FormatNumber(self.Value, self.Decimals) .. self.Suffix
    end
    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        self:_emit(normalized, silent); self:Render(); return true
    end
    function self:Refresh(width)
        Base.Refresh(self, width)
        self.Title.Size = UDim2.new(1, -110 - (self.Info and self.Info.Visible and 24 or 0), 0, 26)
        self.ControlContainer.Position = UDim2.new(1, -100, 0, 0)
        self.ControlContainer.Size = UDim2.fromOffset(100, 24)
        self.Root.Size = UDim2.new(1, 0, 0, self.Height or 48)
    end
    function self:SetFromPosition(point)
        local alpha = Util.Clamp((point.X - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
        return self:Set(self.Min + (self.Max - self.Min) * alpha)
    end
    self.Scope:Give(hit.InputBegan:Connect(function(input)
        local point = position(input)
        if not pressing(input) or not self.Enabled or not self:_CanInteract(hit, point) then return end
        self:_SetDragging(true)
        self:SetFromPosition(point)
        self.Library.Input:Drag(self, input, function(nextPoint) self:SetFromPosition(nextPoint) end, function()
            self:_SetDragging(false)
        end)
    end))
    self.Scope:Give(valueBox.FocusLost:Connect(function()
        if not self.Enabled then self:Render(); return end
        local text = valueBox.Text
        if self.Suffix ~= "" and text:sub(-#self.Suffix) == self.Suffix then text = text:sub(1, -#self.Suffix - 1) end
        local ok = self:Set(text)
        if not ok then self:Render() end
    end))
    self:Set(self:_Initial(Util.Finite(options.Default, self.Min)), true)
    return self
end

function Widgets.Dropdown(context, options)
    options = options or {}
    local self = Base.new(context, options, "Dropdown")
    self.Options = Util.Copy(options.Options or {})
    self.Multi = options.Multi == true or options.MultiSelect == true
    self.Search = options.Search == true
    local selector = field(self, "TextButton", "")
    function self:Validate(value)
        if self.Multi then
            if type(value) ~= "table" then return nil, "expected selected options" end
            local selected = {}
            for _, item in ipairs(value) do
                if not table.find(self.Options, item) then return nil, "unknown option: " .. tostring(item) end
                if not table.find(selected, item) then selected[#selected + 1] = item end
            end
            return selected
        end
        if value == nil and #self.Options == 0 then return nil end
        if not table.find(self.Options, value) then return nil, "unknown option: " .. tostring(value) end
        return value
    end
    function self:Render()
        local values = {}
        if self.Multi then for _, value in ipairs(self.Value or {}) do values[#values + 1] = tostring(value) end end
        local selected = self.Multi and (#values > 0 and table.concat(values, ", ") or "None") or self.Value
        selector.Text = (selected == nil and "None" or tostring(selected)) .. "  ▾"
    end
    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        self:_emit(normalized, silent); self:Render(); return true
    end
    function self:Close()
        if self.PopupRecord then self.PopupRecord:Close() end
    end
    function self:Open()
        if not self.Enabled then return nil end
        if self.PopupRecord and self.PopupRecord.Opened then self:Close(); return nil end
        local height = math.min(300, #self.Options * 30 + (self.Search and 40 or 0) + 16)
        local width = selector.AbsoluteSize.X / math.max(0.01, self.Library.Style.Scale)
        if width <= 1 then width = self.ControlWidth end
        width = math.max(80, width)
        self.PopupRecord = self.Library.Popup:Open(self, selector, Vector2.new(width, height), function(content, scope)
            local query
            local list = Util.Create("ScrollingFrame", {Name = "Options", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3}, content)
            Util.Create("UIListLayout", {Padding = UDim.new(0, 4)}, list)
            if self.Search then
                query = self.Library.Layout:Text(content, "", {Class = "TextBox", Name = "Search", Role = "TextStrong"})
                query.PlaceholderText = "Search options..."; query.Size = UDim2.new(1, 0, 0, 28)
                list.Position = UDim2.fromOffset(0, 36); list.Size = UDim2.new(1, 0, 1, -36)
            end
            local rows = {}
            local function update()
                for item, button in pairs(rows) do
                    local chosen = self.Multi and table.find(self.Value, item) ~= nil or self.Value == item
                    button.Text = (chosen and "•  " or "    ") .. tostring(item)
                    button.BackgroundColor3 = self.Library.Theme:Get(chosen and "AccentSoft" or "SurfaceRaised")
                    button.Visible = not query or query.Text == "" or tostring(item):lower():find(query.Text:lower(), 1, true) ~= nil
                end
            end
            for _, item in ipairs(self.Options) do
                local button = self.Library.Layout:Button(list, tostring(item), scope, {Align = Enum.TextXAlignment.Left})
                button.Size = UDim2.new(1, -4, 0, 28); rows[item] = button
                scope:Give(button.Activated:Connect(function(input)
                    local pointer = pressing(input) and position(input) or nil
                    if not self:_CanInteract(button, pointer, pointer ~= nil) then return end
                    if self.Multi then
                        local selected = Util.Copy(self.Value)
                        if table.find(selected, item) then Util.Remove(selected, item) else selected[#selected + 1] = item end
                        self:Set(selected); update()
                    else self:Set(item); self:Close() end
                end))
            end
            if query then scope:Give(query:GetPropertyChangedSignal("Text"):Connect(update)) end
            update()
        end, {Name = "DropdownPopup", Attached = true, RevealFrom = "Top", Gap = 0, OnClose = function() self.Opened = false; self.Popup = nil end})
        self.Opened = self.PopupRecord ~= nil
        self.Popup = self.PopupRecord and self.PopupRecord.Root
        return self.PopupRecord
    end
    function self:SetOptions(values)
        self:Close()
        self.Options = {}
        for _, item in ipairs(values) do if not table.find(self.Options, item) then self.Options[#self.Options + 1] = item end end
        if self.Multi then
            local selected = {}
            for _, item in ipairs(self.Value or {}) do if table.find(self.Options, item) then selected[#selected + 1] = item end end
            self:Set(selected)
        elseif not table.find(self.Options, self.Value) then self:Set(self.Options[1]) end
    end
    function self:Add(value)
        local values = Util.Copy(self.Options); values[#values + 1] = value; self:SetOptions(values)
    end
    function self:Remove(value)
        local values = Util.Copy(self.Options); Util.Remove(values, value); self:SetOptions(values)
    end
    self.Scope:Give(selector.Activated:Connect(function(input)
        local pointer = pressing(input) and position(input) or nil
        if self:_CanInteract(selector, pointer, pointer ~= nil) then self:Open() end
    end))
    local initial = options.Default
    if initial == nil then initial = self.Multi and {} or self.Options[1] end
    self:Set(self:_Initial(initial), true)
    return self
end

local function normalizeColor(value)
    if typeof(value) == "Color3" then return {R = value.R, G = value.G, B = value.B, A = 1} end
    if type(value) == "string" then
        local color = Util.ColorFromHex(value)
        if not color then return nil, "expected #RGB or #RRGGBB" end
        return {R = color.R, G = color.G, B = color.B, A = 1}
    end
    if type(value) ~= "table" then return nil, "expected a color" end
    local result = {}
    for _, name in ipairs({"R", "G", "B", "A"}) do
        local numeric = Util.Finite(value[name], name == "A" and 1 or nil)
        if numeric == nil then return nil, "invalid color channel" end
        result[name] = Util.Clamp(numeric, 0, 1)
    end
    return result
end

local function checker(parent, name)
    local board = Util.Create("Frame", {Name = name, BackgroundColor3 = Color3.fromRGB(54, 56, 62), ClipsDescendants = true, Size = UDim2.fromScale(1, 1)}, parent)
    for row = 0, 1 do
        for column = 0, 1 do
            if (row + column) % 2 == 0 then
                Util.Create("Frame", {BackgroundColor3 = Color3.fromRGB(76, 79, 86), Position = UDim2.new(column * 0.5, 0, row * 0.5, 0), Size = UDim2.fromScale(0.5, 0.5)}, board)
            end
        end
    end
    return board
end

local function wheelFallback(parent)
    local fallback = Util.Create("Frame", {Name = "WheelFallback", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)}, parent)
    for index = 0, 11 do
        local ray = Util.Create("Frame", {AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromHSV(index / 12, 1, 1), Position = UDim2.fromScale(0.5, 0.5), Rotation = index * 30, Size = UDim2.fromOffset(24, 94)}, fallback)
        ray.BackgroundTransparency = 0.08
    end
    Util.Create("Frame", {Name = "WheelFallbackCenter", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.22, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(58, 58)}, fallback)
    return fallback
end

function Widgets.ColorPicker(context, options)
    options = options or {}
    local self = Base.new(context, options, "ColorPicker")
    self.Adapter = self.Library.Adapter or self.Library.Native
    self.ControlWidth = 104
    self.Hue = 0
    self.Saturation = 0
    self._CancelPointer = function()
        self.Library.Input:CancelDrag(self)
    end
    local swatch = field(self, "TextButton", "")
    local fill = Util.Create("Frame", {Name = "ColorSwatch", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12)}, swatch)
    self.Library.Layout:Round(fill, 3)

    function self:Validate(value) return normalizeColor(value) end
    function self:GetColor() return Color3.new(self.Value.R, self.Value.G, self.Value.B) end

    function self:_HSV()
        local hue, saturation, value = self:GetColor():ToHSV()
        if value > 0.0001 then
            self.Hue = hue
            self.Saturation = saturation
        end
        return self.Hue or hue or 0, self.Saturation or saturation or 0, value
    end

    function self:SetHSV(hue, saturation, value, alpha, silent)
        hue = Util.Finite(hue, nil)
        saturation = Util.Finite(saturation, nil)
        value = Util.Finite(value, nil)
        alpha = alpha == nil and self.Value.A or Util.Finite(alpha, nil)
        if hue == nil or saturation == nil or value == nil or alpha == nil then return false, "invalid HSV color" end
        hue = hue - math.floor(hue)
        saturation = Util.Clamp(saturation, 0, 1)
        value = Util.Clamp(value, 0, 1)
        alpha = Util.Clamp(alpha, 0, 1)
        self.Hue = hue
        self.Saturation = saturation
        local color = Color3.fromHSV(hue, saturation, value)
        return self:Set({R = color.R, G = color.G, B = color.B, A = alpha}, silent)
    end

    function self:SetWheelPoint(point, silent)
        local wheel = self.Wheel
        if not wheel or not wheel.Parent then return false, "color wheel is not open" end
        local x = Util.Finite(point and point.X, nil)
        local y = Util.Finite(point and point.Y, nil)
        if x == nil or y == nil then return false, "expected wheel point" end
        local size = wheel.AbsoluteSize
        local radius = math.max(1, math.min(size.X, size.Y) / 2)
        local center = wheel.AbsolutePosition + size / 2
        local dx = (x - center.X) / radius
        local dy = (y - center.Y) / radius
        local saturation = math.sqrt(dx * dx + dy * dy)
        if saturation > 1 then dx /= saturation; dy /= saturation; saturation = 1 end
        local hue = math.atan2(dy, dx) / (2 * math.pi)
        if hue < 0 then hue += 1 end
        local _, _, value = self:_HSV()
        return self:SetHSV(hue, saturation, value, self.Value.A, silent)
    end

    function self:_PointerAllowed(target, point)
        return self:_CanInteract(target, point, false)
    end

    function self:Render()
        local color = self:GetColor()
        local hue, saturation = self:_HSV()
        fill.BackgroundColor3 = color
        fill.BackgroundTransparency = 1 - self.Value.A
        if self.RenderPopup then self.RenderPopup(hue, saturation) end
    end

    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        local hue, saturation, value = Color3.new(normalized.R, normalized.G, normalized.B):ToHSV()
        if value > 0.0001 then
            self.Hue = hue
            self.Saturation = saturation
        end
        self:_emit(normalized, silent)
        self:Render()
        return true
    end

    function self:Open()
        if not self.Enabled then return nil end
        local record
        record = self.Library.Popup:Open(self, swatch, Vector2.new(272, 304), function(content, scope, popup)
            local title = self.Library.Layout:Text(content, self.Name, {Role = "TextStrong", Weight = Enum.FontWeight.SemiBold})
            title.Size = UDim2.new(1, 0, 0, 20)

            local preview = Util.Create("Frame", {Name = "ColorPreview", Position = UDim2.fromOffset(0, 26), Size = UDim2.fromOffset(84, 34)}, content)
            self.Library.Layout:Round(preview, 6)
            checker(preview, "PreviewAlpha")
            local currentPreview = Util.Create("Frame", {Name = "CurrentPreview", BackgroundColor3 = self:GetColor(), Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), ZIndex = 2}, preview)
            self.Library.Layout:Round(currentPreview, 5)
            local previewValue = self.Library.Layout:Text(preview, "", {Name = "PreviewValue", Role = "TextStrong", Size = 12, Align = Enum.TextXAlignment.Right, ZIndex = 3})
            previewValue.Position = UDim2.fromOffset(10, 0)
            previewValue.Size = UDim2.new(1, -20, 1, 0)

            local wheel = Util.Create("Frame", {Name = "HueWheel", BackgroundColor3 = Color3.fromRGB(48, 50, 56), ClipsDescendants = true, Position = UDim2.fromOffset(0, 70), Size = UDim2.fromOffset(150, 150)}, content)
            self.Library.Layout:Round(wheel, 999)
            self.Library.Layout:Stroke(wheel, "StrokeStrong", 0.15)
            self.Wheel = wheel
            local assetReady, asset = ColorWheel.Asset(self.Adapter)
            self.WheelAssetError = assetReady and nil or asset
            if assetReady then
                Util.Create("ImageLabel", {Name = "WheelImage", BackgroundTransparency = 1, Image = asset, Size = UDim2.fromScale(1, 1)}, wheel)
            else
                wheelFallback(wheel)
            end
            local wheelMarker = Util.Create("Frame", {Name = "WheelMarker", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), ZIndex = 4}, wheel)
            self.Library.Layout:Round(wheelMarker, 99)
            self.Library.Layout:Stroke(wheelMarker, "Black", 0)
            local wheelHit = Util.Create("TextButton", {Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5}, wheel)

            local function makeTrack(name, label, y)
                local text = self.Library.Layout:Text(content, label, {Name = name .. "Label", Role = "TextMuted", Size = 11})
                text.Position = UDim2.fromOffset(162, y)
                text.Size = UDim2.new(1, -162, 0, 12)
                local track = Util.Create("Frame", {Name = name, BackgroundColor3 = Color3.fromRGB(50, 52, 58), Position = UDim2.fromOffset(162, y + 16), Size = UDim2.new(1, -162, 0, 10)}, content)
                self.Library.Layout:Round(track, 5)
                local color = Util.Create("Frame", {Name = name .. "Color", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1)}, track)
                self.Library.Layout:Round(color, 5)
                local gradient = Util.Create("UIGradient", {}, color)
                local marker = Util.Create("Frame", {Name = name .. "Marker", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 14), ZIndex = 3}, track)
                self.Library.Layout:Round(marker, 3)
                self.Library.Layout:Stroke(marker, "Black", 0)
                local hit = Util.Create("TextButton", {Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -5), Size = UDim2.new(1, 0, 1, 10), ZIndex = 4}, track)
                return track, color, gradient, marker, hit
            end

            local saturationTrack, _, saturationGradient, saturationMarker, saturationHit = makeTrack("Saturation", "Saturation", 72)
            local valueTrack, _, valueGradient, valueMarker, valueHit = makeTrack("Value", "Value", 116)
            local alphaTrack, alphaColor, alphaGradient, alphaMarker, alphaHit = makeTrack("Alpha", "Alpha", 160)
            checker(alphaTrack, "AlphaChecker")
            alphaColor.ZIndex = 2
            alphaGradient.Transparency = NumberSequence.new(1, 0)

            local hexLabel = self.Library.Layout:Text(content, "Hex color", {Name = "HexLabel", Role = "TextMuted", Size = 11})
            hexLabel.Position = UDim2.fromOffset(92, 26)
            hexLabel.Size = UDim2.new(1, -92, 0, 10)
            local hex = self.Library.Layout:Text(content, "", {Class = "TextBox", Name = "Hex", Role = "TextStrong", Size = 12})
            hex.PlaceholderText = "#RGB or #RRGGBB"
            hex.Position = UDim2.fromOffset(92, 38)
            hex.Size = UDim2.new(1, -92, 0, 22)
            hex.BackgroundTransparency = 0
            self.Library.Theme:Bind(hex, "Window", "BackgroundColor3")
            self.Library.Layout:Round(hex, 6)
            local precise = self.Library.Layout:Button(content, "RGB & alpha controls", scope, {Name = "PreciseEntryButton", Align = Enum.TextXAlignment.Left, Padding = 9, TextSize = 12})
            precise.Position = UDim2.fromOffset(0, 232)
            precise.Size = UDim2.new(1, 0, 0, 24)
            local entries = Util.Create("Frame", {Name = "PreciseEntry", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 264), Size = UDim2.new(1, 0, 0, 72), Visible = self.PreciseExpanded == true}, content)
            local alphaBox = self.Library.Layout:Text(entries, "", {Class = "TextBox", Name = "AlphaValue", Role = "TextStrong", Size = 12, Align = Enum.TextXAlignment.Center})
            alphaBox.Position = UDim2.fromOffset(0, 0)
            alphaBox.Size = UDim2.new(1, 0, 0, 26)
            alphaBox.BackgroundTransparency = 0
            self.Library.Theme:Bind(alphaBox, "Window", "BackgroundColor3")
            self.Library.Layout:Round(alphaBox, 6)
            local channels = {}
            for index, name in ipairs({"R", "G", "B"}) do
                local box = self.Library.Layout:Text(entries, "", {Class = "TextBox", Name = name, Role = "TextStrong", Size = 12, Align = Enum.TextXAlignment.Center})
                box.Position = UDim2.new((index - 1) / 3, 0, 0, 34)
                box.Size = UDim2.new(1 / 3, -5, 0, 26)
                box.BackgroundTransparency = 0
                self.Library.Theme:Bind(box, "Window", "BackgroundColor3")
                self.Library.Layout:Round(box, 6)
                channels[name] = box
            end
            local status = self.Library.Layout:Text(content, "Hex saves on focus loss • drag the wheel for hue", {Name = "PickerStatus", Role = "TextMuted", Size = 11})
            status.Position = UDim2.fromOffset(0, 264)
            status.Size = UDim2.new(1, 0, 0, 16)

            local function refreshSize()
                entries.Visible = self.PreciseExpanded == true
                status.Visible = true
                status.Position = UDim2.fromOffset(0, entries.Visible and 340 or 264)
                precise.Text = entries.Visible and "Hide RGB & alpha controls" or "RGB & alpha controls"
                popup:Resize(Vector2.new(272, entries.Visible and 376 or 304))
            end

            self.RenderPopup = function()
                local hue, saturation, value = self:_HSV()
                local angle = hue * 2 * math.pi
                wheelMarker.Position = UDim2.new(0.5 + math.cos(angle) * saturation * 0.5, 0, 0.5 + math.sin(angle) * saturation * 0.5, 0)
                saturationGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(hue, 1, 1))
                valueGradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(hue, saturation, 1))
                alphaColor.BackgroundColor3 = self:GetColor()
                saturationMarker.Position = UDim2.new(saturation, 0, 0.5, 0)
                valueMarker.Position = UDim2.new(value, 0, 0.5, 0)
                alphaMarker.Position = UDim2.new(self.Value.A, 0, 0.5, 0)
                currentPreview.BackgroundColor3 = self:GetColor()
                currentPreview.BackgroundTransparency = 1 - self.Value.A
                previewValue.Text = tostring(math.floor(self.Value.A * 100 + 0.5)) .. "%"
                hex.Text = Util.ColorToHex(self:GetColor())
                alphaBox.Text = tostring(math.floor(self.Value.A * 100 + 0.5)) .. "%"
                for name, box in pairs(channels) do box.Text = tostring(math.floor(self.Value[name] * 255 + 0.5)) end
            end

            function self:SetTrackPoint(track, kind, point)
                local horizontal = Util.Clamp((point.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
                local hue, saturation, value = self:_HSV()
                if kind == "Saturation" then return self:SetHSV(hue, horizontal, value, self.Value.A) end
                if kind == "Value" then return self:SetHSV(hue, saturation, horizontal, self.Value.A) end
                return self:SetHSV(hue, saturation, value, horizontal)
            end

            local function drag(target, input, update)
                if not pressing(input) then return end
                local point = position(input)
                if not self:_PointerAllowed(target, point) then return end
                update(point)
                scope:Give(self.Library.Input:Drag(self, input, function(nextPoint)
                    if self:_PointerAllowed(target, nextPoint) then update(nextPoint) end
                end), "color-drag")
            end

            scope:Give(wheelHit.InputBegan:Connect(function(input)
                drag(wheel, input, function(point) self:SetWheelPoint(point) end)
            end))
            scope:Give(saturationHit.InputBegan:Connect(function(input)
                drag(saturationTrack, input, function(point) self:SetTrackPoint(saturationTrack, "Saturation", point) end)
            end))
            scope:Give(valueHit.InputBegan:Connect(function(input)
                drag(valueTrack, input, function(point) self:SetTrackPoint(valueTrack, "Value", point) end)
            end))
            scope:Give(alphaHit.InputBegan:Connect(function(input)
                drag(alphaTrack, input, function(point) self:SetTrackPoint(alphaTrack, "Alpha", point) end)
            end))
            scope:Give(precise.Activated:Connect(function()
                self.PreciseExpanded = not entries.Visible
                refreshSize()
            end))
            scope:Give(hex.FocusLost:Connect(function()
                local color = Util.ColorFromHex(hex.Text)
                if color then
                    self:Set({R = color.R, G = color.G, B = color.B, A = self.Value.A})
                    status.Text = "Hex saved • drag the wheel for hue"
                else
                    status.Text = "Enter #RGB or #RRGGBB"
                end
            end))
            scope:Give(alphaBox.FocusLost:Connect(function()
                local alpha = Util.Finite(alphaBox.Text:gsub("%%", ""), nil)
                if alpha then
                    local hue, saturation, value = self:_HSV()
                    self:SetHSV(hue, saturation, value, Util.Clamp(alpha / 100, 0, 1))
                else
                    self:Render()
                end
            end))
            for name, box in pairs(channels) do
                scope:Give(box.FocusLost:Connect(function()
                    local channel = Util.Finite(box.Text, nil)
                    if channel then
                        local nextValue = self:Get()
                        nextValue[name] = Util.Clamp(channel, 0, 255) / 255
                        self:Set(nextValue)
                    else
                        self:Render()
                    end
                end))
            end
            refreshSize()
            self:Render()
        end, {Name = "ColorPopup", OnClose = function()
            self.Library.Input:CancelDrag(self)
            if self.PopupRecord == record then self.PopupRecord = nil end
            self.RenderPopup = nil
            self.Popup = nil
            self.Wheel = nil
        end})
        self.PopupRecord = record
        self.Popup = record and record.Root
        return record
    end

    self.Scope:Give(swatch.Activated:Connect(function() self:Open() end))
    self:Set(self:_Initial(options.Default or "#FFFFFF"), true)
    return self
end

function Widgets.Keybind(context, options)
    options = options or {}
    local self = Base.new(context, options, "Keybind")
    self.Callback = nil
    self.ActivationCallback = options.Callback
    self.ControlWidth = 186
    local button = field(self, "TextButton", "")
    bindable(self, options)
    function self:Render()
        button.Text = self.Capturing and "Press key • Esc cancels" or (self.Library.Input:Label(self.Binding) .. "   ·   " .. self.BindingMode)
        button.TextColor3 = self.Library.Theme:Get(self.Active and "TextStrong" or "Text")
    end
    function self:Validate(value)
        local mode = self.BindingMode
        if type(value) == "table" and rawget(value, "Mode") ~= nil then mode = value.Mode end
        if not BINDING_MODES[mode] then return nil, "invalid keybind mode" end
        if value == nil or value == "None" then return {Key = "None", Modifiers = {}, Mode = mode} end
        if type(value) == "table" and value.Key == "None" then
            local modifiers = value.Modifiers
            if modifiers ~= nil and (type(modifiers) ~= "table" or next(modifiers) ~= nil) then return nil, "invalid keybind" end
            return {Key = "None", Modifiers = {}, Mode = mode}
        end
        local parsed = self.Library.Input:Parse(value)
        if not parsed then return nil, "invalid keybind" end
        local key, modifiers = parsed, {}
        if type(parsed) == "table" then
            key = parsed.Key
            modifiers = Util.Copy(parsed.Modifiers)
        end
        return {Key = key, Modifiers = modifiers, Mode = mode}
    end
    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        local binding
        if normalized.Key ~= "None" then binding = {Key = normalized.Key, Modifiers = normalized.Modifiers} end
        self.BindingMode = normalized.Mode
        return self:SetKeybind(binding, silent)
    end
    function self:Get() return self.Library.Input:Label(self.Binding) end
    function self:Serialize() return self:BindingSpec() end
    self:Set(self:_Initial(options.Default or options.Binding or "None"), true)
    self.Scope:Give(button.Activated:Connect(function() self:Capture() end))
    return self
end

function Widgets.Input(context, options)
    options = options or {}
    local self = Base.new(context, options, "Input")
    local box = field(self, "TextBox", "")
    box.PlaceholderText = options.Placeholder or ""
    box.MultiLine = options.MultiLine == true
    if box.MultiLine then self.FullWidth = true; self.ControlHeight = 64; box.TextYAlignment = Enum.TextYAlignment.Top end
    function self:Validate(value)
        if type(value) ~= "string" then return nil, "expected text" end
        if #value > (options.MaxLength or 2048) then return nil, "text is too long" end
        if options.Validate ~= nil then
            if type(options.Validate) ~= "function" then return nil, "invalid text validator" end
            local called, valid, detail = pcall(options.Validate, value)
            if not called then return nil, "text validator failed: " .. tostring(valid) end
            if not valid then return nil, detail and tostring(detail) or "invalid text" end
        end
        return value
    end
    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        self:_emit(normalized, silent); box.Text = normalized; return true
    end
    self.Scope:Give(box.FocusLost:Connect(function()
        if not self.Enabled then box.Text = self.Value; return end
        local ok, detail = self:Set(box.Text)
        if not ok then box.Text = self.Value; self.Library:Notify({Type = "Warning", Text = detail}) end
    end))
    self:Set(self:_Initial(options.Default or ""), true)
    return self
end

function Widgets.Label(context, options)
    options = options or {}
    local self = Base.new(context, options, "Label")
    self.Callback = nil
    local label = self.Library.Layout:Text(self.ControlContainer, "", {Role = options.Warning and "Warning" or options.Error and "Error" or "TextMuted", Wrap = true})
    self.Control = label
    function self:Refresh(width)
        Base.Refresh(self, width)
        label.TextSize = self.Library.Layout:Tokens().Font
        if not self.Height then
            local bounds = self.Library.Layout:MeasureWrapped(self.Value or "", math.max(1, width or self.Width or 200), label.TextSize)
            self.Root.Size = UDim2.new(1, 0, 0, math.max(self.Library.Layout:Tokens().Row, math.ceil(bounds.Y) + 8))
        end
    end
    function self:Validate(value)
        if type(value) ~= "string" then return nil, "expected text" end
        return value
    end
    function self:Set(value, silent)
        local normalized, detail = self:Validate(value)
        if detail then return false, detail end
        self:_emit(normalized, silent)
        label.Text = normalized
        if self.Section then self.Section:Refresh() end
        return true
    end
    self:Set(self:_Initial(options.Text or self.Name), true)
    return self
end

return Widgets
end
__factories['Window'] = function(require)
local Util = require("Util")
local Ownership = require("Ownership")
local Widgets = require("Widgets")

local Window = {}
Window.__index = Window
local Tab = {}
Tab.__index = Tab
local SubTab = {}
SubTab.__index = SubTab
local Section = {}
Section.__index = Section

local function pointer(input)
    local position = input and input.Position
    return Vector2.new(Util.Finite(position and position.X, 0), Util.Finite(position and position.Y, 0))
end

local function pressing(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function guiRect(gui, includeHidden)
    if typeof(gui) ~= "Instance" or not gui:IsA("GuiObject") or (gui.Visible == false and not includeHidden) then return nil end
    local position, size = gui.AbsolutePosition, gui.AbsoluteSize
    local width, height = Util.Finite(size and size.X, 0), Util.Finite(size and size.Y, 0)
    if width <= 0 or height <= 0 then return nil end
    return {X = Util.Finite(position and position.X, 0), Y = Util.Finite(position and position.Y, 0), Width = width, Height = height}
end

local function recordRect(record)
    if typeof(record) == "Instance" then return guiRect(record) end
    if type(record) ~= "table" or record.Visible == false then return nil end
    if record.Root then
        local root = guiRect(record.Root)
        if root then return root end
    end
    local position, size = record.Position, record.Size
    local x = Util.Finite(record.X or record.Left or (position and position.X), nil)
    local y = Util.Finite(record.Y or record.Top or (position and position.Y), nil)
    local width = Util.Finite(record.Width or (size and size.X), nil)
    local height = Util.Finite(record.Height or (size and size.Y), nil)
    if x == nil or y == nil or width == nil or height == nil or width <= 0 or height <= 0 then return nil end
    return {X = x, Y = y, Width = width, Height = height}
end

local function overlaps(left, right)
    return left.X < right.X + right.Width and right.X < left.X + left.Width and left.Y < right.Y + right.Height and right.Y < left.Y + left.Height
end

local function canInteract(library, target, point)
    if point == nil and type(library.PointerPosition) == "function" then
        local ok, current = pcall(library.PointerPosition, library)
        if ok then point = current end
    end
    local check = library.CanInteract
    return type(check) ~= "function" or check(library, target, point) ~= false
end

local function enter(library, target, property, start, finish, instant)
    library.Animation:Cancel(target, property)
    target[property] = finish
    if instant or library.Flags.DisableAnimations then return end
    target[property] = start
    library.Animation:Tween(target, 0.2, {[property] = finish}, Enum.EasingStyle.Quint)
end

local function scroll(library, parent, name)
    local frame = Util.Create("ScrollingFrame", {Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = library.Theme:Get("TextMuted"), ScrollingDirection = Enum.ScrollingDirection.Y}, parent)
    Util.Create("UIPadding", {PaddingLeft = UDim.new(0, 1), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 8)}, frame)
    Util.Create("UIListLayout", {Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
    return frame
end

local function sectionRoot(parent, name, layoutOrder)
    local root = Util.Create("Frame", {Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = layoutOrder or 0}, parent)
    Util.Create("UIListLayout", {Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder}, root)
    return root
end

function Section.new(owner, options, parent)
    options = options or {}
    local library = owner.Library
    local self = setmetatable({Library = library, Owner = owner, Scope = Ownership.new(), Name = options.Name or "Section", RequestedColumns = math.floor(Util.Clamp(Util.Finite(options.Columns, 1), 1, 3)), Widgets = {}, Columns = {}, Collapsed = false, Destroyed = false, Reflowing = false}, Section)
    self.Root = Util.Create("Frame", {Name = self.Name, BackgroundColor3 = library.Theme:Get("Surface"), Size = UDim2.new(1, -1, 0, 40), LayoutOrder = #owner.Sections + 1}, parent)
    library.Theme:Bind(self.Root, "Surface", "BackgroundColor3")
    library.Layout:Round(self.Root)
    library.Layout:Stroke(self.Root, "Stroke", 0.65)
    self.Header = library.Layout:Button(self.Root, self.Name, self.Scope, {Transparent = true, Align = Enum.TextXAlignment.Left, Role = "TextStrong", Name = "SectionHeader", TextSize = 15})
    self.Chevron = library.Layout:Text(self.Header, options.Collapsible == false and "" or "−", {Align = Enum.TextXAlignment.Right, Role = "TextMuted"})
    self.Body = Util.Create("Frame", {Name = "SectionBody", BackgroundTransparency = 1}, self.Root)
    for index = 1, self.RequestedColumns do
        self.Columns[index] = Util.Create("Frame", {Name = "Column" .. index, BackgroundTransparency = 1}, self.Body)
    end
    if options.Collapsible ~= false then
        self.Scope:Give(self.Header.Activated:Connect(function() self:SetCollapsed(not self.Collapsed) end))
    else
        self.Header.Selectable = false
    end
    self.Scope:Give(self.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if self.LastWidth ~= self.Root.AbsoluteSize.X then self:Refresh() end
    end))
    owner.Sections[#owner.Sections + 1] = self
    owner.Scope:Give(self)
    self:Refresh()
    return self
end

function Section:_Reflow(strict)
    local tokens = self.Library.Layout:Tokens()
    local scale = self.Owner.Window.Scale.Scale
    local width = self.Root.AbsoluteSize.X / math.max(scale, 0.01)
    if width <= 0 then width = 400 end
    self.LastWidth = self.Root.AbsoluteSize.X
    local inner = math.max(1, width - tokens.Padding * 2)
    local count = math.min(self.RequestedColumns, math.max(1, math.floor((inner + tokens.Gap) / (234 + tokens.Gap))))
    local columnWidth = (inner - (count - 1) * tokens.Gap) / count
    self.Header.Position = UDim2.fromOffset(6, 2)
    self.Header.Size = UDim2.new(1, -12, 0, tokens.Header)
    self.Body.Position = UDim2.fromOffset(tokens.Padding, tokens.Header + 2)
    self.Body.Size = UDim2.new(1, -tokens.Padding * 2, 0, 1)
    self.Body.Visible = not self.Collapsed
    local heights = {}
    for index, column in ipairs(self.Columns) do
        column.Visible = index <= count
        column.Position = UDim2.fromOffset((index - 1) * (columnWidth + tokens.Gap), 0)
        column.Size = UDim2.fromOffset(columnWidth, 0)
        heights[index] = 0
    end
    for index, widget in ipairs(self.Widgets) do
        local column = math.min(count, widget.Column or ((index - 1) % count + 1))
        if widget.Root and not widget.Destroyed then
            widget.Root.Parent = self.Columns[column]
            local ok, detail = pcall(widget.Refresh, widget, columnWidth)
            if not ok then
                if strict then error(detail, 0) end
                self.Library:_Error(detail)
            end
            widget.Root.Position = UDim2.fromOffset(0, heights[column])
            if widget.Root.Visible then heights[column] += widget.Root.Size.Y.Offset + tokens.Gap end
        end
    end
    local height = 0
    for index = 1, count do
        heights[index] = math.max(0, heights[index] - tokens.Gap)
        self.Columns[index].Size = UDim2.fromOffset(columnWidth, heights[index])
        height = math.max(height, heights[index])
    end
    self.Body.Size = UDim2.new(1, -tokens.Padding * 2, 0, height)
    self.Root.Size = UDim2.new(1, -1, 0, tokens.Header + (self.Collapsed and 4 or height + tokens.Padding + 4))
end

function Section:Refresh(strict)
    if self.Destroyed or self.Reflowing then return end
    self.Reflowing = true
    local ok, detail = xpcall(function() self:_Reflow(strict) end, debug.traceback)
    self.Reflowing = false
    if not ok then
        if strict then error(detail, 0) end
        self.Library:_Error(detail)
    end
end

function Section:SetCollapsed(collapsed)
    self.Collapsed = collapsed == true
    self.Chevron.Text = self.Collapsed and "+" or "−"
    self.Library.Popup:CloseOwner(self)
    self:Refresh()
end

function Section:_addCustom(constructor, options)
    local library = self.Library
    local container = self.Columns[1]
    local attempt = Ownership.new(nil, function(detail) library:_Error(detail) end)
    local loaded = Util.Copy(library.Loaded)
    local roots = {}
    for _, child in ipairs(container:GetChildren()) do roots[child] = true end
    local descendants = {}
    for _, child in ipairs(library.Layer:GetDescendants()) do descendants[child] = true end
    local nestedWidgets = {}
    local sectionContext = setmetatable({Scope = attempt}, {__index = function(_, name)
        local value = self[name]
        if type(value) == "function" then
            return function(_, ...)
                local result = value(self, ...)
                if type(result) == "table" and result.Section == self and type(result.Destroy) == "function" and not nestedWidgets[result] then
                    nestedWidgets[result] = true
                    attempt:Give(result)
                end
                return result
            end
        end
        return value
    end})
    local created
    local ok, result = xpcall(function()
        local handle = constructor({Library = library, Container = container, Section = sectionContext, Scope = attempt}, options)
        if self.Destroyed or attempt.Destroyed then error("section was destroyed during widget construction", 0) end
        created = handle
        if type(handle) == "table" and typeof(handle.Root) == "Instance" then attempt:Give(handle.Root, "root") end
        assert(type(handle) == "table", "widget factory must return a handle")
        assert(typeof(handle.Root) == "Instance" and handle.Root:IsA("GuiObject"), "widget handle requires a GUI Root")
        assert(type(handle.Refresh) == "function" and type(handle.Destroy) == "function", "widget handle requires Refresh and Destroy methods")
        handle.Section = self
        handle.Column = options.Column and math.floor(Util.Clamp(Util.Finite(options.Column, 1), 1, self.RequestedColumns))
        handle.Library = library
        local destroy, root, disposed = handle.Destroy, handle.Root, false
        local section, scope = self, attempt
        function handle:Destroy()
            if disposed then return end
            disposed = true
            section.Scope:Remove(self)
            Util.Remove(section.Widgets, self)
            library:_UnregisterWidget(self)
            library.Animation:CancelTree(root)
            library.Theme:UnbindTree(root)
            library.Layout:UnbindTree(root)
            local completed, detail = xpcall(function() destroy(self) end, debug.traceback)
            self.Destroyed = true
            library:_DisposeTree(root)
            scope:Remove(root)
            scope:Destroy()
            if not section.Destroyed then section:Refresh() end
            if not completed then library:_Error(detail) end
        end
        attempt:Give(handle, "handle")
        self.Scope:Give(handle)
        attempt:Remove(handle)
        library:_RegisterWidget(handle)
        self.Widgets[#self.Widgets + 1] = handle
        self:Refresh(true)
        for widget in pairs(nestedWidgets) do attempt:Remove(widget) end
        return handle
    end, debug.traceback)
    if not ok then
        local owned = created and self.Scope.ByItem[created] ~= nil
        if owned then self.Scope:Clean(created) end
        for widget in pairs(nestedWidgets) do
            if attempt.ByItem[widget] then attempt:Clean(widget) end
        end
        local rollbackRoots, seen = {}, {}
        local function add(root)
            if typeof(root) == "Instance" and not seen[root] then
                seen[root] = true
                rollbackRoots[#rollbackRoots + 1] = root
            end
        end
        if not owned and type(created) == "table" then add(created.Root) end
        for _, record in ipairs(attempt.Items) do add(record.Item) end
        for _, child in ipairs(container:GetChildren()) do if not roots[child] then add(child) end end
        local retained = {}
        local function retain(root)
            if typeof(root) == "Instance" then retained[root] = true end
        end
        for _, window in ipairs(library.Windows or {}) do
            retain(window.Root)
            retain(window.RestoreHandle)
        end
        for _, widget in ipairs(library.Widgets or {}) do retain(widget.Root) end
        for _, record in ipairs(library.Popup and library.Popup.Entries or {}) do
            retain(record.Root)
            retain(record.Backdrop)
        end
        for entry in pairs(library.Toast and library.Toast.AllEntries or {}) do retain(entry.Root) end
        for _, child in ipairs(library.Layer:GetDescendants()) do
            if not descendants[child] and (child.Parent == library.Layer or descendants[child.Parent]) and not retained[child] then add(child) end
        end
        for _, root in ipairs(rollbackRoots) do
            library.Animation:CancelTree(root)
            library.Theme:UnbindTree(root)
            library.Layout:UnbindTree(root)
        end
        for _, root in ipairs(rollbackRoots) do
            library:_DisposeTree(root)
            attempt:Remove(root)
        end
        attempt:Destroy()
        library.Loaded = loaded
        self.Reflowing = false
        local refreshed, detail = pcall(self.Refresh, self)
        if not refreshed then self.Reflowing = false; library:_Error(detail) end
        error(result, 0)
    end
    return result
end

function Section:_add(factory, options)
    options = Util.Copy(options or {})
    options.Name = options.Name or options.Text or factory
    local constructor = self.Library.RegisteredWidgets[factory] or Widgets[factory]
    assert(constructor, "unknown Poncho widget: " .. tostring(factory))
    if constructor ~= Widgets[factory] then return self:_addCustom(constructor, options) end
    local owned, roots, indexed = {}, {}, {}
    local loaded = Util.Copy(self.Library.Loaded)
    for _, widget in ipairs(self.Library.Widgets) do indexed[widget] = true end
    for _, record in ipairs(self.Scope.Items) do owned[record.Item] = true end
    for _, column in ipairs(self.Columns) do
        for _, child in ipairs(column:GetChildren()) do roots[child] = true end
    end
    local ok, widget = xpcall(function()
        local result = constructor({Library = self.Library, Container = self.Columns[1], Section = self}, options)
        assert(type(result) == "table", "widget factory must return a handle")
        assert(typeof(result.Root) == "Instance" and result.Root:IsA("GuiObject"), "widget handle requires a GUI Root")
        assert(type(result.Refresh) == "function" and type(result.Destroy) == "function", "widget handle requires Refresh and Destroy methods")
        result.Section = self
        result.Column = options.Column and math.floor(Util.Clamp(Util.Finite(options.Column, 1), 1, self.RequestedColumns))
        result.Library = self.Library
        self.Scope:Give(result)
        self.Library:_RegisterWidget(result)
        self.Widgets[#self.Widgets + 1] = result
        self:Refresh(true)
        return result
    end, debug.traceback)
    if not ok then
        local rollbackRoots = {}
        for _, column in ipairs(self.Columns) do
            for _, child in ipairs(column:GetChildren()) do
                if not roots[child] then rollbackRoots[#rollbackRoots + 1] = child end
            end
        end
        for _, child in ipairs(rollbackRoots) do
            self.Library.Animation:CancelTree(child)
            self.Library.Theme:UnbindTree(child)
            self.Library.Layout:UnbindTree(child)
        end
        for _, record in ipairs(table.clone(self.Scope.Items)) do
            if not owned[record.Item] then self.Scope:Clean(record.Item) end
        end
        for _, item in ipairs(table.clone(self.Library.Widgets)) do
            if not indexed[item] then
                self.Library:_UnregisterWidget(item)
                Util.Remove(self.Widgets, item)
            end
        end
        for _, child in ipairs(rollbackRoots) do self.Library:_DisposeTree(child) end
        for _, column in ipairs(self.Columns) do
            for _, child in ipairs(column:GetChildren()) do
                if not roots[child] then self.Library:_DisposeTree(child) end
            end
        end
        self.Library.Loaded = loaded
        self.Reflowing = false
        local refreshed, detail = pcall(self.Refresh, self)
        if not refreshed then self.Reflowing = false; self.Library:_Error(detail) end
        error(widget, 0)
    end
    return widget
end

for _, name in ipairs({"Toggle", "Button", "Slider", "Dropdown", "ColorPicker", "Keybind", "Input", "Label"}) do
    Section[name] = function(self, options) return self:_add(name, options) end
end

function Section:Warning(options)
    options = Util.Copy(options or {}); options.Warning = true
    return self:_add("Label", options)
end

function Section:Widget(name, options) return self:_add(name, options) end

function Section:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Owner.Scope:Remove(self)
    Util.Remove(self.Owner.Sections, self)
    for _, widget in ipairs(table.clone(self.Widgets)) do self.Library:_UnregisterWidget(widget) end
    self.Scope:Destroy()
    table.clear(self.Widgets)
    self.Library:_DisposeTree(self.Root)
end

function SubTab:Select(instant)
    if self.Destroyed then return end
    self.Library:_ClosePopups()
    local changed = self.Tab.ActiveSubTab ~= self
    for _, sibling in ipairs(self.Tab.SubTabs) do
        if sibling ~= self then
            self.Library.Animation:Cancel(sibling.MotionPadding, "PaddingTop")
            sibling.MotionPadding.PaddingTop = UDim.new(0, 0)
        end
    end
    self.Tab.ActiveSubTab = self
    self.Tab:_LayoutContent()
    self.Window:Refresh(true, true)
    enter(self.Library, self.MotionPadding, "PaddingTop", UDim.new(0, 10), UDim.new(0, 0), instant or not changed)
end

function SubTab:Section(options) return Section.new(self, options, self.SectionRoot) end

function SubTab:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Tab.Scope:Remove(self)
    Util.Remove(self.Tab.SubTabs, self)
    self.Scope:Destroy()
    self.Library:_DisposeTree(self.Page)
    self.Library:_DisposeTree(self.Button)
    if self.Tab.ActiveSubTab == self then
        self.Tab.ActiveSubTab = self.Tab.SubTabs[1]
        if self.Tab.ActiveSubTab then self.Tab.ActiveSubTab:Select() else self.Tab:_LayoutContent(); self.Window:Refresh(true, true) end
    else
        self.Tab:_LayoutContent()
        self.Window:Refresh(true, true)
    end
end

function Tab:_LayoutContent()
    local sidebar = self.Window.EffectiveNavigation == "Sidebar"
    local showSubBar = not sidebar and not self.Window.Minimized and #self.SubTabs > 0
    self.SubBar.Visible = showSubBar
    local top = showSubBar and 36 or 0
    self.Content.Position = UDim2.fromOffset(0, top)
    self.Content.Size = UDim2.new(1, 0, 1, -top)
    self.SectionRoot.Visible = true
    for index, subtab in ipairs(self.SubTabs) do
        local active = subtab == self.ActiveSubTab
        subtab.Page.Visible = active
        self.Library.Theme:Bind(subtab.Button, active and "TextStrong" or "TextMuted", "TextColor3")
        self.Library.Theme:Bind(subtab.Button, "SurfaceHover", "BackgroundColor3")
        local padding = subtab.Button:FindFirstChildOfClass("UIPadding")
        subtab.Button.TextSize = 12
        if padding then padding.PaddingLeft = UDim.new(0, sidebar and 30 or 8) end
        if sidebar then
            subtab.Button.BackgroundTransparency = 1
            self.Library.Animation:Cancel(subtab.Border, "Transparency")
            subtab.Border.Transparency = 1
            subtab.Pill.Visible = active
            subtab.Pill.Position = UDim2.fromOffset(20, 2)
            subtab.Pill.Size = UDim2.fromOffset(self.Library.Layout:Measure(subtab.Name, subtab.Button.TextSize) + 20, 24)
            subtab.PillBorder.Transparency = active and 0.42 or 1
            local shown = self.Window.ActiveTab == self and not self.Window.Minimized
            if subtab.Button.Parent ~= self.Window.TabScroller then
                subtab.Button.Parent = self.Window.TabScroller
                subtab.Button.Visible = false
                subtab.SidebarShown = false
            end
            subtab.Button.LayoutOrder = self.Button.LayoutOrder + index
            subtab.Button.Text = subtab.Name
            subtab.Button.TextXAlignment = Enum.TextXAlignment.Left
            local target = UDim2.new(1, -14, 0, 28)
            if shown and not subtab.SidebarShown then
                subtab.SidebarShown = true
                subtab.Button.Visible = true
                subtab.Button.Size = UDim2.new(1, -14, 0, 0)
                subtab.Button.TextTransparency = 1
                self.Library.Animation:Tween(subtab.Button, 0.14, {Size = target, TextTransparency = 0})
            elseif shown then
                subtab.Button.Visible = true
            else
                subtab.SidebarShown = false
                subtab.Button.Visible = false
                subtab.Button.Size = target
                subtab.Button.TextTransparency = 0
            end
        else
            subtab.Pill.Visible = false
            subtab.Button.BackgroundTransparency = active and 0 or 1
            if subtab.Button.Parent ~= self.SubBar then subtab.Button.Parent = self.SubBar end
            subtab.SidebarShown = false
            subtab.Button.LayoutOrder = index
            subtab.Button.Visible = true
            subtab.Button.Text = subtab.Name
            subtab.Button.TextXAlignment = Enum.TextXAlignment.Center
            subtab.Button.TextTransparency = 0
            subtab.Button.Size = UDim2.fromOffset(self.Library.Layout:Measure(subtab.Name, 12) + 26, 28)
            subtab.Border.Transparency = active and 0.5 or 1
        end
    end
    self:_LayoutTree()
end

function Tab:_LayoutTree()
    if not self.Tree or not self.Stem then return end
    local sidebar = self.Window.EffectiveNavigation == "Sidebar"
    local visible = sidebar and self.Window.ActiveTab == self and not self.Window.Minimized and #self.SubTabs > 0
    self.Tree.Visible = visible
    self.Stem.Visible = false
    for _, subtab in ipairs(self.SubTabs) do if subtab.Connector then subtab.Connector.Visible = false end end
    if not visible then return end
    local scale = math.max(0.01, Util.Finite(self.Window.Scale.Scale, 1))
    local parent = self.Window.Sidebar
    local tabPosition = self.Button.AbsolutePosition
    local tabSize = self.Button.AbsoluteSize
    local stemX = (tabPosition.X - parent.AbsolutePosition.X) / scale + 12
    local startY = (tabPosition.Y - parent.AbsolutePosition.Y + tabSize.Y) / scale - 1
    local endY = startY
    for _, subtab in ipairs(self.SubTabs) do
        if subtab.Button.Visible then
            local position = subtab.Button.AbsolutePosition
            local size = subtab.Button.AbsoluteSize
            local centerY = (position.Y - parent.AbsolutePosition.Y + size.Y * 0.5) / scale
            endY = math.max(endY, centerY)
        end
    end
    local stemLeft = math.floor(stemX)
    local stemTop = math.floor(startY)
    self.Stem.Position = UDim2.fromOffset(stemLeft, stemTop)
    self.Stem.Size = UDim2.fromOffset(1, math.max(0, math.floor(endY) - stemTop))
    self.Stem.Visible = self.Stem.Size.Y.Offset > 0
    for _, subtab in ipairs(self.SubTabs) do
        local connector = subtab.Connector
        if connector and subtab.Button.Visible then
            local position = subtab.Button.AbsolutePosition
            local size = subtab.Button.AbsoluteSize
            local targetX = (position.X - parent.AbsolutePosition.X) / scale + subtab.Pill.Position.X.Offset
            local centerY = (position.Y - parent.AbsolutePosition.Y + size.Y * 0.5) / scale
            local branchRight = math.floor(targetX)
            connector.Position = UDim2.fromOffset(stemLeft, math.floor(centerY))
            connector.Size = UDim2.fromOffset(math.max(0, branchRight - stemLeft), 1)
            connector.Visible = connector.Size.X.Offset > 0
        end
    end
end

function Tab:Select(instant)
    if self.Destroyed then return end
    self.Library:_ClosePopups()
    local changed = self.Window.ActiveTab ~= self
    self.Window.ActiveTab = self
    for _, sibling in ipairs(self.Window.Tabs) do
        local active = sibling == self
        sibling.Page.Visible = active
        self.Library.Theme:Bind(sibling.Button, active and "Accent" or "TextMuted", "TextColor3")
        sibling.Button.BackgroundTransparency = 1
        sibling.Border.Transparency = 1
    end
    self.Window:Refresh(nil, true)
    self.Window:_MoveIndicator(instant == true)
    enter(self.Library, self.Page, "Position", UDim2.fromOffset(0, 12), UDim2.fromOffset(0, 0), instant or not changed)
end

function Tab:Section(options)
    return Section.new(self, options, self.SectionRoot)
end

function Tab:SubTab(options)
    options = options or {}
    local library = self.Library
    local scope = Ownership.new()
    local button, border = library.Layout:Button(self.SubBar, options.Name or "Subtab", scope, {Transparent = true, TextSize = 12})
    button.Size = UDim2.fromOffset(library.Layout:Measure(options.Name or "Subtab", 12) + 26, 28)
    button.ZIndex = 2
    local pill = Util.Create("Frame", {Name = "SelectionPill", BackgroundColor3 = library.Theme:Get("SurfaceHover"), BackgroundTransparency = 0.28, Position = UDim2.fromOffset(20, 2), Size = UDim2.fromOffset(0, 24), Visible = false, ZIndex = 1}, button)
    library.Theme:Bind(pill, "SurfaceHover", "BackgroundColor3")
    library.Layout:Round(pill, 8)
    local pillBorder = library.Layout:Stroke(pill, "TextStrong", 0.5)
    local connector = Util.Create("Frame", {Name = "Branch", BackgroundColor3 = library.Theme:Get("TextMuted"), BackgroundTransparency = 0.45, Size = UDim2.fromOffset(0, 1), Visible = false, ZIndex = 0}, self.Tree)
    library.Theme:Bind(connector, "TextMuted", "BackgroundColor3")
    scope:Give(function() if connector then library:_DisposeTree(connector) end end)
    local page = sectionRoot(self.Content, "Subpage", 100 + #self.SubTabs)
    local motionPadding = Util.Create("UIPadding", {Name = "PageTransition", PaddingTop = UDim.new(0, 0)}, page)
    local subtab = setmetatable({Library = library, Tab = self, Window = self.Window, Owner = self, Scope = scope, Button = button, Border = border, Pill = pill, PillBorder = pillBorder, Connector = connector, Page = page, MotionPadding = motionPadding, SectionRoot = page, Sections = {}, Name = options.Name or "Subtab", Destroyed = false}, SubTab)
    self.Scope:Give(subtab)
    self.SubTabs[#self.SubTabs + 1] = subtab
    scope:Give(button.Activated:Connect(function() subtab:Select() end))
    scope:Give(button:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() self:_LayoutTree() end))
    if not self.ActiveSubTab or (self.Window.SavedTab == self.Name and self.Window.SavedSubTab == subtab.Name) then subtab:Select(true) else page.Visible = false end
    self.Window:Refresh(true, true)
    return subtab
end

function Tab:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Window.Scope:Remove(self)
    Util.Remove(self.Window.Tabs, self)
    self.Scope:Destroy()
    self.Library:_DisposeTree(self.Page)
    self.Library:_DisposeTree(self.Button)
    if self.Window.ActiveTab == self then
        self.Window.ActiveTab = self.Window.Tabs[1]
        if self.Window.ActiveTab then self.Window.ActiveTab:Select(true) end
    end
end

function Window.new(library, options)
    local scope = Ownership.new(nil, function(detail) library:_Error(detail) end)
    local ok, window = xpcall(function() return Window._construct(library, options, scope) end, debug.traceback)
    if not ok then scope:Destroy(); error(window, 0) end
    return window
end

function Window._construct(library, options, scope)
    local closeBehavior = options.CloseBehavior
    if closeBehavior ~= "Hide" and closeBehavior ~= "Destroy" and closeBehavior ~= "Unload" then closeBehavior = "Unload" end
    local self = setmetatable({Library = library, Owner = library, Scope = scope, Tabs = {}, ActiveTab = nil, Visible = false, Minimized = false, Expanded = false, Destroyed = false, Closing = false, ClosePending = false, ConfirmClose = options.ConfirmClose ~= false, CloseBehavior = closeBehavior, OnClose = options.OnClose, Transition = 0, PersistenceKey = options.Id or options.Name or options.Title or "Window", MinimumSize = options.MinimumSize or Vector2.new(320, 240), BackgroundTransparency = Util.Clamp(Util.Finite(options.BackgroundTransparency, Util.Finite(library.Style.BackgroundTransparency, 0)), 0, 1), BackgroundTransparencyExplicit = options.BackgroundTransparency ~= nil}, Window)
    self.AutoPosition = options.Position == nil and not (library.LoadedWindows and library.LoadedWindows[self.PersistenceKey])
    self.AvoidGui = options.AvoidGui
    self.AvoidPadding = Util.Clamp(Util.Finite(options.AvoidPadding, 12), 0, 64)
    scope:Give(function() if self.Root then library:_DisposeTree(self.Root) end end)
    self.Navigation = options.Navigation == "Sidebar" and "Sidebar" or "Tabs"
    self.SidebarWidth = Util.Clamp(Util.Finite(options.SidebarWidth, 172), 140, 220)
    local viewport = library.Layer.AbsoluteSize
    local size = options.Size or UDim2.fromOffset(440, 660)
    self.NormalSize = Vector2.new(size.X.Offset + size.X.Scale * viewport.X, size.Y.Offset + size.Y.Scale * viewport.Y)
    self.LogicalSize = self.NormalSize
    local position = options.Position or UDim2.fromScale(0.5, 0.5)
    local topLeft = Vector2.new(position.X.Scale * viewport.X + position.X.Offset - self.NormalSize.X / 2, position.Y.Scale * viewport.Y + position.Y.Offset - self.NormalSize.Y / 2)
    self.Root = Util.Create("Frame", {Name = options.Name or "Window", BackgroundColor3 = library.Theme:Get("Black"), BackgroundTransparency = 1, Position = UDim2.fromOffset(topLeft.X, topLeft.Y), Size = UDim2.fromOffset(self.NormalSize.X, self.NormalSize.Y), Visible = false, Active = true, ClipsDescendants = true}, library.WindowLayer)
    library.Theme:Bind(self.Root, "Black", "BackgroundColor3")
    library.Layout:Round(self.Root, 12)
    self.Outline = library.Layout:Stroke(self.Root, "StrokeStrong", 0.02)
    self.Presentation = Util.Create("Frame", {Name = "Presentation", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ClipsDescendants = true}, self.Root)
    self.Backdrop = Util.Create("Frame", {Name = "Backdrop", BackgroundColor3 = library.Theme:Get("Black"), BackgroundTransparency = math.min(1, self.BackgroundTransparency + 0.08), Size = UDim2.fromScale(1, 1)}, self.Presentation)
    library.Theme:Bind(self.Backdrop, "Black", "BackgroundColor3")
    self.Surface = Util.Create("Frame", {Name = "Surface", BackgroundColor3 = library.Theme:Get("Window"), BackgroundTransparency = self.BackgroundTransparency, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2)}, self.Presentation)
    library.Theme:Bind(self.Surface, "Window", "BackgroundColor3")
    self.Scale = Util.Create("UIScale", {Scale = library.Style.Scale}, self.Root)
    self.Titlebar = Util.Create("Frame", {Name = "Titlebar", Active = true, BackgroundColor3 = library.Theme:Get("SurfaceRaised"), BackgroundTransparency = self.BackgroundTransparency, Size = UDim2.new(1, 0, 0, 40), ZIndex = 3}, self.Surface)
    library.Theme:Bind(self.Titlebar, "SurfaceRaised", "BackgroundColor3")
    library.Layout:Round(self.Titlebar, 12)
    self.TitlebarBottom = Util.Create("Frame", {Name = "TitlebarBottom", BackgroundColor3 = library.Theme:Get("SurfaceRaised"), BackgroundTransparency = self.BackgroundTransparency, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 20)}, self.Titlebar)
    library.Theme:Bind(self.TitlebarBottom, "SurfaceRaised", "BackgroundColor3")
    local showExpand = options.ShowExpand == true or options.Maximize == true or options.Expand == true
    local controlWidth = showExpand and 72 or 48
    self.ControlWidth = controlWidth
    self.Title = library.Layout:Text(self.Titlebar, options.Title or "Poncho", {Weight = Enum.FontWeight.SemiBold, Size = 14, Role = "TextStrong", ZIndex = 2})
    self.RestoreHandle = Util.Create("TextButton", {Name = "RestoreHandle", BackgroundColor3 = library.Theme:Get("SurfaceRaised"), BackgroundTransparency = 0.08, Position = self.Root.Position, Size = UDim2.fromOffset(math.min(180, math.max(88, library.Layout:Measure("Restore " .. tostring(options.Title or "Poncho"), 12) + 24)), 28), Text = "Restore " .. tostring(options.Title or "Poncho"), TextSize = 12, TextColor3 = library.Theme:Get("TextStrong"), TextTruncate = Enum.TextTruncate.AtEnd, Visible = false, ZIndex = 50}, library.WindowLayer)
    library.Theme:Bind(self.RestoreHandle, "SurfaceRaised", "BackgroundColor3")
    library.Theme:Bind(self.RestoreHandle, "TextStrong", "TextColor3")
    library.Layout:Round(self.RestoreHandle, 8)
    library.Layout:Stroke(self.RestoreHandle, "StrokeStrong", 0.2)
    scope:Give(function() if self.RestoreHandle then library:_DisposeTree(self.RestoreHandle) end end)
    scope:Give(self.RestoreHandle.Activated:Connect(function()
        if canInteract(library, self.RestoreHandle) then self:RestoreMinimized() end
    end))
    self.Title.Position = UDim2.fromOffset(16, 0); self.Title.Size = UDim2.new(1, -controlWidth - 64, 1, 0)
    self.Controls = Util.Create("Frame", {Name = "WindowControls", BackgroundTransparency = 1, Position = UDim2.new(1, -controlWidth - 16, 0, 8), Size = UDim2.fromOffset(controlWidth, 24), ZIndex = 3}, self.Titlebar)
    Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder}, self.Controls)
    local function dot(name, color, callback)
        local button = Util.Create("TextButton", {Name = name, BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 24), Text = "", Selectable = true}, self.Controls)
        button.LayoutOrder = options.WindowControls == "TrafficLights" and (name == "Close" and 1 or name == "Minimize" and 2 or 3) or (name == "Minimize" and 1 or name == "Expand" and 2 or 3)
        if options.WindowControls == "TrafficLights" then
            local mark = Util.Create("Frame", {BackgroundColor3 = color, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(12, 12)}, button)
            Util.Create("UICorner", {CornerRadius = UDim.new(1, 0)}, mark)
        else
            button.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
            button.Text = name == "Close" and "×" or name == "Minimize" and "−" or "+"
            button.TextSize = 17
            library.Theme:Bind(button, "TextMuted", "TextColor3")
        end
        scope:Give(button.Activated:Connect(function()
            if canInteract(library, button) then callback() end
        end))
        return button
    end
    self.SearchButton = Util.Create("TextButton", {Name = "CommandPalette", BackgroundTransparency = 1, Position = UDim2.new(1, -controlWidth - 48, 0, 8), Size = UDim2.fromOffset(24, 24), Text = "", Selectable = true, ZIndex = 3}, self.Titlebar)
    self.SearchGlyph = Util.Create("Frame", {Name = "SearchGlyph", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 4}, self.SearchButton)
    self.SearchField = Util.Create("Frame", {Name = "InlineSearch", BackgroundColor3 = library.Theme:Get("Window"), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -controlWidth - 56, 0, 20), Size = UDim2.fromOffset(0, 28), ClipsDescendants = true, Visible = false, ZIndex = 4}, self.Titlebar)
    library.Theme:Bind(self.SearchField, "Window", "BackgroundColor3")
    library.Layout:Round(self.SearchField)
    local lens = Util.Create("Frame", {Name = "Lens", BackgroundTransparency = 1, Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(10, 10), ZIndex = 4}, self.SearchGlyph)
    library.Layout:Round(lens, 8)
    library.Layout:Stroke(lens, "TextMuted", 0)
    local handle = Util.Create("Frame", {Name = "Handle", BackgroundColor3 = library.Theme:Get("TextMuted"), Position = UDim2.fromOffset(11, 11), Rotation = -45, Size = UDim2.fromOffset(2, 6), ZIndex = 4}, self.SearchGlyph)
    library.Theme:Bind(handle, "TextMuted", "BackgroundColor3")
    scope:Give(self.SearchButton.Activated:Connect(function()
        if canInteract(library, self.SearchButton) then self:OpenSearch() end
    end))
    self.CloseButton = dot("Close", Color3.fromRGB(255, 95, 99), function() self:RequestClose() end)
    self.MinimizeButton = dot("Minimize", Color3.fromRGB(255, 205, 86), function() self:SetMinimized(not self.Minimized) end)
    if showExpand then self.ExpandButton = dot("Expand", Color3.fromRGB(100, 210, 140), function() self:SetExpanded(not self.Expanded) end) end
    self.Tabbar = Util.Create("Frame", {Name = "Navigation", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 38), ZIndex = 2}, self.Surface)
    self.TabScroller = Util.Create("ScrollingFrame", {Name = "TabScroller", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -4), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 0}, self.Tabbar)
    self.TabLayout = Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, self.TabScroller)
    self.Sidebar = Util.Create("Frame", {Name = "Sidebar", BackgroundColor3 = library.Theme:Get("Surface"), BackgroundTransparency = self.BackgroundTransparency, Position = UDim2.fromOffset(12, 52), Size = UDim2.new(0, self.SidebarWidth, 1, -86), Visible = false, ClipsDescendants = true}, self.Surface)
    library.Theme:Bind(self.Sidebar, "Surface", "BackgroundColor3")
    library.Layout:Round(self.Sidebar, 8)
    library.Layout:Stroke(self.Sidebar, "Stroke", 0.7)
    self.SidebarLabel = library.Layout:Text(self.Sidebar, "WORKSPACE", {Role = "TextMuted", Size = 10, Name = "NavigationLabel"})
    self.SidebarLabel.Position = UDim2.fromOffset(12, 8)
    self.SidebarLabel.Size = UDim2.new(1, -24, 0, 20)
    self.Indicator = Util.Create("Frame", {Name = "ActiveTabIndicator", BackgroundColor3 = library.Theme:Get("SurfaceHover"), BackgroundTransparency = 0.12, Position = UDim2.fromOffset(8, 35), Size = UDim2.fromOffset(0, 2), ZIndex = 0}, self.Tabbar)
    library.Theme:Bind(self.Indicator, "SurfaceHover", "BackgroundColor3")
    library.Layout:Round(self.Indicator, 10)
    local glow = Util.Create("UIStroke", {Name = "Glow", Color = library.Theme:Get("TextStrong"), Thickness = 1, Transparency = 0.45}, self.Indicator)
    library.Theme:Bind(glow, "TextStrong", "Color")
    self.Body = Util.Create("Frame", {Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 94), Size = UDim2.new(1, -24, 1, -124), ClipsDescendants = true}, self.Surface)
    self.Footer = library.Layout:Text(self.Surface, library.Input:Label(library.ToggleKey) .. "  toggle   •   Ctrl+P  search", {Name = "WindowHint", Role = "TextMuted", Size = 12})
    self.Footer.Position = UDim2.new(0, 14, 1, -24)
    self.Footer.Size = UDim2.new(1, -54, 0, 16)
    self.ResizeHandle = Util.Create("TextButton", {Name = "ResizeHandle", Text = "", BackgroundTransparency = 1, Position = UDim2.new(1, -26, 1, -26), Size = UDim2.fromOffset(24, 24), ZIndex = 4}, self.Surface)
    local grip = Util.Create("Frame", {Name = "TriangleGrip", BackgroundTransparency = 1, Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(6, 6)}, self.ResizeHandle)
    for row = 1, 10 do
        local line = Util.Create("Frame", {BackgroundColor3 = library.Theme:Get("TextMuted"), BackgroundTransparency = 0.15, Position = UDim2.fromOffset(10 - row, row - 1), Size = UDim2.fromOffset(row, 1)}, grip)
        library.Theme:Bind(line, "TextMuted", "BackgroundColor3")
    end
    scope:Give(self.Titlebar.InputBegan:Connect(function(input)
        if pressing(input) and canInteract(library, self.Titlebar, input.Position) and not Util.Contains(self.Controls, input.Position) and not Util.Contains(self.SearchButton, input.Position) and not Util.Contains(self.SearchField, input.Position) then self:BeginDrag(input) end
    end))
    scope:Give(self.ResizeHandle.InputBegan:Connect(function(input)
        if pressing(input) and canInteract(library, self.ResizeHandle, input.Position) and not self.Minimized then self:BeginResize(input) end
    end))
    scope:Give(self.Root.InputBegan:Connect(function(input)
        if pressing(input) and canInteract(library, self.Root, input.Position) then self:Focus() end
    end))
    scope:Give(self.TabScroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function() self:_MoveIndicator(true) end))
    scope:Give(library.Theme.Changed:Connect(function()
        for _, tab in ipairs(self.Tabs) do
            library.Theme:Bind(tab.Button, tab == self.ActiveTab and "Accent" or "TextMuted", "TextColor3")
        end
    end))
    scope:Give(library.StyleChanged:Connect(function(style)
        if not self.BackgroundTransparencyExplicit then self:SetBackgroundTransparency(style.BackgroundTransparency) end
    end))
    if options.ToggleKey then scope:Give(library.Input:Bind(options.ToggleKey, function()
        if self.Minimized then self:RestoreMinimized() else self:SetVisible(not self.Visible) end
    end)) end
    self:Restore(library.LoadedWindows[self.PersistenceKey])
    self:Refresh()
    self:_AvoidOverlap()
    if options.Visible == true or (options.Visible == nil and library.Visible ~= false) then self:SetVisible(true, true) end
    return self
end

function Window:_MoveIndicator(instant)
    if not self.ActiveTab or self.Destroyed or self.Minimized then
        self.Indicator.Visible = false
        return
    end
    local sidebar = self.EffectiveNavigation == "Sidebar"
    local parent = sidebar and self.Sidebar or self.Tabbar
    if self.Indicator.Parent ~= parent then
        self.Indicator.Parent = parent
        self.IndicatorGoal = nil
    end
    self.Indicator.Visible = true
    local button = self.ActiveTab.Button
    local scale = math.max(0.01, Util.Finite(self.Scale.Scale, 1))
    local goals
    if sidebar then
        local y = (button.AbsolutePosition.Y - parent.AbsolutePosition.Y) / scale + 1
        local x = (button.AbsolutePosition.X - parent.AbsolutePosition.X) / scale + 2
        local width = math.min(math.max(24, button.AbsoluteSize.X / scale - 4), self.Library.Layout:Measure(self.ActiveTab.Name, button.TextSize) + 28)
        local height = math.max(24, button.AbsoluteSize.Y / scale - 4)
        goals = {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height)}
    else
        local x = (button.AbsolutePosition.X - parent.AbsolutePosition.X) / scale - 2
        local y = (button.AbsolutePosition.Y - parent.AbsolutePosition.Y) / scale - 2
        goals = {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(button.AbsoluteSize.X / scale + 4, button.AbsoluteSize.Y / scale + 4)}
    end
    if self.IndicatorGoal and self.IndicatorGoal.Position == goals.Position and self.IndicatorGoal.Size == goals.Size then return end
    self.IndicatorGoal = goals
    if instant then
        self.Library.Animation:Cancel(self.Indicator)
        self.Indicator.Position = goals.Position
        self.Indicator.Size = goals.Size
    else self.Library.Animation:Tween(self.Indicator, 0.18, goals, Enum.EasingStyle.Quint) end
end

function Window:Tab(options)
    options = options or {}
    local library = self.Library
    local scope = Ownership.new()
    local button, border = library.Layout:Button(self.TabScroller, options.Name or "Tab", scope, {Transparent = true, TextSize = 13})
    button.LayoutOrder = (#self.Tabs + 1) * 1000
    button.Size = UDim2.fromOffset(math.max(60, library.Layout:Measure(options.Name or "Tab", 13) + 28), 30)
    local tree = Util.Create("Frame", {Name = "TreeConnector", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 0}, self.Sidebar)
    local stem = Util.Create("Frame", {Name = "Stem", BackgroundColor3 = library.Theme:Get("TextMuted"), BackgroundTransparency = 0.45, Size = UDim2.fromOffset(1, 0), Visible = false, ZIndex = 0}, tree)
    library.Theme:Bind(stem, "TextMuted", "BackgroundColor3")
    scope:Give(function() if tree then library:_DisposeTree(tree) end end)
    local page = Util.Create("Frame", {Name = "Page_" .. tostring(#self.Tabs + 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false}, self.Body)
    local subbar = Util.Create("Frame", {Name = "SubTabBar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Visible = false, ZIndex = 2}, page)
    Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, subbar)
    local content = scroll(library, page, "ContentRoot")
    local tab = setmetatable({Window = self, Owner = self, Library = library, Scope = scope, Name = options.Name or "Tab", Button = button, Border = border, Tree = tree, Stem = stem, Page = page, SubBar = subbar, Content = content, SectionRoot = sectionRoot(content, "SectionRoot", 0), Sections = {}, SubTabs = {}, Destroyed = false}, Tab)
    self.Scope:Give(tab); self.Tabs[#self.Tabs + 1] = tab
    scope:Give(button.Activated:Connect(function() tab:Select() end))
    scope:Give(button:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
        if self.ActiveTab == tab then
            self:_MoveIndicator(true)
            tab:_LayoutTree()
        end
    end))
    if not self.ActiveTab or self.SavedTab == tab.Name then tab:Select(true) end
    return tab
end

function Window:SetBackgroundTransparency(value)
    local transparency = Util.Clamp(Util.Finite(value, self.BackgroundTransparency or 0), 0, 1)
    self.BackgroundTransparency = transparency
    if self.Backdrop then self.Backdrop.BackgroundTransparency = math.min(1, transparency + 0.08) end
    if self.Surface then self.Surface.BackgroundTransparency = transparency end
    if self.Titlebar then self.Titlebar.BackgroundTransparency = transparency end
    if self.TitlebarBottom then self.TitlebarBottom.BackgroundTransparency = transparency end
    if self.Sidebar then self.Sidebar.BackgroundTransparency = transparency end
    return transparency
end

function Window:_AvoidRects()
    local rects = {}
    local roots = self.AvoidGui
    if typeof(roots) == "Instance" then
        local rect = guiRect(roots)
        if rect then rects[#rects + 1] = rect end
    elseif type(roots) == "table" then
        for _, root in pairs(roots) do
            local rect = guiRect(root)
            if rect then rects[#rects + 1] = rect end
        end
    end
    if type(getgenv) == "function" then
        local ok, shared = pcall(getgenv)
        local registry = ok and type(shared) == "table" and shared.__PONCHO_WINDOW_RECTS
        if type(registry) == "table" then
            for _, record in pairs(registry) do
                if not (type(record) == "table" and record.Root == self.Root) then
                    local rect = recordRect(record)
                    if rect then rects[#rects + 1] = rect end
                end
            end
        end
    end
    return rects
end

function Window:_AvoidOverlap()
    if self.Destroyed or not self.AutoPosition or self.UserPlaced then return false end
    self.AutoPosition = false
    local current = guiRect(self.Root, true)
    if not current then return false end
    local rects = self:_AvoidRects()
    local colliding = {}
    for _, rect in ipairs(rects) do
        if overlaps(current, rect) then colliding[#colliding + 1] = rect end
    end
    if #colliding == 0 then return false end
    local parent = self.Root.Parent
    local parentPosition = parent and parent.AbsolutePosition or Vector2.new()
    local viewport = self.Library.Layer.AbsoluteSize
    local padding = self.AvoidPadding
    local function place(x, y)
        x = Util.Clamp(x, parentPosition.X + 8, parentPosition.X + math.max(8, viewport.X - current.Width - 8))
        y = Util.Clamp(y, parentPosition.Y + 8, parentPosition.Y + math.max(8, viewport.Y - current.Height - 8))
        local offsetX = math.floor(x - parentPosition.X)
        local offsetY = math.floor(y - parentPosition.Y)
        local candidate = {X = parentPosition.X + offsetX, Y = parentPosition.Y + offsetY, Width = current.Width, Height = current.Height}
        for _, rect in ipairs(rects) do if overlaps(candidate, rect) then return false end end
        self.Root.Position = UDim2.fromOffset(offsetX, offsetY)
        return true
    end
    for _, rect in ipairs(colliding) do
        if place(rect.X + rect.Width + padding, current.Y) or place(rect.X - current.Width - padding, current.Y) or place(current.X, rect.Y + rect.Height + padding) or place(current.X, rect.Y - current.Height - padding) then return true end
    end
    return false
end

function Window:Fit()
    if self.Destroyed then return end
    local viewport = self.Library.Layer.AbsoluteSize
    local effective = math.min(self.Library.Style.Scale, math.max(0.1, (viewport.X - 16) / self.MinimumSize.X), math.max(0.1, (viewport.Y - 16) / self.MinimumSize.Y))
    self.Scale.Scale = effective
    local maximum = Vector2.new(math.max(self.MinimumSize.X, (viewport.X - 16) / effective), math.max(self.MinimumSize.Y, (viewport.Y - 16) / effective))
    local height = Util.Clamp(self.LogicalSize.Y, self.MinimumSize.Y, maximum.Y)
    local width = Util.Clamp(self.LogicalSize.X, self.MinimumSize.X, maximum.X)
    self.Root.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
    self.LogicalSize = Vector2.new(width, height)
    self.Root.Position = UDim2.fromOffset(math.floor(Util.Clamp(self.Root.Position.X.Offset, 8, math.max(8, viewport.X - width * effective - 8))), math.floor(Util.Clamp(self.Root.Position.Y.Offset, 8, math.max(8, viewport.Y - height * effective - 8))))
end

function Window:SetNavigation(mode)
    if mode ~= "Tabs" and mode ~= "Sidebar" then return false, "navigation must be Tabs or Sidebar" end
    if self.Destroyed then return false, "window is destroyed" end
    self.Navigation = mode
    self.Library:_ClosePopups()
    self:Refresh()
    self.Library:_QueueSave()
    return true
end

function Window:_LayoutNavigation()
    local sidebar = self.Navigation == "Sidebar" and self.LogicalSize.X >= self.SidebarWidth + 340
    self.EffectiveNavigation = sidebar and "Sidebar" or "Tabs"
    self.Sidebar.Visible = sidebar and not self.Minimized
    self.Tabbar.Visible = not sidebar and not self.Minimized
    if sidebar then
        self.TabScroller.Parent = self.Sidebar
        self.TabScroller.Position = UDim2.fromOffset(8, 32)
        self.TabScroller.Size = UDim2.new(1, -16, 1, -42)
        self.TabScroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
        self.TabScroller.ScrollingDirection = Enum.ScrollingDirection.Y
        self.TabLayout.FillDirection = Enum.FillDirection.Vertical
        self.TabLayout.Padding = UDim.new(0, 5)
        self.BodyOrigin = UDim2.fromOffset(self.SidebarWidth + 24, 56)
        self.Body.Size = UDim2.new(1, -self.SidebarWidth - 36, 1, -86)
    else
        self.TabScroller.Parent = self.Tabbar
        self.TabScroller.Position = UDim2.fromOffset(0, 0)
        self.TabScroller.Size = UDim2.new(1, 0, 1, -4)
        self.TabScroller.AutomaticCanvasSize = Enum.AutomaticSize.X
        self.TabScroller.ScrollingDirection = Enum.ScrollingDirection.X
        self.TabLayout.FillDirection = Enum.FillDirection.Horizontal
        self.TabLayout.Padding = UDim.new(0, 6)
        self.BodyOrigin = UDim2.fromOffset(12, 94)
        self.Body.Size = UDim2.new(1, -24, 1, -124)
    end
    self.Body.Position = self.BodyOrigin
    for index, tab in ipairs(self.Tabs) do
        tab.Button.LayoutOrder = index * 1000
        tab.Button.Text = tab.Name
        tab.Button.TextSize = sidebar and 12 or 13
        tab.Button.TextXAlignment = sidebar and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
        tab.Button.Size = sidebar and UDim2.new(1, -2, 0, 34) or UDim2.fromOffset(math.max(60, self.Library.Layout:Measure(tab.Name, 13) + 28), 30)
        tab:_LayoutContent()
    end
end

function Window:Refresh(instant, skipIndicator)
    self:Fit()
    if self.SearchOpen then self:_LayoutSearch(instant == true or self.Resizing) end
    self:_LayoutNavigation()
    for _, tab in ipairs(self.Tabs) do
        for _, section in ipairs(tab.Sections) do section:Refresh() end
        for _, subtab in ipairs(tab.SubTabs) do for _, section in ipairs(subtab.Sections) do section:Refresh() end end
    end
    if not skipIndicator then self:_MoveIndicator(instant ~= false) end
end

function Window:_CancelDragMotion()
    self.DragGeneration = (self.DragGeneration or 0) + 1
    self.Dragging = false
    self.DragTarget = nil
    self.DragMotion = nil
    self.Scope:Clean("drag-motion")
end

function Window:BeginDrag(input)
    if self.Destroyed or self.Minimized then return end
    self.UserPlaced = true
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag(self)
    self.Library.Animation:Cancel(self.Root, "Position")
    self:Focus(); self.Library:_ClosePopups()
    local start = pointer(input)
    local origin = UDim2.fromOffset(Util.Finite(self.Root.Position.X.Offset, 0), Util.Finite(self.Root.Position.Y.Offset, 0))
    local generation = self.DragGeneration
    local token = self.Library.Input:Drag(self, input, function(point)
        if self.DragGeneration ~= generation then return end
        local current = Vector2.new(Util.Finite(point and point.X, start.X), Util.Finite(point and point.Y, start.Y))
        local delta = current - start
        local viewport = self.Library.Layer.AbsoluteSize
        self.DragTarget = UDim2.fromOffset(Util.Clamp(origin.X.Offset + delta.X, 8, math.max(8, Util.Finite(viewport.X, 0) - self.Root.AbsoluteSize.X - 8)), Util.Clamp(origin.Y.Offset + delta.Y, 8, math.max(8, Util.Finite(viewport.Y, 0) - self.Root.AbsoluteSize.Y - 8)))
    end, function(_, _, cancelled)
        if self.DragGeneration ~= generation then return end
        self.Dragging = false
        if not cancelled then self.Library:_QueueSave() end
    end)
    if not token.Drag.Active then return end
    self.Dragging = true
    self.DragTarget = origin
    local motion
    motion = self.Library.Runtime:Every(function(delta)
        if self.Destroyed or self.DragGeneration ~= generation or self.DragMotion ~= motion then
            motion:Disconnect()
            return
        end
        local target = self.DragTarget
        if not target then
            motion:Disconnect()
            return
        end
        self.Root.Position = self.Root.Position:Lerp(target, math.min(1, 32 * Util.Clamp(Util.Finite(delta, 0), 0, 1)))
        if not self.Dragging and (Vector2.new(self.Root.Position.X.Offset, self.Root.Position.Y.Offset) - Vector2.new(target.X.Offset, target.Y.Offset)).Magnitude < 0.5 then
            self.Root.Position = target
            self.DragMotion = nil
            self.Scope:Clean("drag-motion")
        end
    end)
    self.DragMotion = motion
    self.Scope:Give(motion, "drag-motion")
end

function Window:BeginResize(input)
    if self.Destroyed or self.Minimized then return end
    self.UserPlaced = true
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag()
    self.Library.Animation:Cancel(self.Root)
    self:Focus(); self.Library:_ClosePopups()
    self.Resizing = true
    self.ResizeStart = {Pointer = pointer(input), Size = Vector2.new(self.Root.Size.X.Offset, self.Root.Size.Y.Offset), Position = self.Root.Position, Scale = math.max(0.01, Util.Finite(self.Scale.Scale, 1))}
    self.Library.Input:Drag(self, input, function(point) self:ResizeTo(Vector2.new(Util.Finite(point and point.X, 0), Util.Finite(point and point.Y, 0))) end, function(_, _, cancelled)
        self.Resizing = false
        if not cancelled then self.Library:_QueueSave() end
    end)
end

function Window:ResizeTo(position)
    if not self.ResizeStart then return end
    local state = self.ResizeStart
    position = Vector2.new(Util.Finite(position and position.X, state.Pointer.X), Util.Finite(position and position.Y, state.Pointer.Y))
    local delta = (position - state.Pointer) / math.max(0.01, Util.Finite(state.Scale, 1))
    local viewport = self.Library.Layer.AbsoluteSize
    local maximum = Vector2.new(math.max(self.MinimumSize.X, (viewport.X - state.Position.X.Offset - 8) / state.Scale), math.max(self.MinimumSize.Y, (viewport.Y - state.Position.Y.Offset - 8) / state.Scale))
    self.LogicalSize = Vector2.new(Util.Clamp(state.Size.X + delta.X, self.MinimumSize.X, maximum.X), Util.Clamp(state.Size.Y + delta.Y, self.MinimumSize.Y, maximum.Y))
    self.Root.Position = state.Position
    self:Refresh()
    self.NormalSize = self.LogicalSize
    self.Expanded = false
end

function Window:_ApplyClose()
    if self.Destroyed or self.ApplyingClose then return false end
    self.ApplyingClose = true
    self.ClosePending = false
    self.CloseConfirmation = nil
    self.Library.Popup:CloseOwner(self)
    if type(self.OnClose) == "function" then
        local ok, detail = xpcall(function() self.OnClose(self, self.CloseBehavior) end, debug.traceback)
        if not ok then self.Library:_Error(detail) end
    end
    if self.CloseBehavior == "Hide" then
        self:SetVisible(false)
    elseif self.CloseBehavior == "Destroy" then
        self:Destroy()
    else
        self.Library:Unload()
    end
    self.ApplyingClose = false
    return true
end

function Window:RequestClose(force)
    if self.Destroyed then return false end
    if force == true then return self:_ApplyClose() end
    if self.ClosePending then return self.CloseConfirmation end
    if self.ConfirmClose and force ~= true then
        self.ClosePending = true
        local title, text, confirmText, warning
        if self.CloseBehavior == "Hide" then
            title = "Hide " .. tostring(self.Title.Text) .. "?"
            text = "This will hide the window. You can reopen it later."
            confirmText = "Hide window"
            warning = false
        elseif self.CloseBehavior == "Destroy" then
            title = "Destroy " .. tostring(self.Title.Text) .. "?"
            text = "This will destroy the window and release its controls."
            confirmText = "Destroy window"
            warning = true
        else
            title = "Close " .. tostring(self.Title.Text) .. "?"
            text = "This will unload the interface and run its teardown handlers."
            confirmText = "Close script"
            warning = true
        end
        local record = self.Library:Confirm({Owner = self, Title = title, Text = text, ConfirmText = confirmText, CancelText = "Keep open", Warning = warning, Destructive = warning, OnConfirm = function() self:_ApplyClose() end, OnCancel = function()
            self.ClosePending = false
            self.CloseConfirmation = nil
        end})
        self.CloseConfirmation = record
        if not record then self.ClosePending = false end
        return record
    end
    return self:_ApplyClose()
end

function Window:OpenSearch()
    if self.Destroyed then return nil end
    if not self.Library.Visible then self.Library:SetVisible(true) end
    if not self.Visible then self:SetVisible(true, true) end
    self:_SetSearchVisible(true)
    local record = self.Library:OpenCommandPalette({Anchor = self.SearchButton, Icon = self.SearchGlyph, Owner = self, InputParent = self.SearchField, Width = self.SearchWidth, OnClosing = function() self:_SetSearchVisible(false) end})
    if not record then self:_SetSearchVisible(false) end
    return record
end

function Window:_LayoutSearch(instant)
    if not self.SearchField then return end
    local width = self.SearchOpen and math.max(80, math.min(320, self.LogicalSize.X - self.ControlWidth - 160)) or 0
    self.SearchWidth = width
    local target = UDim2.fromOffset(width, 28)
    local titleWidth = self.SearchOpen and math.max(48, self.LogicalSize.X - self.ControlWidth - 56 - width - 28) or nil
    self.Title.Size = titleWidth and UDim2.new(0, titleWidth, 1, 0) or UDim2.new(1, -self.ControlWidth - 64, 1, 0)
    if instant or self.Library.Flags.DisableAnimations then
        self.Library.Animation:Cancel(self.SearchField, "Size")
        self.SearchField.Size = target
    else self.Library.Animation:Tween(self.SearchField, 0.18, {Size = target}, Enum.EasingStyle.Quint) end
end

function Window:_SetSearchVisible(visible)
    if self.Destroyed or self.SearchOpen == visible then return end
    self.Scope:Clean("search-collapse")
    self.SearchOpen = visible == true
    self.SearchField.Visible = true
    self:_LayoutSearch(false)
    if not self.SearchOpen then
        if self.Library.Flags.DisableAnimations then self.SearchField.Visible = false
        else self.Scope:Give(self.Library.Runtime:Delay(0.2 / self.Library.Flags.AnimationSpeed, function() if not self.SearchOpen then self.SearchField.Visible = false end end), "search-collapse") end
    end
end

function Window:SetVisible(visible, instant)
    if self.Destroyed then return end
    self.Transition += 1
    local serial = self.Transition
    self.Scope:Clean("visibility-transition")
    self.Library.Animation:Cancel(self.Body, "Position")
    self.Library.Animation:Cancel(self.Presentation, "Size")
    if visible == true and self.Minimized then
        self.Visible = false
        self.Closing = true
        self.Presentation.Size = UDim2.fromScale(0, 0)
        self.Outline.Enabled = false
        self.Root.Visible = false
        self.RestoreHandle.Visible = self.Library.Visible ~= false
        return false
    end
    self.Visible = visible == true
    self.Closing = not self.Visible
    self.RestoreHandle.Visible = false
    if instant or self.Library.Flags.DisableAnimations then
        self.Presentation.Size = self.Visible and UDim2.fromScale(1, 1) or UDim2.fromScale(0, 0)
        self.Outline.Enabled = self.Visible
        self.Root.Visible = self.Visible
        if self.Visible then
            self.Body.Position = self.BodyOrigin or UDim2.fromOffset(12, 94)
            if self.ActiveTab then self.ActiveTab:Select(true) end
        else
            self.Library.Popup:CloseOwner(self)
            self.Library:_HideTooltip()
            self:_CancelDragMotion()
            self.Library.Input:CancelDrag(self)
            self.RestoreHandle.Visible = self.Minimized and self.Library.Visible ~= false
        end
        return
    end
    if self.Visible then
        self.Root.Visible = true
        self.Outline.Enabled = false
        self.Body.Position = self.BodyOrigin or UDim2.fromOffset(12, 94)
        if self.ActiveTab then self.ActiveTab:Select(true) end
        self.Presentation.Size = UDim2.fromScale(0, 0)
        self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(1, 0)}, Enum.EasingStyle.Quint)
        self.Scope:Give(self.Library.Runtime:Delay(0.11 / self.Library.Flags.AnimationSpeed, function()
            if self.Transition == serial and self.Visible then
                self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(1, 1)}, Enum.EasingStyle.Quint)
                self.Outline.Enabled = true
            end
        end), "visibility-transition")
    else
        self.Library.Popup:CloseOwner(self)
        self.Library:_HideTooltip()
        self:_CancelDragMotion()
        self.Library.Input:CancelDrag(self)
        self.Outline.Enabled = false
        self.Presentation.Size = UDim2.fromScale(1, 1)
        self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(1, 0)}, Enum.EasingStyle.Quint)
        self.Scope:Give(self.Library.Runtime:Delay(0.11 / self.Library.Flags.AnimationSpeed, function()
            if self.Transition ~= serial or self.Visible then return end
            self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(0, 0)}, Enum.EasingStyle.Quint)
            self.Scope:Give(self.Library.Runtime:Delay(0.11 / self.Library.Flags.AnimationSpeed, function()
                if self.Transition == serial and not self.Visible then
                    self.Root.Visible = false
                    self.RestoreHandle.Visible = self.Minimized and self.Library.Visible ~= false
                end
            end), "visibility-transition")
        end), "visibility-transition")
    end
end

function Window:SetMinimized(minimized, instant)
    minimized = minimized == true
    if minimized == self.Minimized or self.Destroyed then return false end
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag(self)
    self.Library:_ClosePopups()
    self.Minimized = minimized
    self.Scope:Clean("minimize-transition")
    if minimized then
        self.RestoreHandle.Position = self.Root.Position
        self:_LayoutNavigation()
        self:_MoveIndicator(true)
        self:SetVisible(false, true)
    else
        self.RestoreHandle.Visible = false
        self:Refresh(true)
        self:SetVisible(true, instant)
    end
    if not self.Restoring then self.Library:_QueueSave() end
    return true
end

function Window:RestoreMinimized(instant)
    if self.Destroyed or not self.Minimized then return false end
    return self:SetMinimized(false, instant)
end

function Window:SetExpanded(expanded)
    expanded = expanded == true
    if expanded == self.Expanded or self.Destroyed then return end
    self:SetMinimized(false, true)
    self.Expanded = expanded
    if expanded then
        local viewport = self.Library.Layer.AbsoluteSize
        self.LogicalSize = Vector2.new(math.min(640, (viewport.X - 24) / self.Scale.Scale), math.min(780, (viewport.Y - 24) / self.Scale.Scale))
    else self.LogicalSize = self.NormalSize end
    self:Refresh(); if not self.Restoring then self.Library:_QueueSave() end
end

function Window:Serialize()
    return {X = self.Root.Position.X.Offset, Y = self.Root.Position.Y.Offset, Width = self.NormalSize.X, Height = self.NormalSize.Y, Minimized = self.Minimized, Expanded = self.Expanded, Navigation = self.Navigation, SidebarWidth = self.SidebarWidth, Tab = self.ActiveTab and self.ActiveTab.Name, SubTab = self.ActiveTab and self.ActiveTab.ActiveSubTab and self.ActiveTab.ActiveSubTab.Name}
end

function Window:Restore(values)
    if type(values) ~= "table" then return end
    self.Restoring = true
    if values.Navigation == "Sidebar" or values.Navigation == "Tabs" then self.Navigation = values.Navigation end
    self.SidebarWidth = Util.Clamp(Util.Finite(values.SidebarWidth, self.SidebarWidth), 140, 220)
    self.Sidebar.Size = UDim2.new(0, self.SidebarWidth, 1, -86)
    self.NormalSize = Vector2.new(math.max(self.MinimumSize.X, Util.Finite(values.Width, self.NormalSize.X)), math.max(self.MinimumSize.Y, Util.Finite(values.Height, self.NormalSize.Y)))
    self.LogicalSize = self.NormalSize
    self.Root.Position = UDim2.fromOffset(Util.Finite(values.X, self.Root.Position.X.Offset), Util.Finite(values.Y, self.Root.Position.Y.Offset))
    self:Fit()
    self.SavedTab = values.Tab
    self.SavedSubTab = values.SubTab
    for _, tab in ipairs(self.Tabs) do
        if tab.Name == self.SavedTab then
            tab:Select(true)
            for _, subtab in ipairs(tab.SubTabs) do if subtab.Name == self.SavedSubTab then subtab:Select() end end
        end
    end
    self.Expanded = false
    if values.Expanded == true then self:SetExpanded(true) end
    self:SetMinimized(values.Minimized == true, true)
    self.Restoring = false
end

function Window:Focus() self.Library:_FocusWindow(self) end
function Window:CreateSubWindow(options) return self.Library:CreateWindow(options) end

function Window:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag(self)
    self.Library.Popup:CloseOwner(self)
    self.Library:_UnregisterWindow(self)
    self.Scope:Destroy()
end

return Window
end
local __results = {}
local __context = {modules = {}, test = function(name, callback)
    local started = os.clock()
    local warningStart = #__testWarnings
    local ok, detail = xpcall(callback, debug.traceback)
    task.wait()
    if ok and #__testWarnings > warningStart then ok = false; detail = table.concat(__testWarnings, "\n", warningStart + 1) end
    __results[#__results + 1] = {Name = name, Passed = ok, Detail = ok and "" or tostring(detail), Seconds = os.clock() - started}
    print(ok and "PONCHO_CONTRACT_CASE_PASS" or "PONCHO_CONTRACT_CASE_FAIL", name, ok and "" or detail)
end}
for name in pairs(__factories) do __context.modules[name] = __require(name) end
local __suite_lifecycle = (function()
return function(Ownership, context)
    context.test("ownership deduplicates resources", function()
        local scope = Ownership.new()
        local count = 0
        local item = {Destroy = function()
            count += 1
        end}
        scope:Give(item)
        scope:Give(item)
        scope:Destroy()
        scope:Destroy()
        assert(count == 1, "same resource released more than once")
    end)
    context.test("auto-adopted resources can acquire a cleanup key without duplicate ownership", function()
        local scope = Ownership.new()
        local released = 0
        local item = {Destroy = function() released += 1 end}
        scope:Give(item)
        scope:Give(item, "timer")
        assert(scope:Count() == 1)
        scope:Clean("timer")
        assert(scope:Count() == 0 and released == 1, "auto-adoption swallowed the named cleanup key")
        scope:Destroy()
        assert(released == 1)
    end)
    context.test("rekeying an owned resource replaces the old slot exactly once", function()
        local scope = Ownership.new()
        local firstReleased, secondReleased = 0, 0
        local first = {Destroy = function() firstReleased += 1 end}
        local second = {Destroy = function() secondReleased += 1 end}
        scope:Give(first, "first")
        scope:Give(second, "second")
        scope:Give(second, "first")
        assert(firstReleased == 1 and secondReleased == 0 and scope:Count() == 1)
        assert(scope.ByKey.second == nil and scope.ByKey.first.Item == second)
        scope:Destroy()
        assert(firstReleased == 1 and secondReleased == 1)
    end)
    context.test("keyed replacement rejects reentrant competing ownership", function()
        local scope = Ownership.new()
        local released = 0
        local nested = {Destroy = function() released += 1 end}
        scope:Give({Destroy = function() scope:Give(nested, "slot") end}, "slot")
        local replacement = {Destroy = function() end}
        scope:Give(replacement, "slot")
        assert(scope:Count() == 1 and scope.ByKey.slot.Item == replacement, "reentrant destructor created two owners for one key")
        assert(released == 1, "rejected reentrant resource was leaked")
        scope:Destroy()
    end)
    context.test("keyed replacement survives destruction of its scope during cleanup", function()
        local scope = Ownership.new()
        local released = 0
        scope:Give({Destroy = function() scope:Destroy() end}, "slot")
        scope:Give({Destroy = function() released += 1 end}, "slot")
        assert(scope.Destroyed and scope:Count() == 0 and released == 1, "replacement was registered after its scope died")
    end)
    context.test("ownership tolerates child removal during cleanup", function()
        local parent = Ownership.new()
        local first = {Destroy = function() end}
        local second
        second = {Destroy = function()
            parent:Remove(second)
        end}
        parent:Give(first)
        parent:Give(second)
        parent:Destroy()
        assert(#parent.Items == 0)
    end)
end

end)()
__context.test("lifecycle suite runner", function() __suite_lifecycle(__require("Ownership"), __context) end)
local __suite_input = (function()
return function(Input, context)
    local function makeSignal()
        local listeners = {}
        local signal = {}
        function signal:Connect(callback)
            local record = {Callback = callback, Connected = true}
            table.insert(listeners, record)
            local connection = {}
            function connection:Disconnect()
                if not record.Connected then
                    return
                end
                record.Connected = false
                for index = #listeners, 1, -1 do
                    if listeners[index] == record then
                        table.remove(listeners, index)
                        break
                    end
                end
            end
            connection.Destroy = connection.Disconnect
            return connection
        end
        function signal:Fire(...)
            local args = table.pack(...)
            local snapshot = {}
            for _, record in ipairs(listeners) do
                table.insert(snapshot, record)
            end
            for _, record in ipairs(snapshot) do
                if record.Connected then
                    record.Callback(table.unpack(args, 1, args.n))
                end
            end
        end
        return signal
    end

    local function makeRuntime()
        local service = {
            InputBegan = makeSignal(),
            InputEnded = makeSignal(),
            InputChanged = makeSignal(),
            WindowFocusReleased = makeSignal(),
            TextBoxFocused = makeSignal(),
            TextBoxFocusReleased = makeSignal(),
            FocusedTextBox = nil,
        }
        function service:GetFocusedTextBox()
            return self.FocusedTextBox
        end
        local runtime = {
            UserInputService = service,
            Deferred = {},
            Timers = {},
            EveryCallbacks = {},
        }
        local function tokenFor(record)
            local token = {}
            function token:Cancel()
                record.Active = false
            end
            token.Disconnect = token.Cancel
            token.Destroy = token.Cancel
            return token
        end
        function runtime:Defer(callback, owner)
            local record = {Callback = callback, Owner = owner, Active = true}
            table.insert(self.Deferred, record)
            return tokenFor(record)
        end
        function runtime:Delay(seconds, callback, owner)
            local record = {Seconds = seconds, Callback = callback, Owner = owner, Active = true}
            table.insert(self.Timers, record)
            return tokenFor(record)
        end
        function runtime:Every(callback, owner)
            local record = {Callback = callback, Owner = owner, Active = true}
            table.insert(self.EveryCallbacks, record)
            return tokenFor(record)
        end
        function runtime:Flush()
            while #self.Deferred > 0 do
                local record = table.remove(self.Deferred, 1)
                if record.Active then
                    record.Callback()
                end
            end
        end
        function runtime:RunTimers()
            local timers = self.Timers
            self.Timers = {}
            for _, record in ipairs(timers) do
                if record.Active then
                    record.Callback()
                end
            end
        end
        return runtime, service
    end

    local function keyboard(key, position)
        return {
            UserInputType = Enum.UserInputType.Keyboard,
            KeyCode = key,
            Position = position,
        }
    end

    local function pointer(inputType, position)
        local input = {
            UserInputType = inputType,
            KeyCode = nil,
            Position = position,
        }
        return input, function(nextPosition) input.Position = nextPosition end
    end

    local function contains(values, target)
        for _, value in ipairs(values) do
            if value == target then
                return true
            end
        end
        return false
    end

    context.test("parse accepts valid bindings and rejects unrelated input types", function()
        local chord = Input.Parse("Ctrl+K")
        assert(chord ~= nil, "Ctrl+K must parse")
        assert(chord.Key == Enum.KeyCode.K, "chord key must be K")
        assert(#chord.Modifiers == 1 and chord.Modifiers[1] == Enum.KeyCode.LeftControl, "chord modifier must be LeftControl")
        assert(Input.Parse("M1") == Enum.UserInputType.MouseButton1, "M1 must parse")
        assert(Input.Parse("Enum.KeyCode.RightShift") == Enum.KeyCode.RightShift, "enum-name strings must parse")
        local serialized = Input.Parse({Key = "K", Modifiers = {"LeftControl", "RightShift"}})
        assert(serialized ~= nil and serialized.Key == Enum.KeyCode.K, "serialized chord key must parse")
        assert(#serialized.Modifiers == 2, "serialized chord modifiers must parse")
        assert(Input.Parse(Enum.UserInputType.MouseMovement) == nil, "mouse movement is not bindable")
        assert(Input.Parse("Keyboard") == nil, "keyboard input type is not a binding")
    end)

    context.test("dispatcher normalizes chords, labels bindings, and removes disconnected records", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        assert(dispatcher.UserInputService == service, "runtime input service must be used")
        dispatcher:Start()
        assert(dispatcher:Normalize(keyboard(Enum.KeyCode.K)) == Enum.KeyCode.K, "keyboard input must normalize to KeyCode")
        assert(dispatcher:Normalize(pointer(Enum.UserInputType.MouseButton1)) == Enum.UserInputType.MouseButton1, "pointer input must normalize to UserInputType")
        assert(dispatcher:Label("Ctrl+K") == "Ctrl + K", "chord label must be human-readable")
        assert(dispatcher:Label("M2") == "M2", "mouse label must be compact")
        local calls = {}
        local handle = dispatcher:Bind("Ctrl+K", function(input, processed, metadata, phase, state)
            table.insert(calls, {Input = input, Processed = processed, Metadata = metadata, Phase = phase, State = state})
        end)
        assert(handle.Record.Mode == "Press", "default mode must be Press")
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(#calls == 1, "chord press must fire once")
        assert(calls[1].Phase == "Began" and calls[1].State == true, "press callback arguments must include began and true")
        assert(calls[1].Metadata == handle.Record.Metadata, "callback metadata must be record metadata")
        assert(contains(dispatcher:Conflicts("Ctrl+K"), handle.Record), "conflicts must return equivalent active records")
        assert(#dispatcher:Conflicts("Ctrl+K", handle.Record) == 0, "conflicts must exclude the requested record")
        assert(handle:SetBinding("M1") == Enum.UserInputType.MouseButton1, "SetBinding must parse binding values")
        service.InputBegan:Fire(pointer(Enum.UserInputType.MouseButton1), false)
        runtime:Flush()
        assert(#calls == 2, "rebound pointer input must fire")
        handle:Disconnect()
        assert(#dispatcher.Binds == 0, "Disconnect must physically remove the record")
        assert(handle.Record.Callback == nil, "Disconnect must clear callback references")
        dispatcher:Destroy()
    end)

    context.test("modes suppress invalid begins and release active holds", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local holdCalls = {}
        local function holdCallback(_, _, _, phase, state)
            table.insert(holdCalls, {Phase = phase, State = state})
        end
        local hold = dispatcher:Bind("H", holdCallback, {Mode = "Hold", OnEnded = holdCallback})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.H), false)
        runtime:Flush()
        assert(hold:GetState() == true, "hold state must become true on began")
        service.FocusedTextBox = {}
        service.InputEnded:Fire(keyboard(Enum.KeyCode.H), true)
        runtime:Flush()
        assert(hold:GetState() == false, "hold state must become false on processed focused release")
        assert(#holdCalls == 2, "same OnEnded function must not double-call hold release")
        assert(holdCalls[1].Phase == "Began" and holdCalls[1].State == true, "hold begin state must be true")
        assert(holdCalls[2].Phase == "Ended" and holdCalls[2].State == false, "hold end state must be false")
        service.FocusedTextBox = nil
        local legacyEnded = 0
        local separateHold = dispatcher:Bind("J", function() end, {
            Mode = "Hold",
            OnEnded = function(_, _, _, phase, state)
                legacyEnded += 1
                assert(phase == "Ended" and state == false, "legacy OnEnded must receive end state")
            end,
        })
        service.InputBegan:Fire(keyboard(Enum.KeyCode.J), false)
        service.InputEnded:Fire(keyboard(Enum.KeyCode.J), false)
        runtime:Flush()
        assert(legacyEnded == 1, "distinct OnEnded callback must run once")
        local toggleStates = {}
        local toggle = dispatcher:Bind("T", function(_, _, _, _, state)
            table.insert(toggleStates, state)
        end, {Mode = "Toggle"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        service.InputEnded:Fire(keyboard(Enum.KeyCode.T), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        runtime:Flush()
        assert(#toggleStates == 2 and toggleStates[1] == true and toggleStates[2] == false, "toggle must ignore duplicate began events")
        assert(toggle:GetState() == false, "toggle state must report current state")
        local initial = {}
        local always = dispatcher:Bind("A", function(_, _, _, phase, state)
            table.insert(initial, {Phase = phase, State = state})
        end, {Mode = "Always"})
        assert(always:GetState() == true, "Always state must become true immediately")
        runtime:Flush()
        assert(#initial == 1 and initial[1].Phase == "Initial" and initial[1].State == true, "Always must publish one initial true state")
        local disabledCalls = 0
        local disabled = dispatcher:Bind("D", function()
            disabledCalls += 1
        end, {Mode = "Disabled"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.D), false)
        runtime:Flush()
        assert(disabled:GetState() == false and disabledCalls == 0, "Disabled bindings must stay inactive")
        local suppressed = 0
        local allowed = 0
        dispatcher:Bind("P", function()
            suppressed += 1
        end)
        dispatcher:Bind("O", function()
            allowed += 1
        end, {AllowProcessed = true})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.P), true)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.O), true)
        service.FocusedTextBox = {}
        service.InputBegan:Fire(keyboard(Enum.KeyCode.P), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.O), false)
        runtime:Flush()
        assert(suppressed == 0 and allowed == 2, "processed and focused begins must require AllowProcessed")
        dispatcher:Destroy()
        assert(separateHold:GetState() == false, "destroyed dispatcher handles must report false state")
    end)

    context.test("hold chords release when a required modifier rises", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local states = {}
        local hold = dispatcher:Bind("Ctrl+K", function(_, _, _, phase, state)
            table.insert(states, {Phase = phase, State = state})
        end, {Mode = "Hold"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(hold:GetState() == true, "chord hold did not activate")
        service.InputEnded:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        runtime:Flush()
        assert(hold:GetState() == false, "releasing a required modifier left the hold active")
        assert(#states == 2 and states[2].Phase == "Ended" and states[2].State == false, "modifier release did not publish one hold end")
        service.InputEnded:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(#states == 2, "primary release double-published a completed chord hold")
        dispatcher:Destroy()
    end)

    context.test("hold chords rearm when all components are held again", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local states = {}
        local hold = dispatcher:Bind("Ctrl+K", function(_, _, _, _, state)
            states[#states + 1] = state
        end, {Mode = "Hold"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        service.InputEnded:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        runtime:Flush()
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        runtime:Flush()
        assert(hold:GetState() == true and #states == 3 and states[3] == true, "re-pressing a required modifier did not rearm the chord hold")
        dispatcher:Destroy()
    end)

    context.test("gamepad key codes bind and capture through actual gamepad input", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local gamepad = {
            UserInputType = Enum.UserInputType.Gamepad1,
            KeyCode = Enum.KeyCode.ButtonA,
        }
        assert(Input.Parse("ButtonA") == Enum.KeyCode.ButtonA, "gamepad button did not parse")
        assert(dispatcher:Normalize(gamepad) == Enum.KeyCode.ButtonA, "gamepad input did not normalize to its key code")
        local activated = 0
        dispatcher:Bind("ButtonA", function()
            activated += 1
        end)
        service.InputBegan:Fire(gamepad, false)
        runtime:Flush()
        assert(activated == 1, "gamepad binding did not receive its matching input")
        local captured
        dispatcher:Capture(function(binding)
            captured = binding
        end)
        service.InputBegan:Fire(gamepad, false)
        assert(captured == Enum.KeyCode.ButtonA, "gamepad input did not complete capture")
        dispatcher:Destroy()
    end)

    context.test("capture replacement leaves a callback-created capture current", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local nested
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                assert(reason == "Replaced", "unexpected original capture cancellation")
                nested = dispatcher:Capture(function() end)
            end,
        })
        local replacement = dispatcher:Capture(function() end)
        assert(nested ~= nil and nested:Cancel() == true, "capture created during replacement was orphaned")
        assert(replacement:Cancel() == false, "superseded replacement token remained current")
        dispatcher:Destroy()
        assert(dispatcher.Capturing == nil and dispatcher.Destroyed, "capture dispatcher did not finish teardown")
    end)

    context.test("destroy rejects capture and drag created by cancellation callbacks", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local replacementCapture
        local replacementDrag
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                assert(reason == "Destroyed", "destroy used the wrong capture cancellation reason")
                replacementCapture = dispatcher:Capture(function() end)
            end,
        })
        dispatcher:Drag("original", pointer(Enum.UserInputType.MouseButton1, {X = 1, Y = 1}), function() end, function(_, _, cancelled)
            assert(cancelled, "destroy did not cancel the original drag")
            replacementDrag = dispatcher:Drag("replacement", pointer(Enum.UserInputType.MouseButton1, {X = 2, Y = 2}), function() end)
        end)
        dispatcher:Destroy()
        assert(dispatcher.Capturing == nil and dispatcher.Dragging == nil, "destroy retained a callback-created input owner")
        assert(replacementCapture and not replacementCapture.Capture.Active, "destroy admitted a callback-created capture")
        assert(replacementDrag and not replacementDrag.Drag.Active, "destroy admitted a callback-created drag")
        assert(replacementCapture:Cancel() == false and replacementDrag:Cancel() == false, "destroyed tokens remained cancellable")
        assert(#dispatcher.Connections == 0, "destroy did not release input listeners")
    end)

    context.test("capture completion preserves a fresh capture opened by its callback", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local replacement
        dispatcher:Capture(function()
            replacement = dispatcher:Capture(function() end)
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        assert(replacement ~= nil and dispatcher.Capturing == replacement.Capture, "completion wiped the fresh capture")
        assert(replacement:Cancel() == true and dispatcher.Capturing == nil, "fresh capture did not own its normal cancellation")
        dispatcher:Destroy()
    end)

    context.test("deferred callbacks cannot survive disconnect or destruction", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local disconnectedCalls = 0
        local handle = dispatcher:Bind("Q", function()
            disconnectedCalls += 1
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.Q), false)
        handle:Disconnect()
        runtime:Flush()
        assert(disconnectedCalls == 0, "queued callback must be suppressed after Disconnect")
        local destroyedCalls = 0
        dispatcher:Bind("W", function()
            destroyedCalls += 1
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.W), false)
        dispatcher:Destroy()
        runtime:Flush()
        assert(destroyedCalls == 0, "queued callback must be suppressed after Destroy")
    end)

    context.test("capture consumes all ordinary binds and returns chords clear cancel and timeout", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local ordinary = 0
        dispatcher:Bind("J", function()
            ordinary += 1
        end)
        dispatcher:Bind("K", function()
            ordinary += 1
        end)
        local captured = nil
        local cancelled = {}
        local token = dispatcher:Capture(function(binding)
            captured = binding
        end, {[Enum.KeyCode.J] = true}, {
            Previous = "K",
            OnCancel = function(previous, reason)
                table.insert(cancelled, {Previous = previous, Reason = reason})
            end,
        })
        service.InputBegan:Fire(keyboard(Enum.KeyCode.J), false)
        runtime:Flush()
        assert(ordinary == 0 and captured == nil, "blacklisted capture input must suppress ordinary binds without completing capture")
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(ordinary == 0, "accepted capture input must suppress ordinary binds")
        assert(captured ~= nil and captured.Key == Enum.KeyCode.K, "capture must return the pressed key")
        assert(#captured.Modifiers == 1 and captured.Modifiers[1] == Enum.KeyCode.LeftControl, "capture must include held modifiers")
        assert(token:Cancel() == false, "completed capture token must be inert")
        local clearCalls = 0
        local clearValue = false
        dispatcher:Capture(function(binding)
            clearCalls += 1
            clearValue = binding
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.Backspace), false)
        assert(clearCalls == 1 and clearValue == nil, "Backspace capture must clear with nil")
        dispatcher:Capture(function() end, nil, {
            Previous = "Saved",
            OnCancel = function(previous, reason)
                table.insert(cancelled, {Previous = previous, Reason = reason})
            end,
        })
        service.InputBegan:Fire(keyboard(Enum.KeyCode.Escape), false)
        assert(#cancelled == 1 and cancelled[1].Previous == "Saved" and cancelled[1].Reason == "Escape", "Escape must call OnCancel with previous presentation")
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                table.insert(cancelled, {Reason = reason})
            end,
        })
        runtime:RunTimers()
        assert(#cancelled == 2 and cancelled[2].Reason == "Timeout", "capture timeout must cancel through runtime Delay")
        dispatcher:Destroy()
    end)

    context.test("central drag and focus signals track global pointers and cleanup", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local signals = {Began = 0, Ended = 0, Moved = 0, Blurred = 0}
        dispatcher.Began:Connect(function()
            signals.Began += 1
        end)
        dispatcher.Ended:Connect(function()
            signals.Ended += 1
        end)
        dispatcher.Moved:Connect(function()
            signals.Moved += 1
        end)
        dispatcher.Blurred:Connect(function()
            signals.Blurred += 1
        end)
        local mouseMoves = {}
        local mouseEnds = {}
        local mouseStart = pointer(Enum.UserInputType.MouseButton1, {X = 0, Y = 0})
        local mouseToken = dispatcher:Drag("mouse", mouseStart, function(position, input, processed)
            table.insert(mouseMoves, {Position = position, Input = input, Processed = processed})
        end, function(position, input, cancelled)
            table.insert(mouseEnds, {Position = position, Input = input, Cancelled = cancelled})
        end)
        service.InputChanged:Fire(pointer(Enum.UserInputType.MouseMovement, {X = 8, Y = 4}), false)
        service.InputEnded:Fire(pointer(Enum.UserInputType.MouseButton1, {X = 12, Y = 9}), false)
        assert(#mouseMoves == 1 and mouseMoves[1].Position.X == 8 and mouseMoves[1].Position.Y == 4, "mouse drag must receive global movement position")
        assert(#mouseEnds == 1 and mouseEnds[1].Position.X == 12 and mouseEnds[1].Cancelled == false, "mouse drag must finish on global release")
        assert(mouseToken:Cancel() == false, "completed drag token must be inert")
        local touchMoves = 0
        local touchEnds = {}
        local touchStart, moveTouch = pointer(Enum.UserInputType.Touch, {X = 1, Y = 1})
        local touchToken = dispatcher:Drag("touch", touchStart, function(position)
            touchMoves += 1
            assert(position.X == 3, "touch move must use matching touch position")
        end, function(position, _, cancelled)
            table.insert(touchEnds, {Position = position, Cancelled = cancelled})
        end)
        local otherTouch = pointer(Enum.UserInputType.Touch, {X = 2, Y = 2})
        service.InputChanged:Fire(otherTouch, false)
        service.InputEnded:Fire(otherTouch, false)
        moveTouch({X = 3, Y = 3})
        service.InputChanged:Fire(touchStart, false)
        assert(touchMoves == 1 and #touchEnds == 0, "touch drag must ignore other touch identities")
        moveTouch({X = 4, Y = 4})
        service.InputEnded:Fire(touchStart, false)
        assert(#touchEnds == 1 and touchEnds[1].Position.X == 4 and touchEnds[1].Cancelled == false, "touch release must end the drag that received the start")
        assert(touchToken:Disconnect() == false, "completed touch token must be inert")
        local hold = dispatcher:Bind("H", function() end, {Mode = "Hold"})
        local toggle = dispatcher:Bind("T", function() end, {Mode = "Toggle"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.H), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        runtime:Flush()
        assert(hold:GetState() == true and toggle:GetState() == true, "hold and toggle must be active before blur")
        local cancelledCapture = 0
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                if reason == "Blurred" then
                    cancelledCapture += 1
                end
            end,
        })
        local cancelledDrag = 0
        dispatcher:Drag("blur", pointer(Enum.UserInputType.MouseButton1, {X = 4, Y = 4}), function() end, function(_, _, cancelled)
            if cancelled then
                cancelledDrag += 1
            end
        end)
        service.WindowFocusReleased:Fire()
        runtime:Flush()
        assert(hold:GetState() == false and cancelledCapture == 1 and cancelledDrag == 1, "focus loss must release holds and cancel capture and drag")
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        runtime:Flush()
        assert(toggle:GetState() == false, "focus loss must clear toggle transition state")
        assert(signals.Began > 0 and signals.Ended > 0 and signals.Moved > 0 and signals.Blurred == 1, "dispatcher signals must mirror central service events")
        dispatcher:Destroy()
    end)
end

end)()
__context.test("input suite runner", function() __suite_input(__require("Input"), __context) end)
local __suite_animation = (function()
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

end)()
__context.test("animation suite runner", function() __suite_animation(__require("Animation"), __context) end)
local __suite_config = (function()
return function(Config, context)
    local suffix = tostring(math.floor(os.clock() * 1000000))
    local folder = "ConfigContract_" .. suffix

    local function makeConfig(overrides)
        local options = {
            Folder = folder,
            Namespace = "contract",
            Profile = "default",
        }
        for key, value in pairs(overrides or {}) do
            options[key] = value
        end
        return Config.new(options)
    end

    local function count(items, target)
        local total = 0
        for _, value in ipairs(items) do
            if value == target then
                total = total + 1
            end
        end
        return total
    end

    context.test("saves v2 envelope and round trips metadata", function()
        local config = makeConfig()
        assert(next(config:GetMetadata()) == nil)
        assert(config:SetMetadata({Source = "contract", Enabled = false}) == true)
        local values = {Enabled = false, Zero = 0, Title = "saved"}
        local saved, path = config:Save(values, "roundtrip")
        assert(saved == true)
        assert(type(path) == "string")
        local envelope = config:Decode(readfile(path))
        assert(type(envelope) == "table")
        assert(envelope.SchemaVersion == 2)
        assert(envelope.Values.Enabled == false)
        assert(envelope.Values.Zero == 0)
        assert(envelope.Metadata.Source == "contract")
        assert(envelope.Metadata.Enabled == false)
        local loaded, loadedOk, loadedPath = config:Load("roundtrip")
        assert(loadedOk == true)
        assert(loadedPath == path)
        assert(loaded.Enabled == false)
        assert(loaded.Zero == 0)
        assert(config:GetMetadata().Source == "contract")
    end)

    context.test("rejects unsafe folders namespaces and profiles without normalization", function()
        local config = makeConfig()
        assert(config:Path("safe_name-1") ~= nil)
        assert(config:Path("bad/name") == nil)
        assert(type(config.LastError) == "string")
        assert(config.LastError:find("bad/name", 1, true) == nil)
        assert(config:Path("CON") == nil)
        assert(config:Path("LPT1") == nil)
        assert(config:Path(string.rep("a", 49)) == nil)
        assert(config:Path({}) == nil)
        assert(makeConfig({Profile = "bad/name"}):Path() == nil)
        assert(makeConfig({Namespace = "CON"}):Path("safe") == nil)
        assert(makeConfig({Folder = "/absolute"}):Path("safe") == nil)
        assert(makeConfig({Folder = folder .. "/../escape"}):Path("safe") == nil)
        assert(makeConfig({Folder = folder .. "/bad\0name"}):Path("safe") == nil)
        assert(makeConfig({Folder = folder .. "/nested", Namespace = "safe"}):Path("safe") ~= nil)
    end)

    context.test("encodes JSON values and permits scalar value pastes only in value context", function()
        local config = makeConfig()
        assert(config:Decode(config:Encode(false)) == false)
        assert(config:Decode(config:Encode(0)) == 0)
        assert(config:Decode(config:Encode("text")) == "text")
        local tableValue = config:Decode(config:Encode({Enabled = false, Zero = 0, Nested = {Name = "value"}}))
        assert(tableValue.Enabled == false)
        assert(tableValue.Zero == 0)
        assert(tableValue.Nested.Name == "value")
        setclipboard("false")
        assert(config:PasteValue() == false)
        setclipboard("0")
        assert(config:PasteValue() == 0)
        setclipboard("\"widget\"")
        assert(config:PasteValue() == "widget")
        setclipboard("false")
        local pasted, detail = config:PasteClipboard()
        assert(pasted == nil)
        assert(type(detail) == "string")
        assert(config:CopyClipboard({Enabled = false, Zero = 0}) == true)
        local copied = config:PasteClipboard()
        assert(copied.Enabled == false)
        assert(copied.Zero == 0)
    end)

    context.test("rejects cyclic deep and oversized data", function()
        local config = makeConfig()
        local cyclic = {}
        cyclic.Self = cyclic
        assert(config:Validate(cyclic) == false)
        assert(config:Save(cyclic, "cycle") == false)
        local deep = {}
        local cursor = deep
        for _ = 1, 40 do
            cursor.Next = {}
            cursor = cursor.Next
        end
        assert(config:Validate(deep) == false)
        assert(config:Validate({Text = string.rep("x", 262145)}) == false)
        local oversizedPath = config:Path("oversized")
        writefile(oversizedPath, string.rep("x", 262145))
        local _, loaded = config:Load("oversized")
        assert(loaded == false)
    end)

    context.test("migrates legacy and version one envelopes and rejects invalid versions", function()
        local config = makeConfig()
        writefile(config:Path("legacy"), config:Encode({Enabled = false, Zero = 0}))
        local legacy, legacyOk = config:Load("legacy")
        assert(legacyOk == true)
        assert(legacy.Enabled == false)
        assert(legacy.Zero == 0)
        assert(config.LastMigration == "legacy->2")
        assert(next(config:GetMetadata()) == nil)
        writefile(config:Path("legacycollision"), config:Encode({SchemaVersion = 2, Enabled = false}))
        local collision, collisionOk = config:Load("legacycollision")
        assert(collisionOk == true)
        assert(collision.SchemaVersion == 2)
        assert(collision.Enabled == false)
        assert(config.LastMigration == "legacy->2")
        writefile(config:Path("versionone"), config:Encode({SchemaVersion = 1, Values = {Title = "old", Zero = 0}}))
        local versionOne, versionOneOk = config:Load("versionone")
        assert(versionOneOk == true)
        assert(versionOne.Title == "old")
        assert(versionOne.Zero == 0)
        assert(config.LastMigration == "1->2")
        writefile(config:Path("future"), config:Encode({SchemaVersion = 3, Values = {}, Metadata = {}}))
        local _, futureOk = config:Load("future")
        assert(futureOk == false)
        assert(type(config.LastError) == "string")
        writefile(config:Path("corrupt"), "{")
        local _, corruptOk = config:Load("corrupt")
        assert(corruptOk == false)
    end)

    context.test("verifies writes, duplicates safely, lists deterministically and keeps deletion explicit", function()
        local config = makeConfig()
        local sourcePath = config:Path("source")
        writefile(sourcePath, "old")
        assert(config:Save({Source = "saved"}, "source") == true)
        local sourceEnvelope = config:Decode(readfile(sourcePath))
        assert(sourceEnvelope.SchemaVersion == 2)
        assert(config:Delete() == false)
        local source, sourceOk = config:Load("source")
        assert(sourceOk == true)
        assert(source.Source == "saved")
        assert(config:Duplicate("source", "copy") == true)
        local copied, copiedOk = config:Load("copy")
        assert(copiedOk == true)
        assert(copied.Source == "saved")
        assert(config:Reset() == true)
        local resetPersisted, resetOk = config:Load("source")
        assert(resetOk == true)
        assert(resetPersisted.Source == "saved")
        assert(config:Save({}, "beta") == true)
        assert(config:Save({}, "alpha") == true)
        writefile(config.Folder .. "/CON.json", config:Encode({}))
        local profiles = config:List()
        for index = 2, #profiles do
            assert(profiles[index - 1] <= profiles[index])
        end
        assert(count(profiles, "alpha") == 1)
        assert(count(profiles, "beta") == 1)
        assert(count(profiles, "CON") == 0)
        assert(config:SetAutoload("source") == true)
        assert(config:GetAutoload() == "source")
        writefile(config.AutoloadFile, "source\n")
        assert(config:GetAutoload() == nil)
        assert(config:SetAutoload("source") == true)
        assert(config:ClearAutoload() == true)
        assert(config:GetAutoload() == nil)
        assert(config:Delete("copy") == true)
        local _, deleted = config:Load("copy")
        assert(deleted == false)
    end)
end

end)()
__context.test("config suite runner", function() __suite_config(__require("Config"), __context) end)
local __suite_ui = (function()
return function(Poncho, context)
    local serial = 0

    local function trace(detail)
        if debug and type(debug.traceback) == "function" then
            return debug.traceback(tostring(detail), 2)
        end
        return tostring(detail)
    end

    local function guiParent()
        if type(gethui) == "function" then
            local ok, parent = pcall(gethui)
            if ok and parent then
                return parent
            end
        end
        return game:GetService("CoreGui")
    end

    local function rootCount(name)
        local count = 0
        for _, child in ipairs(guiParent():GetChildren()) do
            if child.Name == name then
                count += 1
            end
        end
        return count
    end

    local function runToken()
        local environment = _G
        if type(getgenv) == "function" then
            local ok, value = pcall(getgenv)
            if ok and type(value) == "table" then
                environment = value
            end
        end
        local value = tostring(environment.__PONCHO_TEST_RUN or "local")
        value = value:gsub("[^%w_-]", "_")
        return value:sub(1, 24)
    end

    local function makeUi(label, extra)
        serial += 1
        local namespace = string.format("ui_%s_%02d", runToken(), serial)
        local options = {}
        for key, value in pairs(extra or {}) do
            options[key] = value
        end
        options.Name = "PonchoContract_" .. namespace
        options.ConfigFolder = "PonchoContract"
        options.ConfigNamespace = namespace
        options.Profile = "default"
        options.AutoLoad = false
        options.AutoSave = false
        options.Intro = false
        local rootsBefore = rootCount(options.Name)
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        return ui, options.Name, rootsBefore
    end

    local function withUi(label, callback, extra)
        local ui, name, before = makeUi(label, extra)
        assert(rootCount(name) == before + 1, "library did not create exactly one owned root for " .. label)

        local ok, detail = xpcall(function()
            callback(ui)
        end, trace)
        local unloaded, unloadDetail = xpcall(function()
            ui:Unload()
            assert(rootCount(name) == before, "owned root count did not return to baseline for " .. label)
        end, trace)

        if not unloaded then
            error(unloadDetail, 0)
        end
        if not ok then
            error(detail, 0)
        end
    end

    local function keyboard(key)
        return {
            UserInputType = Enum.UserInputType.Keyboard,
            KeyCode = key,
            Position = Vector2.new(0, 0),
        }
    end

    local function assertNear(actual, expected, label)
        assert(math.abs(actual - expected) < 2, string.format("%s expected %.3f, got %.3f", label, expected, actual))
    end

    local function resizeDelta(size, minimum, maximum)
        local grow = math.floor(maximum - size - 4)
        if grow >= 4 then
            return math.min(16, grow)
        end
        local shrink = math.floor(size - minimum - 4)
        assert(shrink >= 4, "viewport is too constrained for resize verification")
        return -math.min(16, shrink)
    end

    context.test("builder API exposes state and restores ownership baselines", function()
        withUi("builder", function(ui)
            local baseline = ui:Snapshot()
            local ownerBaseline = ui.Owner:Count()
            local window = ui:CreateWindow({
                Title = "Builder contract",
                Size = UDim2.fromOffset(440, 360),
            })
            local tab = window:Tab({Name = "Main"})
            local section = tab:Section({Name = "Controls", Columns = 2})
            local changed = false
            local toggle = section:Toggle({Name = "Builder toggle", Flag = "builder_toggle", Default = false})
            local slider = section:Slider({Name = "Builder slider", Flag = "builder_slider", Min = 0, Max = 10, Default = 2})
            local dropdown = section:Dropdown({Name = "Builder dropdown", Flag = "builder_dropdown", Options = {"Alpha", "Beta"}, Default = "Alpha"})
            local color = section:ColorPicker({Name = "Builder color", Flag = "builder_color", Default = "#102030"})
            local keybind = section:Keybind({Name = "Builder keybind", Flag = "builder_keybind", Default = Enum.KeyCode.J})
            local input = section:Input({Name = "Builder input", Flag = "builder_input", Default = "idle"})
            local activations = 0
            local button = section:Button({Name = "Builder button", Callback = function()
                activations += 1
            end})
            local label = section:Label({Name = "Builder label", Text = "ready"})
            local subtab = tab:SubTab({Name = "Advanced"})
            local sublabel = subtab:Section({Name = "Details"}):Label({Name = "Builder sublabel", Text = "present"})

            toggle:OnChanged(function(value)
                changed = value
            end)
            toggle:Set(true)
            slider:Set(7)
            dropdown:Set("Beta")
            color:Set("#336699")
            keybind:SetKeybind(Enum.KeyCode.K)
            input:Set("updated")
            label:Set("updated label")
            assert(button:Activate() == true, "button handle did not activate")

            assert(window.ActiveTab == tab and tab.Page.Visible, "first tab was not selected")
            assert(toggle:Get() == true and changed == true, "toggle Set/Get/OnChanged contract failed")
            assert(slider:Get() == 7, "slider Set/Get contract failed")
            assert(dropdown:Get() == "Beta", "dropdown Set/Get contract failed")
            assert(color:GetColor() == Color3.fromRGB(51, 102, 153), "color picker Set/Get contract failed")
            assert(keybind:Get() == "K", "keybind Set/Get contract failed")
            assert(input:Get() == "updated", "input Set/Get contract failed")
            assert(label:Get() == "updated label" and sublabel:Get() == "present", "label builder contract failed")
            assert(activations == 1, "button callback did not run")
            assert(ui.FlagWidgets.builder_toggle == toggle, "toggle flag was not registered")
            assert(#ui:Search("builder slider") == 1, "builder-created widget was not searchable")

            local built = ui:Snapshot()
            assert(built.Windows == baseline.Windows + 1, "window count did not reflect builder output")
            assert(built.Widgets == baseline.Widgets + 9, "widget count did not reflect builder output")
            assert(built.Flags.builder_toggle == true and built.Flags.builder_slider == 7, "flag snapshot did not reflect widget state")

            window:Destroy()
            local restored = ui:Snapshot()
            assert(restored.Windows == baseline.Windows, "destroyed window remained registered")
            assert(restored.Widgets == baseline.Widgets, "destroyed widgets remained registered")
            assert(restored.Bindings == baseline.Bindings, "destroyed keybind remained registered")
            assert(restored.Runtime.Jobs == baseline.Runtime.Jobs, "destroyed builder resources left runtime work")
            assert(ui.Owner:Count() == ownerBaseline, "library ownership count did not return to baseline")
            assert(next(ui.FlagWidgets) == nil and next(ui.Loaded) == nil, "destroyed flags remained registered")
        end)
    end)

    context.test("invalid ApplyConfig is atomic and preserves live values", function()
        withUi("invalid_config", function(ui)
            local window = ui:CreateWindow({Title = "Atomic config", Size = UDim2.fromOffset(360, 260)})
            local section = window:Tab({Name = "Main"}):Section({Name = "Values"})
            local toggle = section:Toggle({Name = "Enabled", Flag = "atomic_toggle", Default = true})
            local slider = section:Slider({Name = "Amount", Flag = "atomic_amount", Min = 0, Max = 20, Default = 7})
            local dropdown = section:Dropdown({Name = "Mode", Flag = "atomic_mode", Options = {"Alpha", "Beta"}, Default = "Beta"})
            local before = ui:Snapshot().Flags

            local ok, detail = ui:ApplyConfig({
                atomic_toggle = false,
                atomic_amount = 11,
                atomic_mode = "Not an option",
            })
            assert(ok == false and type(detail) == "string", "invalid dropdown config was accepted")
            assert(toggle:Get() == true, "failed config changed a prior toggle")
            assert(slider:Get() == 7, "failed config changed a prior slider")
            assert(dropdown:Get() == "Beta", "failed config changed the invalid dropdown")
            local after = ui:Snapshot().Flags
            assert(after.atomic_toggle == before.atomic_toggle, "failed config changed saved toggle state")
            assert(after.atomic_amount == before.atomic_amount, "failed config changed saved slider state")
            assert(after.atomic_mode == before.atomic_mode, "failed config changed saved dropdown state")

            local notTable = ui:ApplyConfig("not a table")
            assert(notTable == false, "non-table config was accepted")
            assert(toggle:Get() == true and slider:Get() == 7 and dropdown:Get() == "Beta", "non-table config changed live state")
        end)
    end)

    context.test("dropdown opens filters rows and closes through its handle", function()
        withUi("dropdown", function(ui)
            local window = ui:CreateWindow({Title = "Dropdown contract", Size = UDim2.fromOffset(360, 260)})
            local dropdown = window:Tab({Name = "Main"}):Section({Name = "Choices"}):Dropdown({
                Name = "Searchable choice",
                Options = {"Alpha", "Bravo", "Gamma"},
                Default = "Alpha",
                Search = true,
            })
            task.wait()

            local record = dropdown:Open()
            assert(record ~= nil and record.Opened == true, "dropdown did not open")
            assert(ui.Popup.Active == record and dropdown.Popup == record.Root, "dropdown did not become active popup")
            local search = record.Content:FindFirstChild("Search")
            local list = record.Content:FindFirstChild("Options")
            assert(search and list, "searchable dropdown did not build filter controls")
            search.Text = "br"
            task.wait()

            local visible = {}
            for _, child in ipairs(list:GetChildren()) do
                if child:IsA("GuiButton") and child.Visible then
                    visible[#visible + 1] = child.Text
                end
            end
            assert(#visible == 1 and visible[1]:find("Bravo", 1, true) ~= nil, "dropdown filter did not hide non-matching options")

            dropdown:Close()
            assert(record.Opened == false and ui.Popup.Active == nil, "dropdown close did not clear active popup state")
            record:Close(true)
            assert(record.Destroyed == true and dropdown.Popup == nil and #ui.Popups == 0, "dropdown close did not release its popup")
        end)
    end)

    context.test("keybind activates releases and captures a replacement binding", function()
        withUi("keybind", function(ui)
            local window = ui:CreateWindow({Title = "Keybind contract", Size = UDim2.fromOffset(360, 240)})
            local states = {}
            local bind = window:Tab({Name = "Main"}):Section({Name = "Input"}):Keybind({
                Name = "Hold action",
                Default = Enum.KeyCode.H,
                Mode = "Hold",
                Callback = function(active)
                    states[#states + 1] = active
                end,
            })

            local hold = keyboard(Enum.KeyCode.H)
            ui.Input:_Handle(hold, false, true)
            ui.Input:_Handle(hold, true, false)
            task.wait()
            assert(states[1] == true and states[2] == false, "hold keybind did not publish activation and processed release")
            assert(bind.Active == false and bind:GetMode() == "Hold", "hold keybind remained active after release")

            bind:Capture()
            assert(bind.Capturing == true and ui.Input.Capturing ~= nil, "keybind did not enter capture mode")
            ui.Input:_Handle(keyboard(Enum.KeyCode.Escape), false, true)
            assert(bind.Capturing == false and bind:Get() == "H", "Escape capture cancel changed the binding")

            bind:Capture()
            local replacement = keyboard(Enum.KeyCode.K)
            ui.Input:_Handle(replacement, false, true)
            ui.Input:_Handle(replacement, false, false)
            assert(bind.Capturing == false and bind:Get() == "K", "keybind capture did not install the replacement binding")
            assert(bind:GetBinding() == Enum.KeyCode.K, "keybind capture did not expose the parsed binding")
        end)
    end)

    context.test("resize harness preserves the top-left corner across scales", function()
        withUi("resize", function(ui)
            task.wait()
            for _, requestedScale in ipairs({0.75, 1, 1.25}) do
                ui:SetStyle({Scale = requestedScale})
                local window = ui:CreateWindow({
                    Title = "Resize " .. tostring(requestedScale),
                    Position = UDim2.fromOffset(260, 190),
                    Size = UDim2.fromOffset(240, 180),
                    MinimumSize = Vector2.new(160, 120),
                })
                window:Refresh()
                local scale = window.Scale.Scale
                local viewport = ui.Layer.AbsoluteSize
                assert(scale > 0 and viewport.X > 0 and viewport.Y > 0, "resize test did not receive a layout viewport")

                local startPosition = window.Root.Position
                local startSize = Vector2.new(window.Root.Size.X.Offset, window.Root.Size.Y.Offset)
                local maxWidth = math.max(window.MinimumSize.X, (viewport.X - 16) / scale)
                local maxHeight = math.max(window.MinimumSize.Y, (viewport.Y - 16) / scale)
                local logicalX = resizeDelta(startSize.X, window.MinimumSize.X, maxWidth)
                local logicalY = resizeDelta(startSize.Y, window.MinimumSize.Y, maxHeight)
                local pointer = Vector2.new(320, 220)
                local fakeInput = {
                    UserInputType = Enum.UserInputType.MouseButton1,
                    KeyCode = nil,
                    Position = pointer,
                }

                window:BeginResize(fakeInput)
                window:ResizeTo(pointer + Vector2.new(logicalX * scale, logicalY * scale))
                assertNear(window.Root.Position.X.Offset, startPosition.X.Offset, "resize changed top-left X at scale " .. tostring(requestedScale))
                assertNear(window.Root.Position.Y.Offset, startPosition.Y.Offset, "resize changed top-left Y at scale " .. tostring(requestedScale))
                assertNear(window.LogicalSize.X, startSize.X + logicalX, "resize width did not convert pointer scale " .. tostring(requestedScale))
                assertNear(window.LogicalSize.Y, startSize.Y + logicalY, "resize height did not convert pointer scale " .. tostring(requestedScale))
                ui.Input:CancelDrag(window)
                window:Destroy()
            end
        end)
    end)

    context.test("rapid hide show preserves selected tab and window visibility", function()
        withUi("rapid_visibility", function(ui)
            local window = ui:CreateWindow({Title = "Rapid visibility", Size = UDim2.fromOffset(360, 260)})
            local first = window:Tab({Name = "First"})
            first:Section({Name = "First section"}):Label({Name = "First label", Text = "first"})
            local second = window:Tab({Name = "Second"})
            second:Section({Name = "Second section"}):Label({Name = "Second label", Text = "second"})
            second:Select(true)

            for _ = 1, 5 do
                window:SetVisible(false)
                window:SetVisible(true)
            end
            ui.Runtime:Step(1)

            assert(window.Visible == true and window.Root.Visible == true, "rapid show left the window hidden")
            assert(window.ActiveTab == second and second.Page.Visible, "rapid show lost selected tab state")
            assert(first.Page.Visible == false, "rapid show exposed an inactive tab")
        end)
    end)

    context.test("notifications use contract colors and enforce normal cap with priority bypass", function()
        withUi("notifications", function(ui)
            local info = ui:Notify({Type = "Info", Text = "style contract", Duration = 2})
            assert(info ~= nil and info.Root.BackgroundColor3 == ui.Theme:Get("Black"), "notification card did not use black surface")
            assert(info.Progress.BackgroundColor3 == ui.Theme:Get("White"), "notification duration rail did not use white")
            assert(info.Root:FindFirstChild("DurationTrack") ~= nil, "notification duration rail was not created")

            for index = 1, ui.Toast.Limit + 1 do
                ui:Notify({Type = "Success", Text = "normal " .. tostring(index), Duration = 0})
            end
            local priority = ui:Notify({Type = "Warning", Text = "priority", Duration = 0, Priority = true})
            local normal, foundPriority = 0, false
            for _, entry in ipairs(ui.Toast.Entries) do
                if entry.Priority then
                    foundPriority = foundPriority or entry == priority
                else
                    normal += 1
                end
            end
            assert(normal == ui.Toast.Limit, "normal notification cap was not enforced")
            assert(foundPriority and #ui.Toast.Entries == ui.Toast.Limit + 1, "priority notification did not bypass normal cap")
        end, {DisableAnimations = true})
    end)

    context.test("destroyed widgets unregister flags and permit replacement", function()
        withUi("flags", function(ui)
            local window = ui:CreateWindow({Title = "Flag contract", Size = UDim2.fromOffset(340, 240)})
            local section = window:Tab({Name = "Main"}):Section({Name = "Flags"})
            local flag = "reusable_flag"
            local first = section:Toggle({Name = "First flag", Flag = flag, Default = false})
            assert(ui.FlagWidgets[flag] == first and ui:Snapshot().Flags[flag] == false, "flag was not registered")

            first:Destroy()
            assert(ui.FlagWidgets[flag] == nil and ui.Loaded[flag] == nil, "destroyed flag remained registered")
            assert(#ui:Search("first flag") == 0, "destroyed widget remained searchable")

            local replacement = section:Toggle({Name = "Replacement flag", Flag = flag, Default = true})
            assert(ui.FlagWidgets[flag] == replacement and replacement:Get() == true, "released flag could not be reused")
            section:Destroy()
            assert(ui.FlagWidgets[flag] == nil and ui.Loaded[flag] == nil, "section destruction did not unregister descendant flag")
        end)
    end)

    context.test("settings callbacks update style and wire the menu key", function()
        withUi("settings", function(ui)
            local window = ui:CreateWindow({Title = "Settings contract", Size = UDim2.fromOffset(440, 520)})
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            assert(controls.Preset and controls.Density and controls.Scale and controls.ReducedMotion and controls.MenuKey, "settings builder did not expose controls")

            controls.Preset:Set("Sky")
            controls.Density:Set("Compact")
            controls.Radius:Set(6)
            controls.Scale:Set(1.15)
            controls.ReducedMotion:Set(true)
            assert(ui.Theme.Preset == "Sky", "palette callback did not update theme")
            assert(ui.Style.Density == "Compact" and ui.Style.CornerRadius == 6, "appearance callbacks did not update style")
            assertNear(ui.Style.Scale, 1.15, "scale callback")
            assert(ui.Flags.DisableAnimations == true, "reduced-motion callback did not update library state")

            local bindings = #ui.Input.Binds
            controls.MenuKey:SetKeybind(Enum.KeyCode.F8)
            assert(ui.Input:Label(ui.ToggleKey) == "F8", "menu key control did not call SetToggleKey")
            assert(#ui.Input.Binds == bindings, "menu key rebinding leaked an input record")
            ui.Input:_Handle(keyboard(Enum.KeyCode.F8), false, true)
            ui.Input:_Handle(keyboard(Enum.KeyCode.F8), false, false)
            task.wait()
            assert(ui.Visible == false, "configured menu key did not toggle library visibility")
            ui:SetVisible(true)
        end)
    end)
end

end)()
__context.test("ui suite runner", function() __suite_ui(__require("Core"), __context) end)
local __suite_interaction = (function()
return function(Poncho, context)
    local serial = 0
    local function withUI(callback)
        serial += 1
        local ui = Poncho.new({Name = "Poncho Interaction Contract", ConfigFolder = "PonchoContract", ConfigNamespace = "interaction" .. serial, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow({Title = "Contract", Size = UDim2.fromOffset(440, 600)})
        local tab = window:Tab({Name = "Controls"})
        local section = tab:Section({Name = "Contract"})
        local ok, detail = xpcall(function() callback(ui, window, tab, section) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end
    context.test("failed constructors do not retain widgets roots or bindings", function()
        withUI(function(ui, _, _, section)
            local widgets, bindings = #ui.Widgets, #ui.Input.Binds
            local children = #section.Columns[1]:GetChildren()
            assert(not pcall(function() section:Slider({Name = "Invalid", Step = 0}) end))
            assert(#ui.Widgets == widgets, "failed constructor retained widget")
            assert(#ui.Input.Binds == bindings, "failed constructor retained input")
            assert(#section.Columns[1]:GetChildren() == children, "failed constructor retained row")
        end)
    end)
    context.test("unbound keybinds preserve their mode and restore empty sentinels", function()
        withUI(function(ui, _, _, section)
            local bind = section:Keybind({Name = "Empty", Flag = "empty_binding", Default = Enum.KeyCode.H, Mode = "Hold"})
            assert(bind:GetBinding() == Enum.KeyCode.H and bind:GetMode() == "Hold", "bound setup did not retain its requested mode")
            local disabled = {Key = "None", Modifiers = {}, Mode = "Disabled"}
            assert(bind:Set(disabled, true) == true, "empty serialized binding did not restore")
            assert(bind:Get() == "None" and bind:GetBinding() == nil and bind:GetMode() == "Disabled", "empty serialized binding restored incorrect state")
            local serialized = bind:Serialize()
            assert(serialized.Key == "None" and #serialized.Modifiers == 0 and serialized.Mode == "Disabled", "empty keybind serialization lost its mode")
            assert(ui:ApplyConfig({empty_binding = {Key = "None", Modifiers = {}, Mode = "Always"}}) == true, "empty keybind config did not restore")
            assert(bind:GetBinding() == nil and bind:GetMode() == "Always", "empty keybind config lost its mode")
        end)
    end)
    context.test("disabling a held widget releases its state", function()
        withUI(function(ui, _, _, section)
            local toggle = section:Toggle({Name = "Held", Keybind = Enum.KeyCode.G, Mode = "Hold"})
            local input = {UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.G}
            ui.Input:_Handle(input, false, true)
            task.wait()
            assert(toggle:Get() == true)
            toggle:SetEnabled(false)
            task.wait()
            assert(toggle:Get() == false, "held state stuck after disable")
            ui.Input:_Handle(input, true, false)
        end)
    end)
    context.test("resize keeps the opposite corner fixed at the viewport boundary", function()
        withUI(function(ui, window)
            task.wait()
            window.Root.Position = UDim2.fromOffset(40, 40)
            local start = window.Root.AbsolutePosition
            window:BeginResize({UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(200, 200, 0)})
            window:ResizeTo(Vector2.new(10000, 10000))
            task.wait()
            assert((window.Root.AbsolutePosition - start).Magnitude < 2, "resize moved the top-left corner")
            ui.Input:CancelDrag(window)
        end)
    end)
    context.test("validation failures reject config instead of throwing or partially applying", function()
        withUI(function(ui, _, _, section)
            local slider = section:Slider({Name = "Amount", Flag = "amount", Default = 20})
            local text = section:Input({Name = "Text", Flag = "text", Default = "old", Validate = function(value)
                assert(value ~= "bad", "intentional validation rejection")
                return true
            end})
            local completed, applied = pcall(function() return ui:ApplyConfig({amount = 80, text = "bad"}) end)
            assert(completed and applied == false, "config validation escaped the API boundary")
            assert(slider:Get() == 20 and text:Get() == "old")
        end)
    end)
    context.test("capture cancellation restores shared timer counts", function()
        withUI(function(ui, _, _, section)
            local bind = section:Keybind({Name = "Capture", Default = Enum.KeyCode.H})
            local before = ui.Runtime:Snapshot().Jobs
            bind:Capture():Cancel()
            assert(ui.Runtime:Snapshot().Jobs == before, "capture retained a shared timer")
        end)
    end)
    context.test("popups follow master scale and stay inside the viewport", function()
        withUI(function(ui, _, _, section)
            ui:SetStyle({Scale = 1.25})
            local dropdown = section:Dropdown({Name = "Scale", Options = {"One", "Two"}, Default = "One"})
            task.wait()
            local record = dropdown:Open()
            task.wait()
            local scale = record.Root:FindFirstChildOfClass("UIScale")
            assert(scale and math.abs(scale.Scale - 1.25) < 0.01, "popup ignored the master scale")
            local origin, size, viewport = record.Root.AbsolutePosition, record.Root.AbsoluteSize, ui.Layer.AbsoluteSize
            assert(origin.X >= 0 and origin.Y >= 0 and origin.X + size.X <= viewport.X + 1 and origin.Y + size.Y <= viewport.Y + 1)
        end)
    end)
    context.test("notifications follow master scale", function()
        withUI(function(ui)
            ui:SetStyle({Scale = 1.25})
            local entry = ui:Notify({Text = "Scaled notification", Duration = 0})
            local scale = entry.Root:FindFirstChildOfClass("UIScale")
            assert(scale and math.abs(scale.Scale - 1.25) < 0.01, "notification ignored the master scale")
        end)
    end)
    context.test("clearing autoload survives later saves in the same session", function()
        withUI(function(ui, window)
            assert(ui:SaveConfig("autoload_contract"))
            ui:CreateSettings(window:Tab({Name = "Settings"}))
            local control = ui:Search("Disable autoload")[1]
            assert(control and control:Activate())
            assert(ui:SaveConfig("autoload_contract"))
            assert(ui.Config:GetAutoload() == nil, "save silently re-enabled autoload")
        end)
    end)
    context.test("selected menu key preset and tab survive complete library reload", function()
        withUI(function(ui, window)
            ui:SetToggleKey(Enum.KeyCode.F8)
            ui.Theme:SetPreset("Warm", true)
            window:Tab({Name = "Restored tab"}):Select(true)
            assert(ui:SaveConfig("restoration"))
            local namespace = ui.Config.Folder:match("([^/]+)$")
            ui:Unload()
            local nextUi = Poncho.new({Name = "Poncho Restoration Contract", ConfigFolder = "PonchoContract", ConfigNamespace = namespace, AutoLoad = true, AutoSave = false, Intro = false})
            local nextWindow = nextUi:CreateWindow({Title = "Contract"})
            nextWindow:Tab({Name = "Controls"})
            nextWindow:Tab({Name = "Restored tab"})
            local key, preset, tab = nextUi.Input:Label(nextUi.ToggleKey), nextUi.Theme.Preset, nextWindow.ActiveTab.Name
            nextUi:Unload()
            assert(key == "F8", "saved visibility key was replaced by the constructor default")
            assert(preset == "Warm", "saved palette name did not restore")
            assert(tab == "Restored tab", "saved tab did not restore")
        end)
    end)
    context.test("hold callbacks release on rebinding and widget destruction", function()
        withUI(function(ui, _, _, section)
            local active = false
            local bind = section:Keybind({Name = "Lifetime hold", Default = Enum.KeyCode.G, Mode = "Hold", Callback = function(value) active = value end})
            local function key(code, began) ui.Input:_Handle({UserInputType = Enum.UserInputType.Keyboard, KeyCode = code}, false, began); task.wait() end
            key(Enum.KeyCode.G, true)
            assert(active)
            bind:SetKeybind(Enum.KeyCode.H)
            assert(not active, "rebind left the previous hold active")
            key(Enum.KeyCode.G, false)
            key(Enum.KeyCode.H, true)
            assert(active)
            bind:Destroy()
            assert(not active, "destroy left the hold callback active")
            key(Enum.KeyCode.H, false)
        end)
    end)
    context.test("silent binding edits release held toggles without notifications", function()
        withUI(function(ui, _, _, section)
            local callbacks, changes = {}, 0
            local toggle = section:Toggle({Name = "Silent hold", Keybind = Enum.KeyCode.G, Mode = "Hold", Callback = function(value)
                callbacks[#callbacks + 1] = value
            end})
            toggle:OnChanged(function()
                changes += 1
            end)
            local function key(code, began)
                ui.Input:_Handle({UserInputType = Enum.UserInputType.Keyboard, KeyCode = code}, false, began)
                task.wait()
            end
            key(Enum.KeyCode.G, true)
            assert(toggle:Get() == true and #callbacks == 1 and callbacks[1] == true and changes == 1, "hold did not activate before its silent edit")
            assert(toggle:SetKeybind(Enum.KeyCode.H, true) == true, "silent rebind failed")
            task.wait()
            assert(toggle:Get() == false and #callbacks == 1 and changes == 1, "silent rebind emitted its forced release")
            key(Enum.KeyCode.H, true)
            assert(toggle:Get() == true and #callbacks == 2 and changes == 2, "rebound hold did not reactivate")
            assert(toggle:SetMode("Toggle", true) == true, "silent mode edit failed")
            task.wait()
            assert(toggle:Get() == false and #callbacks == 2 and changes == 2, "silent mode edit emitted its forced release")
        end)
    end)

    context.test("silent keybind edits release active holds without activation callbacks", function()
        withUI(function(ui, _, _, section)
            local activations = {}
            local bind = section:Keybind({Name = "Silent keybind", Default = Enum.KeyCode.G, Mode = "Hold", Callback = function(value)
                activations[#activations + 1] = value
            end})
            local function key(code, began)
                ui.Input:_Handle({UserInputType = Enum.UserInputType.Keyboard, KeyCode = code}, false, began)
                task.wait()
            end
            key(Enum.KeyCode.G, true)
            assert(bind.Active and #activations == 1 and activations[1] == true, "keybind hold did not activate before its silent edit")
            assert(bind:SetKeybind(Enum.KeyCode.H, true) == true, "silent keybind rebind failed")
            task.wait()
            assert(not bind.Active and #activations == 1, "silent keybind rebind emitted its forced release")
            key(Enum.KeyCode.H, true)
            assert(bind.Active and #activations == 2 and activations[2] == true, "rebound keybind hold did not reactivate")
            assert(bind:SetMode("Toggle", true) == true, "silent keybind mode edit failed")
            task.wait()
            assert(not bind.Active and #activations == 2, "silent keybind mode edit emitted its forced release")
        end)
    end)

    context.test("silent toggle binding envelopes release held state without notifications", function()
        withUI(function(ui, _, _, section)
            local callbacks, changes = {}, 0
            local toggle = section:Toggle({Name = "Silent envelope", Keybind = Enum.KeyCode.G, Mode = "Hold", Callback = function(value)
                callbacks[#callbacks + 1] = value
            end})
            toggle:OnChanged(function()
                changes += 1
            end)
            ui.Input:_Handle({UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.G}, false, true)
            task.wait()
            assert(toggle:Get() == true and #callbacks == 1 and changes == 1, "hold did not activate before its silent envelope")
            assert(toggle:Set({Value = false, Binding = {Key = "H", Modifiers = {}, Mode = "Hold"}}, true) == true, "silent toggle envelope failed")
            task.wait()
            assert(toggle:Get() == false and toggle:GetBinding() == Enum.KeyCode.H and #callbacks == 1 and changes == 1, "silent toggle envelope emitted its forced release")
        end)
    end)

    context.test("destroyed subtrees restore widget flags theme and binding counts", function()
        withUI(function(ui, window)
            local count = ui:Snapshot()
            local tab = window:Tab({Name = "Transient"})
            local section = tab:Section({Name = "Transient"})
            section:Toggle({Name = "Flag", Flag = "transient", Keybind = Enum.KeyCode.F8})
            local color = section:ColorPicker({Name = "Color"})
            color:Open()
            tab:Destroy()
            task.wait()
            local after = ui:Snapshot()
            assert(after.Widgets == count.Widgets)
            assert(after.Bindings == count.Bindings)
            assert(after.ThemeBindings == count.ThemeBindings)
            assert(after.Flags.transient == nil)
            assert(after.Popups == 0)
        end)
    end)
end

end)()
__context.test("interaction suite runner", function() __suite_interaction(__require("Core"), __context) end)
local __suite_review = (function()
return function(Poncho, context)
    local serial = 0
    local function withUI(callback)
        serial += 1
        local ui = Poncho.new({Name = "Poncho Review Contract", ConfigFolder = "PonchoContract", ConfigNamespace = "review_" .. serial, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true})
        local window = ui:CreateWindow({Title = "Review"})
        local section = window:Tab({Name = "Contract"}):Section({Name = "Review"})
        local ok, detail = xpcall(function() callback(ui, section) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function custom(context, options)
        local root = Instance.new("Frame")
        root.Name = options.Name or "Custom"
        root.Size = UDim2.fromOffset(100, 28)
        root.Parent = context.Container
        local widget = {Root = root, Flag = options.Flag, NoConfig = true, Name = options.Name}
        function widget:Refresh() end
        function widget:Destroy() root:Destroy() end
        return widget
    end

    context.test("review saves preserve a separately selected startup profile", function()
        withUI(function(ui)
            assert(ui:SaveConfig("A"))
            assert(ui.Config:Duplicate("A", "B"))
            assert(ui:SetAutoload("B"))
            assert(ui:SaveConfig())
            assert(ui.Config.Profile == "A" and ui.Config:GetAutoload() == "B")
            ui.AutoSave = true
            ui:_QueueSave()
            ui.Runtime:Step(0.5)
            assert(ui.Config:GetAutoload() == "B", "autosave replaced the startup profile")
        end)
    end)

    context.test("review deleted startup profiles are repaired by the next save", function()
        withUI(function(ui)
            assert(ui:SaveConfig("A"))
            assert(ui.Config:Duplicate("A", "B"))
            assert(ui:SetAutoload("B"))
            assert(ui.Config:Delete("B"))
            assert(ui:SaveConfig())
            assert(ui.Config:GetAutoload() == "A", "save preserved a dangling startup marker")
            local _, loaded = ui.Config:Load(ui.Config:GetAutoload())
            assert(loaded)
        end)
    end)

    context.test("review required marker failure is returned as a partial save failure", function()
        withUI(function(ui)
            local original = ui.Config.SetAutoload
            ui.Config.SetAutoload = function() return false, "intentional marker denial" end
            local returned, saved, detail = pcall(ui.SaveConfig, ui, "A")
            ui.Config.SetAutoload = original
            assert(returned and saved == false and type(detail) == "string" and detail:find("autoload", 1, true))
            assert(ui.Config:IsFile(ui.Config:Path("A")), "successful profile write was not retained")
        end)
    end)

    context.test("review failed factories clean roots created outside section columns", function()
        withUI(function(ui, section)
            local sentinel = Instance.new("Frame")
            sentinel.Parent = ui.Layer
            local orphan
            ui:RegisterWidget("Outside", function(builder)
                orphan = Instance.new("Frame")
                orphan.Parent = builder.Library.Layer
                return {Root = orphan}
            end)
            assert(not pcall(function() section:Widget("Outside") end))
            assert(orphan.Parent == nil and sentinel.Parent == ui.Layer)
            assert(#ui.Widgets == 0 and #section.Widgets == 0)
        end)
    end)

    context.test("review malformed factory returns roll back roots and resources", function()
        withUI(function(ui, section)
            local roots, scopes, released = #section.Columns[1]:GetChildren(), section.Scope:Count(), 0
            ui.RegisteredWidgets.Broken = function(builder)
                local root = Instance.new("Frame")
                root.Parent = builder.Container
                builder.Section.Scope:Give(function() released += 1 end)
                return nil
            end
            assert(not pcall(function() section:Widget("Broken") end))
            assert(#section.Columns[1]:GetChildren() == roots and section.Scope:Count() == scopes and released == 1)
        end)
    end)

    context.test("review failed custom reflow preserves indexes values and layout readiness", function()
        withUI(function(ui, section)
            ui.Loaded.reusable = 17
            local widgets, scopes = #ui.Widgets, section.Scope:Count()
            ui.RegisteredWidgets.Broken = function(builder, options)
                local widget = custom(builder, options)
                function widget:Refresh() error("intentional custom refresh rejection") end
                return widget
            end
            assert(not pcall(function() section:Widget("Broken", {Name = "Broken", Flag = "reusable"}) end))
            assert(#ui.Widgets == widgets and #section.Widgets == 0 and section.Scope:Count() == scopes)
            assert(ui.FlagWidgets.reusable == nil and ui.Loaded.reusable == 17 and not section.Reflowing)
            ui.RegisteredWidgets.Custom = custom
            local widget = section:Widget("Custom", {Name = "Replacement", Flag = "reusable"})
            assert(ui.FlagWidgets.reusable == widget)
        end)
    end)

    context.test("review conventional custom widgets unregister on individual and section teardown", function()
        withUI(function(ui, section)
            ui.RegisteredWidgets.Custom = custom
            local widget = section:Widget("Custom", {Name = "Individual", Flag = "custom"})
            widget:Destroy()
            widget:Destroy()
            assert(ui.FlagWidgets.custom == nil and #ui.Widgets == 0 and #section.Widgets == 0)
            section:Widget("Custom", {Name = "Section", Flag = "custom"})
            section:Destroy()
            assert(ui.FlagWidgets.custom == nil and #ui.Widgets == 0)
        end)
    end)

    context.test("review popup close callback errors do not abort replacement", function()
        withUI(function(ui, section)
            local before = #ui.Errors
            ui.Popup:Open(section, nil, Vector2.new(180, 100), function() end, {OnClose = function() error("intentional close rejection") end})
            local replacement
            local ok = pcall(function() replacement = ui.Popup:Open(section, nil, Vector2.new(180, 100), function() end) end)
            assert(ok and replacement and ui.Popup.Active == replacement, "throwing close prevented replacement")
            assert(#ui.Errors == before + 1, "close error was lost or reported twice")
            ui.Popup:Close(true)
            assert(#ui.Popup.Entries == 0)
        end)
    end)

    context.test("review popup scale recomputes after layer shrink grow and logical resize", function()
        withUI(function(ui, section)
            ui.Layer.Size = UDim2.fromOffset(800, 600)
            ui:SetStyle({Scale = 1.5})
            task.wait()
            local popup = ui.Popup:Open(section, nil, Vector2.new(320, 280), function() end)
            ui.Layer.Size = UDim2.fromOffset(200, 200)
            task.wait()
            ui.Popup:Reflow()
            task.wait()
            local size = popup.Root.AbsoluteSize
            assert(size.X <= 188.5 and size.Y <= 188.5, "popup scale ignored the shrunken viewport")
            popup:Resize(Vector2.new(500, 450))
            task.wait()
            size = popup.Root.AbsoluteSize
            assert(size.X <= 188.5 and size.Y <= 188.5, "popup resize used stale viewport bounds")
            ui.Layer.Size = UDim2.fromOffset(800, 600)
            task.wait()
            popup:Resize(Vector2.new(320, 280))
            task.wait()
            assert(math.abs(popup.Root:FindFirstChildOfClass("UIScale").Scale - 1.5) < 0.01)
        end)
    end)
end

end)()
__context.test("review suite runner", function() __suite_review(__require("Core"), __context) end)
local __suite_window = (function()
return function(Poncho, context)
    local function withWindow(callback)
        local ui = Poncho.new({Name = "PonchoNavigationContract", ConfigNamespace = "navigation_contract", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow({Id = "navigation", Title = "Poncho", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)})
        local first = window:Tab({Name = "Overview"})
        local second = window:Tab({Name = "Controls"})
        second:Section({Name = "Values"}):Toggle({Name = "Enabled", Flag = "nav.enabled"})
        local ok, detail = xpcall(function() callback(ui, window, first, second) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("sidebar navigation reserves measured content and preserves selection", function()
        withWindow(function(ui, window, first, second)
            assert(window.Sidebar and window.Sidebar.Visible, "sidebar shell was not created")
            assert(window.EffectiveNavigation == "Sidebar", "sidebar navigation was ignored")
            assert(window.TabScroller.Parent == window.Sidebar, "tabs were not moved into sidebar ownership")
            assert(window.Body.Position.X.Offset >= window.SidebarWidth + 20, "content overlaps the sidebar")
            second:Select(true)
            assert(window.ActiveTab == second and second.Page.Visible and not first.Page.Visible)
            assert(window:SetNavigation("Tabs"))
            assert(window.EffectiveNavigation == "Tabs" and not window.Sidebar.Visible)
            assert(window.ActiveTab == second and second.Page.Visible)
            assert(window.TabScroller.Parent == window.Tabbar)
            assert(window:SetNavigation("broken") == false)
        end)
    end)

    context.test("sidebar falls back on narrow widths and returns without control churn", function()
        withWindow(function(ui, window, _, second)
            second:Select(true)
            local count = #ui.Widgets
            window.LogicalSize = Vector2.new(420, 580)
            window:Refresh()
            assert(window.EffectiveNavigation == "Tabs" and window.Body.Position.X.Offset == 12)
            window.LogicalSize = Vector2.new(760, 580)
            window:Refresh()
            assert(window.EffectiveNavigation == "Sidebar" and #ui.Widgets == count)
            assert(window.ActiveTab == second and second.Page.Visible)
            window:SetVisible(false, true)
            window:SetVisible(true, true)
            assert(window.Body.Position == window.BodyOrigin, "show reset the sidebar body geometry")
            window:SetMinimized(true, true)
            assert(not window.Sidebar.Visible)
            window:SetMinimized(false, true)
            assert(window.Sidebar.Visible)
        end)
    end)

    context.test("layout primitives honor initial style and bound text measurement work", function()
        withWindow(function(ui, window)
            ui:SetStyle({BorderIntensity = 0.4, CornerRadius = 0})
            local frame = Instance.new("Frame")
            frame.Parent = window.Root
            local stroke = ui.Layout:Stroke(frame, "Stroke", 0.5)
            assert(math.abs(stroke.Transparency - 0.8) < 0.001, "new stroke ignored initial border intensity")
            local corner = ui.Layout:Round(frame)
            ui:SetStyle({CornerRadius = 8})
            assert(corner.CornerRadius.Offset == 8, "corners created at zero radius cannot be restyled")
            ui.Layout:Measure("cached measurement", 12)
            local before = ui.Layout:Snapshot()
            ui.Layout:Measure("cached measurement", 12)
            local after = ui.Layout:Snapshot()
            assert(after.CacheHits == before.CacheHits + 1 and after.Measurements == before.Measurements)
            for index = 1, 270 do ui.Layout:Measure("bounded measurement " .. index, 12) end
            assert(ui.Layout:Snapshot().CacheEntries <= 256, "text measurement cache is unbounded")
        end)
    end)

    context.test("theme imports validate the whole patch before changing colors", function()
        withWindow(function(ui)
            local values = {Window = "#FFFFFF", Surface = "#FFFFFF", Text = "#FFFFFF", Accent = "#FFFFFF"}
            local last
            for name in pairs(values) do last = name end
            values[last] = "not-a-color"
            local before = ui:GetTheme()
            assert(ui:SetTheme(values) == false)
            local after = ui:GetTheme()
            for name, value in pairs(before) do assert(after[name] == value, "invalid theme partially changed " .. name) end
        end)
    end)

    context.test("theme transactions notify each observer once and skip unchanged colors", function()
        withWindow(function(ui)
            local calls = 0
            local scope = ui:CreateScope()
            for _ = 1, 20 do scope:Give(ui.Theme.Changed:Connect(function() calls += 1 end)) end
            assert(ui.Theme:SetPreset("Warm", true))
            task.wait()
            assert(calls == 20, "theme preset fanned out one render per role")
            assert(ui.Theme:SetPreset("Warm", true))
            task.wait()
            assert(calls == 20, "unchanged theme generated redundant notifications")
        end)
    end)

    context.test("graphite appearance configures one coherent theme and density", function()
        withWindow(function(ui)
            assert(ui:SetAppearance("Graphite"))
            assert(ui.Theme.Preset == "Graphite" and ui.Style.Density == "Compact")
            assert(ui.Style.CornerRadius >= 4 and ui.Style.CornerRadius <= 10)
            local before = ui:GetTheme().Window
            assert(ui:SetAppearance("missing") == false)
            assert(ui:GetTheme().Window == before)
        end)
    end)

    context.test("custom widget rollback leaves unrelated windows outside its failed scope", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Custom"}):Section({Name = "Factory"})
            local failedRoot
            local independent
            ui:RegisterWidget("ScopedFailure", function(context)
                failedRoot = Instance.new("Frame")
                failedRoot.Parent = context.Container
                independent = ui:CreateWindow({Id = "independent-during-failure", Title = "Independent", Size = UDim2.fromOffset(360, 240)})
                context.Scope:Give(failedRoot)
                error("scoped factory failure")
            end)
            assert(not pcall(function() section:Widget("ScopedFailure") end), "failed custom factory unexpectedly succeeded")
            local retained = false
            for _, candidate in ipairs(ui.Windows) do if candidate == independent then retained = true end end
            assert(failedRoot.Parent == nil, "failed factory resources were not released")
            assert(retained and independent.Root.Parent == ui.WindowLayer and not independent.Destroyed, "rollback destroyed an unrelated independently owned window")
            independent:Destroy()
        end)
    end)

    context.test("custom rollback preserves independently registered widgets", function()
        withWindow(function(ui, window)
            local tab = window:Tab({Name = "Independent widgets"})
            local section = tab:Section({Name = "Factory"})
            local other = tab:Section({Name = "Other"})
            local independent
            ui:RegisterWidget("WidgetFailure", function()
                independent = other:Toggle({Name = "Independent", Flag = "independent-widget", Default = false})
                error("widget factory failure")
            end)
            assert(not pcall(function() section:Widget("WidgetFailure") end), "failed custom widget factory unexpectedly succeeded")
            assert(independent and independent.Root.Parent ~= nil and not independent.Destroyed and ui:GetWidget("independent-widget") == independent, "rollback destroyed an independently registered widget")
        end)
    end)

    context.test("custom construction aborts when its section is destroyed", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Destroyed section"}):Section({Name = "Factory"})
            local existing = section:Toggle({Name = "Existing", Flag = "destroyed-existing", Default = false})
            local before = #ui.Widgets
            ui:RegisterWidget("DestroySection", function(context)
                local root = Instance.new("Frame")
                root.Parent = context.Container
                context.Section:Destroy()
                return {Root = root, Refresh = function() end, Destroy = function() root:Destroy() end}
            end)
            assert(not pcall(function() section:Widget("DestroySection", {Flag = "destroyed-section"}) end), "custom construction survived its destroyed section")
            assert(section.Destroyed and section.Scope.Destroyed and existing.Destroyed and #ui.Widgets == before - 1 and ui:GetWidget("destroyed-existing") == nil and ui:GetWidget("destroyed-section") == nil, "destroyed section retained live scope or widgets")
        end)
    end)

    context.test("custom construction reclaims raw layer roots from its failed transaction", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Layer roots"}):Section({Name = "Factory"})
            local orphan
            ui:RegisterWidget("LayerFailure", function(context)
                orphan = Instance.new("Frame")
                orphan.Parent = context.Library.Layer
                error("layer root failure")
            end)
            assert(not pcall(function() section:Widget("LayerFailure") end), "failed layer-root factory unexpectedly succeeded")
            assert(orphan.Parent == nil, "failed construction retained its raw layer root")
        end)
    end)

    context.test("custom factory rollback destroys nested section widgets", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Nested custom"}):Section({Name = "Factory"})
            local child
            ui:RegisterWidget("NestedFailure", function(context)
                child = context.Section:Toggle({Name = "Child", Flag = "nested-child", Default = true})
                error("nested child failure")
            end)
            assert(not pcall(function() section:Widget("NestedFailure") end), "failed nested-widget factory unexpectedly succeeded")
            assert(child and child.Destroyed and child.Root.Parent == nil, "rollback did not destroy the nested child handle")
            assert(ui:GetWidget("nested-child") == nil and ui:GetFlag("nested-child") == nil, "rollback retained the nested child flag")
            assert(section:Toggle({Name = "Replacement", Flag = "nested-child", Default = false}), "rollback did not release the nested child flag")
        end)
    end)

    context.test("custom initial refresh failure cleans layer roots after handle adoption", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Refresh roots"}):Section({Name = "Factory"})
            local sentinel = Instance.new("Frame")
            sentinel.Parent = ui.Layer
            local orphan
            local handle
            ui:RegisterWidget("RefreshLayerFailure", function(context, options)
                local root = Instance.new("Frame")
                root.Parent = context.Container
                handle = {Root = root, Name = options.Name, Flag = options.Flag, NoConfig = true}
                function handle:Refresh()
                    orphan = Instance.new("Frame")
                    orphan.Parent = context.Library.Layer
                    error("initial refresh failure")
                end
                function handle:Destroy() root:Destroy() end
                return handle
            end)
            assert(not pcall(function() section:Widget("RefreshLayerFailure", {Flag = "refresh-layer-failure"}) end), "failing initial refresh unexpectedly succeeded")
            assert(handle and handle.Destroyed and ui:GetWidget("refresh-layer-failure") == nil, "failed refresh retained the adopted handle")
            assert(orphan and orphan.Parent == nil, "failed refresh retained an extra layer root")
            assert(sentinel.Parent == ui.Layer, "rollback destroyed a preexisting layer root")
        end)
    end)
end

end)()
__context.test("window suite runner", function() __suite_window(__require("Core"), __context) end)
local __suite_core_edges = (function()
return function(Poncho, context)
    local function withUi(callback, options)
        local settings = {Name = "PonchoCoreEdges", ConfigNamespace = "core_edges", Intro = false, AutoLoad = false, AutoSave = false, DisableAnimations = true, SessionKey = false}
        for name, value in pairs(options or {}) do settings[name] = value end
        local ui = Poncho.new(settings)
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("rejected profile values restore the complete Config transaction", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "profiles"}):Tab({Name = "Main"}):Section({Name = "Values"})
            local dropdown = section:Dropdown({Name = "Mode", Flag = "mode", Options = {"A", "B"}, Default = "A"})
            assert(ui.Config:Save({mode = "A"}, "before"))
            assert(ui.Config:SetMetadata({Source = "rejected"}))
            assert(ui.Config:Save({mode = "missing"}, "rejected"))
            assert(ui.Config:SetMetadata({Source = "before"}))
            assert(ui.Config:Save({mode = "A"}, "before"))
            local ok = ui:LoadConfig("rejected")
            assert(ok == false and dropdown:Get() == "A")
            assert(ui.Config.Profile == "before")
            assert(ui.Config:GetMetadata().Source == "before", "failed load replaced active metadata")
            assert(ui.Config.Values.mode == "A", "failed load replaced active Config values")
            local loaded, reason = ui:LoadConfig("missing")
            assert(not loaded and type(reason) == "string" and reason:find("not found", 1, true), "load failure returned a path instead of its cause")
        end)
    end)

    context.test("public flag notifications reconcile after profile commits", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "flags"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
            local calls = 0
            ui:OnFlagChanged("enabled", function(value) assert(value == true); calls += 1 end)
            assert(ui:ApplyConfig({enabled = true}))
            task.wait()
            assert(calls == 1, "profile application never notified the public state consumer")
        end)
    end)

    context.test("profile notifications report live reentrant flag values", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "reentrant_flags"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "First", Flag = "reentrant.first", Default = false, Callback = function(value)
                if value then assert(ui:SetFlag("reentrant.second", false)) end
            end})
            section:Toggle({Name = "Second", Flag = "reentrant.second", Default = false})
            local observed = {}
            ui:OnFlagChanged("reentrant.second", function(value) observed[#observed + 1] = value end)
            assert(ui:ApplyConfig({["reentrant.first"] = true, ["reentrant.second"] = true}))
            assert(observed[#observed] == false and observed[#observed] == ui:GetFlag("reentrant.second"), "final profile notification used a stale live value")
        end)
    end)

    context.test("reentrant profile callbacks persist extra flags and refresh dependents", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "reentrant_persistence"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "Source", Flag = "reentrant.source", Default = false, Callback = function(value)
                if value then assert(ui:SetFlag("reentrant.derived", false)) end
            end})
            section:Toggle({Name = "Derived", Flag = "reentrant.derived", Default = true})
            local dependent = section:Input({Name = "Dependent", Default = "visible"})
            dependent:DependsOn("reentrant.derived", true)
            ui.AutoSave = true
            assert(ui:ApplyConfig({["reentrant.source"] = true}))
            assert(not dependent.Root.Visible, "reentrant flag updates did not refresh dependent controls")
            assert(ui.PendingSave ~= nil, "reentrant flag updates did not request persistence")
            ui.Runtime:Step(0.5)
            local values, saved = ui.Config:Load("default")
            assert(saved and values["reentrant.derived"] == false, "reentrant flag updates were not persisted")
        end)
    end)

    context.test("silent profile callbacks refresh dependents without public notification or autosave", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "silent_reentrant"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "Source", Flag = "silent.source", Default = false, Callback = function(value)
                if value then assert(ui:SetFlag("silent.derived", false, true)) end
            end})
            section:Toggle({Name = "Derived", Flag = "silent.derived", Default = true})
            local dependent = section:Input({Name = "Dependent", Default = "visible"})
            dependent:DependsOn("silent.derived", true)
            local publicCalls = 0
            ui:OnFlagChanged("silent.derived", function()
                publicCalls += 1
            end)
            ui.AutoSave = true
            assert(ui:ApplyConfig({["silent.source"] = true}))
            assert(ui:GetFlag("silent.derived") == false, "silent callback did not change the flag")
            assert(not dependent.Root.Visible, "silent callback did not refresh dependent controls")
            assert(publicCalls == 0, "silent callback reached public flag subscribers")
            assert(ui.PendingSave == nil, "silent callback queued an autosave")
        end)
    end)

    context.test("public custom widgets do not require private notification methods", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "custom"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            ui:RegisterWidget("Value", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                local handle = {Root = root, Flag = options.Flag, Name = options.Name, Value = 1}
                function handle:Get() return self.Value end
                function handle:Validate(value) if type(value) ~= "number" then return nil, "expected number" end; return value end
                function handle:Set(value) self.Value = value; return true end
                function handle:Refresh() end
                function handle:Destroy() self.Root:Destroy() end
                return handle
            end)
            local value = section:Widget("Value", {Name = "Custom value", Flag = "custom.value"})
            assert(ui:ApplyConfig({["custom.value"] = 7}))
            assert(value:Get() == 7 and #ui.Errors == 0, "a conventional custom widget needed private _Notify")
        end)
    end)

    context.test("dependency removal and hidden libraries cannot leave visible orphan state", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "dependencies"})
            local tab = window:Tab({Name = "Main"})
            local source = tab:Section({Name = "Source"}):Toggle({Name = "Enabled", Flag = "enabled", Default = true})
            local dependent = tab:Section({Name = "Dependent"}):Input({Name = "Conditional", Default = "value"})
            dependent:DependsOn("enabled")
            assert(dependent.Root.Visible)
            source:Destroy()
            task.wait()
            assert(not dependent.Root.Visible, "destroyed source left dependent controls visible")
            ui:SetVisible(false)
            local later = ui:CreateWindow({Id = "later"})
            assert(not later.Visible and not later.Root.Visible, "new window ignored hidden library state")
        end)
    end)

    context.test("custom layout failures cannot lock later section refreshes", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "layout"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            local broken = false
            ui:RegisterWidget("CustomLayout", function(factory)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                return {Root = root, NoConfig = true, Refresh = function() if broken then error("intentional reflow failure") end end, Destroy = function() root:Destroy() end}
            end)
            section:Widget("CustomLayout")
            broken = true
            local ok = pcall(section.Refresh, section)
            assert(ok and not section.Reflowing, "custom refresh failure escaped or permanently locked layout")
            broken = false
            section:Refresh()
            assert(not section.Reflowing and #ui.Errors == 1)
        end)
    end)

    context.test("metadata mutators participate in debounced persistence", function()
        withUi(function(ui)
            ui.AutoSave = true
            assert(ui:SetToggleKey(Enum.KeyCode.F8))
            assert(ui.PendingSave ~= nil, "menu binding edits did not request autosave")
            ui.Runtime:Step(0.5)
            assert(ui.Config:GetMetadata().ToggleKey == "F8")
            assert(ui.Theme:SetPreset("Slate", true))
            task.wait()
            assert(ui.PendingSave ~= nil, "theme changes did not request autosave")
            ui.Runtime:Step(0.5)
            assert(ui.Config:GetMetadata().Preset == "Slate")
        end)
    end)

    context.test("visibility binding metadata round trips non-display enum names", function()
        withUi(function(ui)
            assert(ui:SetToggleKey(Enum.KeyCode.PageUp))
            local metadata = ui:_Metadata()
            assert(ui:SetToggleKey(Enum.KeyCode.F8))
            ui:_ApplyMetadata(metadata)
            assert(ui.ToggleKey == Enum.KeyCode.PageUp, "visibility binding metadata stored an unparseable display label")
        end)
    end)

    context.test("settings menu key follows a hot configuration load", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "menu_key_load"})
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            assert(ui.Config:SetMetadata({ToggleKey = "F8"}))
            assert(ui.Config:Save({}, "menu_key_load"))
            assert(ui:SetToggleKey(Enum.KeyCode.PageUp))
            assert(ui:LoadConfig("menu_key_load"))
            assert(controls.MenuKey:GetBinding() == Enum.KeyCode.F8, "settings menu key did not follow the loaded configuration")
        end)
    end)

    context.test("reduced motion respects substitute preferences without replacing user choices", function()
        local substitute = {ReducedMotionEnabled = true}
        local ui = setmetatable({
            GuiService = substitute,
            ManualDisableAnimations = false,
            Flags = {DisableAnimations = false, RespectReducedMotion = true},
        }, Poncho)
        assert(ui:_RefreshReducedMotion())
        assert(ui.Flags.DisableAnimations and ui.ManualDisableAnimations == false, "system preference was not applied")
        ui.Flags.RespectReducedMotion = false
        assert(ui:_RefreshReducedMotion())
        assert(ui.Flags.DisableAnimations == false, "opting out did not restore the user motion preference")
        assert(ui.ManualDisableAnimations == false and ui.Flags.RespectReducedMotion == false, "effective state replaced user choices")
        ui.ManualDisableAnimations = true
        assert(ui:_RefreshReducedMotion())
        assert(ui.Flags.DisableAnimations == true, "explicit user disable did not override the system opt-out")
        ui.ManualDisableAnimations = false
        substitute.ReducedMotionEnabled = false
        ui.Flags.RespectReducedMotion = true
        assert(ui:_RefreshReducedMotion())
        assert(ui.Flags.DisableAnimations == false, "substitute service changes were not read")
    end)

    context.test("instant theme imports cancel active property tweens", function()
        local Theme = context.modules.Theme
        local root = Instance.new("Folder")
        local target = Instance.new("Frame")
        target.Parent = root
        local pending = {}
        local animation = {}
        function animation:Tween(instance, _, goals)
            local property, value = next(goals)
            local record = {Instance = instance, Property = property, Value = value, Cancelled = false}
            pending[#pending + 1] = record
            return record
        end
        function animation:Cancel(instance, property)
            for _, record in ipairs(pending) do
                if record.Instance == instance and record.Property == property then record.Cancelled = true end
            end
        end
        local theme = Theme.new(animation)
        theme:Bind(target, "Accent", "BackgroundColor3")
        local previous = Color3.fromRGB(40, 80, 120)
        local imported = Color3.fromRGB(180, 70, 40)
        assert(theme:Set("Accent", previous, false))
        assert(theme:Import({Accent = imported}, true))
        for _, record in ipairs(pending) do
            if not record.Cancelled then record.Instance[record.Property] = record.Value end
        end
        assert(target.BackgroundColor3 == imported, "a completed pre-import tween overwrote the instant theme value")
        theme:Destroy()
        root:Destroy()
    end)

    context.test("instant theme role updates cancel active property tweens", function()
        local Theme = context.modules.Theme
        local root = Instance.new("Folder")
        local target = Instance.new("Frame")
        target.Parent = root
        local pending = {}
        local animation = {}
        function animation:Tween(instance, _, goals)
            local property, value = next(goals)
            local record = {Instance = instance, Property = property, Value = value, Cancelled = false}
            pending[#pending + 1] = record
            return record
        end
        function animation:Cancel(instance, property)
            for _, record in ipairs(pending) do
                if record.Instance == instance and record.Property == property then record.Cancelled = true end
            end
        end
        local theme = Theme.new(animation)
        theme:Bind(target, "Accent", "BackgroundColor3")
        local previous = Color3.fromRGB(30, 70, 110)
        local selected = Color3.fromRGB(170, 60, 30)
        assert(theme:Set("Accent", previous, false))
        assert(theme:Set("Accent", selected, true))
        for _, record in ipairs(pending) do
            if not record.Cancelled then record.Instance[record.Property] = record.Value end
        end
        assert(target.BackgroundColor3 == selected, "a completed pre-update tween overwrote the instant role value")
        theme:Destroy()
        root:Destroy()
    end)

    context.test("intro progress applies motion speed exactly once", function()
        withUi(function(ui)
            local durations = {}
            ui.Flags.DisableAnimations = false
            ui.Flags.AnimationSpeed = 2
            ui.Animation._services.TweenService = {
                Create = function(_, _, info)
                    durations[#durations + 1] = info.Time
                    return {Play = function() end, Cancel = function() end}
                end,
            }
            assert(ui:PlayIntro(2))
            assert(math.abs(durations[2] - 1) < 0.001 and math.abs(durations[3] - 1) < 0.001, "intro tween duration applied motion speed more than once")
            local due
            for _, job in pairs(ui.Runtime.Jobs) do if job.Due then due = job.Due end end
            assert(due and math.abs(due - 1) < 0.001, "intro cleanup did not share the tween timeline")
        end)
    end)

    context.test("settings refuses active profile deletion without discarding queued work", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "delete_active"})
            local toggle = window:Tab({Name = "Main"}):Section({Name = "Values"}):Toggle({Name = "Enabled", Flag = "delete_active.enabled", Default = false})
            assert(ui:SaveConfig("delete_active"))
            ui.AutoSave = true
            assert(toggle:Set(true))
            assert(ui.PendingSave ~= nil)
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            controls.Profiles:Set("delete_active", true)
            assert(controls.Delete:Activate())
            task.wait()
            assert(ui.Popup.Active and ui.Popup.Active:Accept())
            assert(ui.Config:IsFile(ui.Config:Path("delete_active")), "settings deleted the active profile")
            assert(ui.Config.Profile == "delete_active" and ui.PendingSave ~= nil, "active profile deletion changed or discarded queued work")
        end)
    end)

    context.test("settings deletion preserves another profile's queued autosave", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "delete_other"})
            local toggle = window:Tab({Name = "Main"}):Section({Name = "Values"}):Toggle({Name = "Enabled", Flag = "delete_other.enabled", Default = false})
            assert(ui:SaveConfig("delete_active"))
            assert(ui.Config:Save({["delete_other.enabled"] = false}, "delete_target"))
            local _, loaded = ui.Config:Load("delete_active")
            assert(loaded)
            ui.AutoSave = true
            assert(toggle:Set(true))
            assert(ui.PendingSave ~= nil)
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            controls.Profiles:Set("delete_target", true)
            assert(controls.Delete:Activate())
            task.wait()
            assert(ui.Popup.Active and ui.Popup.Active:Accept())
            assert(not ui.Config:IsFile(ui.Config:Path("delete_target")), "settings did not delete the inactive profile")
            assert(ui.Config.Profile == "delete_active" and ui.PendingSave ~= nil, "inactive deletion discarded the active profile's queued save")
            ui.Runtime:Step(0.5)
            local values, saved = ui.Config:Load("delete_active")
            assert(saved and values["delete_other.enabled"] == true, "active autosave did not survive inactive profile deletion")
        end)
    end)

    context.test("context extensions have owned removal and applicability", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "context"}):Tab({Name = "Main"}):Section({Name = "Values"})
            local toggle = section:Toggle({Name = "Toggle", Default = false})
            local text = section:Input({Name = "Text", Default = "value"})
            local token = ui:RegisterContextAction("Toggle action", function() end, {AppliesTo = function(widget) return widget.Kind == "Toggle" end})
            assert(type(token) == "table" and type(token.Destroy) == "function", "context registration has no lifetime token")
            local record = ui.Context:Open(text, Vector2.new(100, 100))
            for _, child in ipairs(record.Content:GetDescendants()) do
                assert(not (child:IsA("TextButton") and child.Text == "Toggle action"), "context action ignored its applicability")
            end
            ui.Popup:Close(true)
            record = ui.Context:Open(toggle, Vector2.new(100, 100))
            local found = false
            for _, child in ipairs(record.Content:GetDescendants()) do if child:IsA("TextButton") and child.Text == "Toggle action" then found = true end end
            assert(found)
            token:Destroy()
            token:Destroy()
            assert(ui.Context.Actions["Toggle action"] == nil and #ui.Popups == 0)
        end)
    end)

    context.test("flag facade preserves live value types for bound toggles", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "typed_flags"}):Tab({Name = "Main"}):Section({Name = "Values"})
            local toggle = section:Toggle({Name = "Bound", Flag = "bound", Default = false, Keybind = Enum.KeyCode.G})
            local observed
            ui:OnFlagChanged("bound", function(value) observed = value end)
            assert(ui:GetWidget("bound") == toggle and ui:GetFlag("bound") == false)
            assert(ui:SetFlag("bound", true))
            task.wait()
            assert(observed == true and ui:GetFlag("bound") == true, "flag subscription exposed a persistence envelope instead of its live value")
            assert(ui:SetFlag("bound", "bad") == false)
        end)
    end)

    context.test("rollback rejection is observable and never fabricates restored state", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "rollback"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            ui:RegisterWidget("RollbackValue", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                local widget = {Root = root, Name = options.Name, Flag = options.Flag, Value = 1}
                function widget:Get() return self.Value end
                function widget:Validate(value) return value end
                function widget:Set(value)
                    if options.RejectApply and value == 2 then return false, "apply rejected" end
                    if options.RejectRestore and value == 1 and self.Value == 2 then return false, "restore rejected" end
                    self.Value = value
                    return true
                end
                function widget:Refresh() end
                function widget:Destroy() root:Destroy() end
                return widget
            end)
            local first = section:Widget("RollbackValue", {Name = "First", Flag = "first", RejectRestore = true})
            section:Widget("RollbackValue", {Name = "Second", Flag = "second", RejectApply = true})
            ui.Loaded = {first = 1, second = 1}
            local ok, reason = ui:ApplyConfig({first = 2, second = 2})
            assert(not ok and reason:find("rollback", 1, true), "incomplete rollback was reported as an ordinary apply rejection")
            assert(first:Get() == 2 and ui.Loaded.first == 2, "failed rollback fabricated saved state")
            assert(#ui.Errors > 0 and ui.Errors[#ui.Errors]:find("restore rejected", 1, true))
            assert(not ui.Applying)
        end)
    end)

    context.test("window construction failure returns ownership to baseline", function()
        withUi(function(ui)
            local initial = ui:Snapshot()
            local owned = ui.Owner:Count()
            local roots = #ui.WindowLayer:GetChildren()
            local ok = pcall(ui.CreateWindow, ui, {Id = "invalid_window", MinimumSize = "not-a-vector"})
            assert(not ok, "invalid window options were accepted")
            assert(#ui.WindowLayer:GetChildren() == roots, "failed window retained its GUI root")
            assert(ui.Owner:Count() == owned and #ui.Theme.Bindings == initial.ThemeBindings, "failed window retained connections or bindings")
            assert(ui:CreateWindow({Id = "replacement"}), "failed construction prevented later windows")
        end)
    end)

    context.test("custom serialization failures cannot strand configuration transactions", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "serialization"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            local source = section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
            ui:RegisterWidget("SerializedValue", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                local widget = {Root = root, Name = options.Name, Flag = options.Flag, Value = 1, RejectAll = false}
                function widget:Get() return self.Value end
                function widget:Serialize()
                    if self.RejectAll or self.Value == 2 then error("intentional serialization failure") end
                    return self.Value
                end
                function widget:Validate(value) return value end
                function widget:Set(value) self.Value = value; return true end
                function widget:Refresh() end
                function widget:Destroy() root:Destroy() end
                return widget
            end)
            local custom = section:Widget("SerializedValue", {Name = "Serialized", Flag = "serialized"})
            assert(ui.Config:Save({serialized = 1}, "before"))
            assert(ui.Config:Save({serialized = 2}, "rejected"))
            local _, loaded = ui.Config:Load("before")
            assert(loaded)
            local completed, applied, reason = pcall(ui.LoadConfig, ui, "rejected")
            assert(completed and not applied and type(reason) == "string", "post-set serialization escaped the profile transaction")
            assert(not ui.Applying and custom:Get() == 1 and ui.Config.Profile == "before", "failed serialization stranded or partly committed the transaction")
            custom.RejectAll = true
            completed, applied, reason = pcall(ui.ApplyConfig, ui, {serialized = 2})
            assert(completed and not applied and type(reason) == "string", "preflight serialization escaped ApplyConfig")
            assert(not ui.Applying and custom:Get() == 1)
            custom.RejectAll = false
            local observed = false
            ui:OnFlagChanged("enabled", function(value) observed = value end)
            ui.AutoSave = true
            source:Set(true)
            task.wait()
            assert(observed and ui.PendingSave ~= nil, "serialization failure disabled later state notifications or autosave")
        end)
    end)

    context.test("custom serialization failures return explicit save and export errors", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "serialize_save"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            ui:RegisterWidget("BadSerializer", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                return {Root = root, Flag = options.Flag, Name = options.Name, Get = function() return 1 end, Set = function() return true end, Validate = function(_, value) return value end, Serialize = function() error("intentional serializer rejection") end, Refresh = function() end, Destroy = function() root:Destroy() end}
            end)
            section:Widget("BadSerializer", {Name = "Bad serializer", Flag = "bad_serializer"})
            local path = ui.Config:Path()
            local existed = ui.Config:IsFile(path)
            local before = existed and ui.Config.APIs.readfile(path)
            for _, callback in ipairs({ui.SaveConfig, ui.CopyConfig}) do
                local completed, accepted, reason = pcall(callback, ui)
                assert(completed and accepted == false and type(reason) == "string", "serializer error escaped a public config operation")
            end
            assert(ui.Config:IsFile(path) == existed, "failed serialization created or deleted a profile")
            if existed then assert(ui.Config.APIs.readfile(path) == before, "failed serialization wrote a partial profile") end
        end)
    end)

    context.test("window navigation layout survives serialized restoration", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "nav", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)})
            window:Tab({Name = "Overview"})
            local serialized = window:Serialize()
            assert(window:SetNavigation("Tabs"))
            window:Restore(serialized)
            window:Refresh()
            assert(window.Navigation == "Sidebar" and window.EffectiveNavigation == "Sidebar", "navigation was not persisted")
        end)
    end)
end

end)()
__context.test("core_edges suite runner", function() __suite_core_edges(__require("Core"), __context) end)
local __suite_widget_edges = (function()
return function(Poncho, context)
    local serial = 0

    local function withUI(callback)
        serial += 1
        local parent = context.createParent and context.createParent() or nil
        local options = {
            Name = "PonchoWidgetEdges",
            ConfigNamespace = "widget_edges_" .. tostring(serial),
            AutoLoad = false,
            AutoSave = false,
            Intro = false,
            DisableAnimations = true,
            SessionKey = false,
        }
        if parent then options.Parent = parent end
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        local section = ui:CreateWindow({Id = "widget_edges_" .. tostring(serial)}):Tab({Name = "Main"}):Section({Name = "Controls"})
        local ok, detail = xpcall(function()
            callback(ui, section)
        end, debug.traceback)
        ui:Unload()
        if parent then parent:Destroy() end
        assert(ok, detail)
    end

    context.test("binding parser rejects malformed serialized chords without throwing", function()
        withUI(function(ui)
            local malformed = {
                "Ctrl+",
                "+K",
                "Ctrl++K",
                {Key = "K", Modifiers = "LeftControl"},
                {Key = "K", Modifiers = {[2] = "LeftControl"}},
            }
            for _, value in ipairs(malformed) do
                local completed, parsed = pcall(function()
                    return ui.Input:Parse(value)
                end)
                assert(completed, "malformed binding raised instead of rejecting")
                assert(parsed == nil, "malformed binding parsed: " .. tostring(value))
            end
        end)
    end)

    context.test("unbound toggle binding modes persist their serialized envelope", function()
        withUI(function(ui, section)
            local toggle = section:Toggle({Name = "Unbound mode", Flag = "unbound_mode", Default = false, Mode = "Hold"})
            local serialized = toggle:Serialize()
            assert(type(serialized) == "table", "unbound non-toggle mode serialized as a bare value")
            assert(serialized.Value == false and serialized.Binding.Key == "None" and #serialized.Binding.Modifiers == 0 and serialized.Binding.Mode == "Hold", "unbound toggle serialization lost its binding mode")
            assert(ui:ApplyConfig({unbound_mode = serialized}) == true, "unbound toggle envelope did not restore")
            assert(toggle:Get() == false and toggle:GetBinding() == nil and toggle:GetMode() == "Hold", "unbound toggle restore changed its mode or value")
        end)
    end)

    context.test("invalid toggle binding config is rejected without unbinding", function()
        withUI(function(ui, section)
            local toggle = section:Toggle({
                Name = "Atomic binding",
                Flag = "atomic_binding",
                Default = true,
                Keybind = Enum.KeyCode.G,
                Mode = "Hold",
            })
            local before = toggle:Serialize()
            for _, binding in ipairs({
                {Key = "NotAKey", Modifiers = {}, Mode = "Hold"},
                {Key = "G", Modifiers = {}, Mode = "Broken"},
            }) do
                local applied, detail = ui:ApplyConfig({
                    atomic_binding = {Value = false, Binding = binding},
                })
                assert(applied == false and type(detail) == "string", "invalid binding config was accepted")
            end
            local after = toggle:Serialize()
            assert(toggle:Get() == true, "invalid binding config changed toggle value")
            assert(toggle:GetMode() == "Hold", "invalid binding config changed binding mode")
            assert(after.Value == before.Value and after.Binding.Key == before.Binding.Key and after.Binding.Mode == before.Binding.Mode, "invalid binding config unbound the toggle")
        end)
    end)

    context.test("keybind modes reject false while false toggle values remain valid", function()
        withUI(function(ui, section)
            local keybind = section:Keybind({Name = "Mode type", Flag = "mode_type", Default = Enum.KeyCode.G, Mode = "Hold"})
            local accepted, detail = ui:ApplyConfig({mode_type = {Key = "H", Modifiers = {}, Mode = false}})
            assert(accepted == false and type(detail) == "string", "keybind accepted a false mode")
            assert(keybind:GetBinding() == Enum.KeyCode.G and keybind:GetMode() == "Hold", "rejected keybind mode changed live state")
            local toggle = section:Toggle({Name = "Value type", Flag = "value_type", Default = true, Keybind = Enum.KeyCode.G, Mode = "Hold"})
            accepted, detail = ui:ApplyConfig({value_type = {Value = false, Binding = {Key = "H", Modifiers = {}, Mode = false}}})
            assert(accepted == false and type(detail) == "string", "toggle accepted a false binding mode")
            assert(toggle:Get() == true and toggle:GetBinding() == Enum.KeyCode.G and toggle:GetMode() == "Hold", "rejected toggle mode changed live state")
            assert(toggle:Set({Value = false, Binding = {Key = "H", Modifiers = {}, Mode = "Hold"}}, true) == true, "toggle rejected a valid false value")
            assert(toggle:Get() == false and toggle:GetBinding() == Enum.KeyCode.H and toggle:GetMode() == "Hold", "valid false value did not apply")
        end)
    end)

    context.test("input validator exceptions reject public and focus commits", function()
        withUI(function(_, section)
            local input = section:Input({
                Name = "Guarded input",
                Default = "safe",
                Validate = function(value)
                    if value == "explode" then error("validator failure") end
                    return true
                end,
            })
            local called, accepted, detail = pcall(function()
                return input:Set("explode")
            end)
            assert(called and accepted == false and type(detail) == "string", "validator exception escaped Set")
            assert(input:Get() == "safe", "validator exception changed the stored value")
            input.Control:CaptureFocus()
            task.wait()
            input.Control.Text = "explode"
            local committed = pcall(function()
                input.Control:ReleaseFocus(false)
            end)
            task.wait()
            assert(committed, "validator exception escaped FocusLost")
            assert(input:Get() == "safe" and input.Control.Text == "safe", "failed focus commit did not restore the value")
        end)
    end)

    context.test("labels measure wrapped height and active tooltips update immediately", function()
        withUI(function(ui, section)
            local label = section:Label({Name = "Wrapped", Text = string.rep("Readable wrapped content ", 16)})
            label:Refresh(160)
            assert(label.Root.Size.Y.Offset > ui.Layout:Tokens().Row, "wrapped label kept a one-row height")
            local tall = label.Root.Size.Y.Offset
            label:Set("Short")
            label:Refresh(160)
            assert(label.Root.Size.Y.Offset < tall, "label height did not shrink with its text")
            label:SetTooltip("Before")
            ui:_ShowTooltip("Before", label.Root)
            label:SetTooltip("After")
            assert(ui.Tooltip.Visible and ui.Tooltip.Text == "After", "visible tooltip retained stale text")
            label:SetTooltip(nil)
            assert(not ui.Tooltip.Visible)
        end)
    end)

    context.test("dropdown preserves false as a real option and default", function()
        withUI(function(_, section)
            local dropdown = section:Dropdown({
                Name = "Boolean selection",
                Options = {true, false},
                Default = false,
            })
            assert(dropdown:Get() == false, "false default fell through to the first option")
            assert(dropdown.Control.Text:find("false", 1, true), "false selection rendered as empty")
            assert(not dropdown.Control.Text:find("None", 1, true), "false selection rendered as no selection")
            assert(dropdown:Set(true, true) == true and dropdown:Get() == true, "true option stopped working")
            assert(dropdown:Set(false, true) == true and dropdown:Get() == false, "false option stopped working")
        end)
    end)
end

end)()
__context.test("widget_edges suite runner", function() __suite_widget_edges(__require("Core"), __context) end)
local __suite_runtime_edges = (function()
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

end)()
__context.test("runtime_edges suite runner", function() __suite_runtime_edges(__require("Core"), __context) end)
local __suite_config_edges = (function()
return function(Poncho, context)
    local Config = context.modules.Config

    local function makeConfig(functions)
        return Config.new({
            Folder = "ConfigEdges",
            Namespace = "native",
            Profile = "default",
            Adapter = {Functions = functions},
        })
    end

    context.test("config edges lists direct profiles from absolute Windows listfiles paths", function()
        local config = makeConfig({
            makefolder = function() end,
            listfiles = function()
                return {
                    "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\Alpha.json",
                    "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\beta.json",
                    "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\nested\\ignored.json",
                    "C:\\Executor\\workspace\\ConfigEdges\\NATIVE\\CON.json",
                }
            end,
        })
        local profiles = config:List()
        assert(#profiles == 2)
        assert(profiles[1] == "Alpha" and profiles[2] == "beta")
    end)

    context.test("config edges reject markerless future schemas", function()
        local files = {}
        local config = makeConfig({
            makefolder = function() end,
            readfile = function(path)
                assert(files[path] ~= nil, "fixture file not found")
                return files[path]
            end,
            writefile = function(path, value)
                files[path] = value
            end,
            isfile = function(path)
                return files[path] ~= nil
            end,
        })
        local path = config:Path("future")
        local payload = config:Encode({SchemaVersion = 3, Enabled = false})
        assert(type(payload) == "string")
        files[path] = payload
        local values, loaded = config:Load("future")
        assert(loaded == false and next(values) == nil)
        assert(config.LastError == "unsupported schema version")
    end)

    context.test("autoload requires an existing readable profile", function()
        local files = {}
        local config = makeConfig({makefolder = function() end, readfile = function(path) assert(files[path], "missing"); return files[path] end, writefile = function(path, value) files[path] = value end, isfile = function(path) return files[path] ~= nil end})
        local selected, reason = config:SetAutoload("missing")
        assert(not selected and type(reason) == "string" and files[config.AutoloadFile] == nil, "autoload accepted a nonexistent profile")
        assert(config:Save({Enabled = true}, "existing"))
        assert(config:SetAutoload("existing") and config:GetAutoload() == "existing")
    end)

    context.test("config edges reject Windows case aliases before duplicate writes", function()
        local files = {}
        local writes = 0
        local function key(path)
            return string.lower(path:gsub("\\", "/"))
        end
        local config = makeConfig({
            makefolder = function() end,
            readfile = function(path)
                local value = files[key(path)]
                assert(value ~= nil, "fixture file not found")
                return value
            end,
            writefile = function(path, value)
                writes += 1
                files[key(path)] = value
            end,
            isfile = function(path)
                return files[key(path)] ~= nil
            end,
        })
        assert(config:Save({Value = "original"}, "source"))
        writes = 0
        local duplicated, detail = config:Duplicate("source", "SOURCE")
        assert(duplicated == false and detail == "source and destination profiles must differ")
        assert(writes == 0)
        local values, loaded = config:Load("source")
        assert(loaded and values.Value == "original")
    end)

    context.test("config edges refuse duplicate destination overwrites", function()
        local files = {}
        local writes = 0
        local config = makeConfig({
            makefolder = function() end,
            readfile = function(path)
                local value = files[path]
                assert(value ~= nil, "fixture file not found")
                return value
            end,
            writefile = function(path, value)
                writes += 1
                files[path] = value
            end,
            isfile = function(path)
                return files[path] ~= nil
            end,
        })
        assert(config:Save({Value = "source"}, "source"))
        assert(config:Save({Value = "destination"}, "destination"))
        writes = 0
        local duplicated, detail = config:Duplicate("source", "destination")
        assert(duplicated == false and detail == "destination profile already exists")
        assert(writes == 0, "duplicate overwrote an existing destination")
        local values, loaded = config:Load("destination")
        assert(loaded and values.Value == "destination")
    end)
end

end)()
__context.test("config_edges suite runner", function() __suite_config_edges(__require("Core"), __context) end)
local __suite_window_polish = (function()
return function(Poncho, context)
    local function input(kind, x, y)
        return {UserInputType = kind, KeyCode = nil, Position = Vector3.new(x, y, 0)}
    end

    local function withWindow(options, callback)
        local ui = Poncho.new({Name = "PonchoWindowPolish", ConfigNamespace = "window_polish", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local unload = ui.Unload
        local unloads = 0
        ui.Unload = function() unloads += 1 end
        local window = ui:CreateWindow(options)
        local ok, detail = xpcall(function()
            callback(ui, window, function() return unloads end)
        end, debug.traceback)
        unload(ui)
        assert(ok, detail)
    end

    context.test("sidebar nests only active parent subtabs and keeps their pages independent", function()
        withWindow({Id = "sidebar-polish", Title = "Polish", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(_, window)
            local overview = window:Tab({Name = "Overview"})
            overview:Section({Name = "Overview section"})
            local alpha = overview:SubTab({Name = "Alpha"})
            local beta = overview:SubTab({Name = "Beta"})
            local controls = window:Tab({Name = "Controls"})
            local detail = controls:SubTab({Name = "Detail"})

            assert(alpha.Page.Parent ~= overview.SectionRoot and alpha.SectionRoot == alpha.Page, "subtab page shares the parent section root")
            assert(overview.SectionRoot ~= alpha.SectionRoot, "tab and subtab roots are not independent")
            assert(overview.SubBar.Visible == false, "sidebar kept the horizontal subtab bar")
            assert(alpha.Button.Parent == window.TabScroller and beta.Button.Parent == window.TabScroller, "sidebar subtab rows were not moved into navigation")
            assert(alpha.Button.Visible and beta.Button.Visible and not detail.Button.Visible, "sidebar showed subtabs outside the active parent")
            assert(alpha.Button.Text == alpha.Name and beta.Button.Text == beta.Name, "sidebar child labels retained a tree glyph")

            if context.prepare then
                overview.Button.Position = UDim2.fromOffset(8, 10)
                controls.Button.Position = UDim2.fromOffset(8, 96)
            end
            overview:Select(true)
            task.wait()
            local firstIndicator = window.Indicator.Position
            controls:Select(true)
            task.wait()
            assert(not alpha.Button.Visible and detail.Button.Visible, "switching parents did not update sidebar subtab rows")
            assert(window.Indicator.Parent == window.Sidebar and window.Indicator.Visible, "sidebar hid the active-tab accent")
            assert(window.Indicator:FindFirstChild("Glow") ~= nil, "active-tab accent has no glow stroke")
            assert(window.Indicator.Position ~= firstIndicator, "sidebar accent did not follow the active parent")
            local settled = window.Indicator.Position
            window:_MoveIndicator(true)
            assert(window.Indicator.Position == settled, "indicator reset after a layout refresh")

            assert(window:SetNavigation("Tabs"))
            overview:Select(true)
            assert(overview.SubBar.Visible and alpha.Button.Parent == overview.SubBar, "horizontal navigation did not restore the subtab bar above content")
            assert(alpha.Button.Text == "Alpha", "horizontal subtab label retained sidebar indentation")
        end)
    end)

    context.test("sidebar distinguishes the active parent from its indented selected child", function()
        withWindow({Id = "nav_hierarchy", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            local tab = window:Tab({Name = "Workspace"})
            local child = tab:SubTab({Name = "Controls"})
            tab:Select(true)
            local padding = child.Button:FindFirstChildOfClass("UIPadding")
            assert(padding.PaddingLeft.Offset >= 20, "child rows are not actually indented")
            assert(tab.Button.BackgroundTransparency == 1, "parent and child compete with the same selection pill")
            assert(window.Indicator.Size.Y.Offset < 34, "active parent pill spans the parent and child group")
            assert(child.Pill.Visible and child.Pill.AbsoluteSize.X < child.Button.AbsoluteSize.X and child.Pill.AbsoluteSize.Y <= child.Button.AbsoluteSize.Y, "selected child has no text-sized pill")
            if context.prepare then
                tab.Button.Position = UDim2.fromOffset(8, 10)
                child.Button.Position = UDim2.fromOffset(8, 44)
            end
            tab:_LayoutTree()
            assert(tab.Tree.Visible and tab.Stem.Visible and child.Connector.Visible and tab.Stem.Size.Y.Offset > 0 and child.Connector.Size.X.Offset > 0, "sidebar hierarchy did not render its tree stem and branch")
            assert(window.Indicator:FindFirstChildOfClass("UICorner").CornerRadius.Offset >= 8)
            local accent = Color3.fromRGB(70, 150, 230)
            assert(ui.Theme:Set("Accent", accent, true))
            task.wait()
            assert(tab.Button.TextColor3 == accent, "active parent stopped following the accent role")
            assert(window:SetNavigation("Tabs"))
            assert(padding.PaddingLeft.Offset == 8, "horizontal tabs kept sidebar-only indentation")
        end)
    end)
    context.test("sidebar aligns tight child pills to connected tree branches", function()
        withWindow({Id = "sidebar_tree_alignment", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            local catalogue = window:Tab({Name = "Catalogue"})
            local controls = catalogue:SubTab({Name = "Controls"})
            local motion = catalogue:SubTab({Name = "Motion"})
            catalogue:Select(true)
            controls:Select(true)
            local padding = controls.Button:FindFirstChildOfClass("UIPadding")
            assert(controls.Button.Text == controls.Name, "sidebar child text includes an indentation glyph")
            assert(catalogue.Button.TextSize == controls.Button.TextSize, "sidebar hierarchy uses mismatched label sizes")
            assert(padding.PaddingLeft.Offset == 30 and controls.Pill.Position.X.Offset == 20, "child pill and label insets are not aligned")
            assert(controls.Pill.Size.X.Offset == ui.Layout:Measure(controls.Name, controls.Button.TextSize) + 20, "selected child pill does not hug its raw label")
            assert(controls.Pill.BackgroundTransparency > window.Indicator.BackgroundTransparency, "parent and child selection states have the same visual weight")
            if context.prepare then
                catalogue.Button.Position = UDim2.fromOffset(8, 10)
                controls.Button.Position = UDim2.fromOffset(8, 44)
                motion.Button.Position = UDim2.fromOffset(8, 77)
            end
            catalogue:_LayoutTree()
            local scale = math.max(0.01, window.Scale.Scale)
            local sidebarPosition = window.Sidebar.AbsolutePosition
            local parentBottom = (catalogue.Button.AbsolutePosition.Y - sidebarPosition.Y + catalogue.Button.AbsoluteSize.Y) / scale
            local childPillLeft = (controls.Button.AbsolutePosition.X - sidebarPosition.X) / scale + controls.Pill.Position.X.Offset
            assert(catalogue.Stem.Position.Y.Offset == math.floor(parentBottom - 1), "tree stem does not begin at the parent row edge")
            assert(controls.Connector.Position.X.Offset == catalogue.Stem.Position.X.Offset, "child branch does not join the shared tree stem")
            assert(controls.Connector.Position.X.Offset + controls.Connector.Size.X.Offset == math.floor(childPillLeft), "child branch does not terminate at its pill edge")
        end)
    end)
    context.test("titlebar search and compact close controls use the window ownership APIs", function()
        withWindow({Id = "controls-polish", Title = "Polish", Size = UDim2.fromOffset(500, 360), OnClose = function() end}, function(ui, window)
            local palette
            local confirmation
            local closed = 0
            local unloads = 0
            ui.OpenCommandPalette = function(_, options)
                palette = options
                return {}
            end
            ui.Confirm = function(_, options)
                confirmation = options
                return {Accept = function() options.OnConfirm() end, Cancel = function() end}
            end
            ui.Unload = function() unloads += 1 end
            window.OnClose = function() closed += 1 end

            assert(window.SearchButton and window.SearchButton.Parent == window.Titlebar and window.SearchButton.Text == "", "search is not an icon-only titlebar trigger")
            assert(window.SearchGlyph and window.SearchGlyph.Name == "SearchGlyph", "search glyph is missing")
            assert(window.SearchGlyph:FindFirstChild("Lens") and window.SearchGlyph:FindFirstChild("Handle"), "search glyph is not a native circle and handle")
            assert(window.Sidebar:FindFirstChild("ControlSearch") == nil, "sidebar retained redundant search text")
            local controlButtons = 0
            for _, child in ipairs(window.Controls:GetChildren()) do if child:IsA("GuiButton") then controlButtons += 1 end end
            assert(window.ExpandButton == nil and controlButtons == 2, "default window controls are not minimize and close only")
            window:OpenSearch()
            assert(palette and palette.Anchor == window.SearchButton and palette.Icon == window.SearchGlyph and palette.Owner == window, "search trigger did not anchor the command palette to its window")
            assert(window.SearchField and window.SearchField.Parent == window.Titlebar and window.SearchField.Visible and window.SearchField.Size.X.Offset > 0, "search did not slide into the titlebar")
            assert(palette.InputParent == window.SearchField)
            assert(window.SearchField.AbsolutePosition.X + window.SearchField.AbsoluteSize.X <= window.SearchButton.AbsolutePosition.X, "expanded search overlaps its magnifier")

            local position = window.Root.Position
            window:SetMinimized(true, true)
            assert(not window.Root.Visible and window.RestoreHandle.Visible and window.Root.Position == position and window.Root.Size.Y.Offset > 40, "minimize did not hide the full root behind a restore handle")
            window:SetMinimized(false, true)
            assert(window.Root.Position == position, "restore moved the titlebar")

            window:RequestClose()
            assert(confirmation and confirmation.Owner == window and confirmation.ConfirmText == "Close script" and confirmation.CancelText == "Keep open" and confirmation.Destructive == true, "close did not request the destructive confirmation")
            assert(unloads == 0, "close unloaded before confirmation")
            confirmation.OnConfirm()
            assert(unloads == 1 and closed == 1, "confirmed default close did not unload once and notify the owner")
            confirmation = nil
            local forced = ui:CreateWindow({Id = "force-polish", Title = "Force", Size = UDim2.fromOffset(360, 240)})
            forced:RequestClose(true)
            assert(unloads == 2 and confirmation == nil, "forced close did not bypass confirmation")

            local hidden = ui:CreateWindow({Id = "hide-polish", Title = "Hide", ConfirmClose = false, CloseBehavior = "Hide", Size = UDim2.fromOffset(360, 240)})
            hidden:RequestClose()
            assert(hidden.Visible == false and not hidden.Destroyed, "Hide close behavior did not hide the window")
            local destroyed = ui:CreateWindow({Id = "destroy-polish", Title = "Destroy", ConfirmClose = false, CloseBehavior = "Destroy", Size = UDim2.fromOffset(360, 240)})
            destroyed:RequestClose()
            assert(destroyed.Destroyed, "Destroy close behavior did not destroy the window")
        end)
    end)
    context.test("close confirmations describe their configured behavior", function()
        withWindow({Id = "confirmation_copy", Title = "Base", ConfirmClose = false}, function(ui, _, unloads)
            local confirmation
            ui.Confirm = function(_, options)
                confirmation = options
                return {}
            end
            local hidden = ui:CreateWindow({Id = "confirmation_hide", Title = "Hide me", CloseBehavior = "Hide"})
            hidden:RequestClose()
            assert(confirmation and confirmation.Title == "Hide Hide me?" and confirmation.Text == "This will hide the window. You can reopen it later." and confirmation.ConfirmText == "Hide window" and confirmation.CancelText == "Keep open" and confirmation.Warning == false, "Hide confirmation described a different close behavior")
            assert(hidden.Visible and not hidden.Destroyed, "Hide closed before confirmation")
            confirmation.OnConfirm()
            assert(not hidden.Visible and not hidden.Destroyed, "Hide confirmation did not hide the window")

            confirmation = nil
            local destroyed = ui:CreateWindow({Id = "confirmation_destroy", Title = "Destroy me", CloseBehavior = "Destroy"})
            destroyed:RequestClose()
            assert(confirmation and confirmation.Title == "Destroy Destroy me?" and confirmation.Text == "This will destroy the window and release its controls." and confirmation.ConfirmText == "Destroy window" and confirmation.Warning == true, "Destroy confirmation described a different close behavior")
            assert(not destroyed.Destroyed, "Destroy closed before confirmation")
            confirmation.OnConfirm()
            assert(destroyed.Destroyed, "Destroy confirmation did not destroy the window")

            confirmation = nil
            local unload = ui:CreateWindow({Id = "confirmation_unload", Title = "Unload me", CloseBehavior = "Unload"})
            unload:RequestClose()
            assert(confirmation and confirmation.Title == "Close Unload me?" and confirmation.Text == "This will unload the interface and run its teardown handlers." and confirmation.ConfirmText == "Close script" and confirmation.Warning == true, "Unload confirmation described a different close behavior")
            assert(unloads() == 0, "Unload closed before confirmation")
            confirmation.OnConfirm()
            assert(unloads() == 1, "Unload confirmation did not unload the interface")
        end)
    end)

    context.test("drag owns one scaled motion loop across dispatcher restarts and cancellations", function()
        withWindow({Id = "drag-polish", Title = "Drag", Size = UDim2.fromOffset(360, 260), Position = UDim2.fromOffset(100, 100)}, function(ui, window)
            ui:SetStyle({Scale = 1.5})
            window.Root.Position = UDim2.fromOffset(100, 100)
            local baseline = ui.Runtime:Snapshot().FrameTasks
            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 10, 10))
            ui.Input:_handleMoved(input(Enum.UserInputType.MouseMovement, 100, 100), false)
            ui.Runtime:Step(1)
            local expected = 190
            assert(math.abs(window.Root.Position.X.Offset - expected) < 0.01 and math.abs(window.Root.Position.Y.Offset - expected) < 0.01, "window position was incorrectly scaled with its size")
            ui.Input:_handleEnded(input(Enum.UserInputType.MouseButton1, 100, 100), false)

            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 40, 40))
            ui.Input:_handleMoved(input(Enum.UserInputType.MouseMovement, 80, 60), false)
            assert(ui.Runtime:Snapshot().FrameTasks == baseline + 1, "rapid drag restart left a stale root motion writer")
            window:SetMinimized(true, true)
            assert(ui.Runtime:Snapshot().FrameTasks == baseline and not window.Dragging, "minimize did not cancel the owned drag loop")
            window:SetMinimized(false, true)

            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 40, 40))
            assert(ui.Runtime:Snapshot().FrameTasks == baseline + 1, "drag did not own one runtime loop")
            window:BeginResize(input(Enum.UserInputType.MouseButton1, 50, 50))
            assert(ui.Runtime:Snapshot().FrameTasks == baseline and not window.Dragging, "resize did not cancel the prior drag loop")
            ui.Input:CancelDrag(window)

            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 40, 40))
            window:SetVisible(false, true)
            assert(ui.Runtime:Snapshot().FrameTasks == baseline and not window.Dragging, "hide did not cancel the owned drag loop")
        end)
    end)
    context.test("main and child navigation animate content without moving the window", function()
        withWindow({Id = "page_motion", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            window:Tab({Name = "First"})
            local nextTab = window:Tab({Name = "Second"})
            nextTab:SubTab({Name = "One"})
            local child = nextTab:SubTab({Name = "Two"})
            local seen = {}
            local tween = ui.Animation.Tween
            ui.Animation.Tween = function(animation, target, duration, goals, ...)
                if target == nextTab.Page and goals.Position then seen.Main = target.Position end
                if target == child.MotionPadding and goals.PaddingTop then seen.Child = target.PaddingTop end
                if context.prepare then
                    for key, value in pairs(goals) do target[key] = value end
                    return {Cancel = function() end}
                end
                return tween(animation, target, duration, goals, ...)
            end
            local position = window.Root.Position
            ui.Flags.DisableAnimations = false
            nextTab:Select(false)
            child:Select(false)
            assert(seen.Main and seen.Main.Y.Offset > 0, "main-tab content has no entering motion")
            assert(seen.Child and seen.Child.Offset > 0, "subtab content has no entering motion")
            assert(window.Root.Position == position, "content motion touched the window drag transform")
            ui.Flags.DisableAnimations = true
            nextTab:Select(true)
            child:Select(true)
            assert(nextTab.Page.Position == UDim2.fromOffset(0, 0) and child.MotionPadding.PaddingTop.Offset == 0)
        end)
    end)
    context.test("close callbacks cannot recursively re-enter teardown", function()
        withWindow({Id = "close_reentry", ConfirmClose = false}, function(_, window, unloads)
            local callbacks = 0
            window.OnClose = function(owner)
                callbacks += 1
                if callbacks < 3 then owner:RequestClose(true) end
            end
            assert(window:RequestClose(true))
            assert(callbacks == 1 and unloads() == 1, "reentrant close repeated callback or teardown")
        end)
    end)
    context.test("forced close can tear down an already hidden window", function()
        withWindow({Id = "close_hidden", ConfirmClose = false}, function(_, window, unloads)
            window:SetVisible(false, true)
            assert(window:RequestClose(true) and unloads() == 1, "visibility state blocked forced teardown")
        end)
    end)
    context.test("forced close overrides a pending confirmation", function()
        withWindow({Id = "force_pending", Title = "Force pending"}, function(ui, window, unloads)
            local dialog = window:RequestClose()
            assert(dialog and window.ClosePending and unloads() == 0)
            assert(window:RequestClose(true))
            assert(dialog.Destroyed and unloads() == 1 and not window.ClosePending)
        end)
    end)
    context.test("context menus cannot open through a modal backdrop", function()
        withWindow({Id = "context_modal", Title = "Context modal", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Blocked", Default = false})
            local modal = ui:Confirm({Owner = window, Title = "Modal"})
            assert(modal and ui.Popup.Active == modal and modal.Backdrop, "modal confirmation did not open")
            local record = ui.Context:Open(toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(record == nil and ui.Popup.Active == modal and not modal.Destroyed, "context menu bypassed the modal interaction gate")
            modal:Close(true)
        end)
    end)
    context.test("context menus recheck eligibility after a yielding applicability predicate", function()
        withWindow({Id = "context_yielding_modal", Title = "Context yielding modal", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Blocked", Default = false})
            local modal
            ui:RegisterContextAction("Open intervening modal", function() end, {AppliesTo = function()
                task.spawn(function()
                    task.wait()
                    modal = ui:Confirm({Owner = window, Title = "Intervening modal"})
                end)
                repeat task.wait() until modal
                return true
            end})
            local record = ui.Context:Open(toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(record == nil, "context menu opened after a yielding applicability predicate made its target ineligible")
            assert(modal and ui.Popup.Active == modal and not modal.Destroyed and modal.Backdrop, "context menu replaced the intervening modal")
            modal:Close(true)
        end)
    end)
    context.test("physical context menus respect higher-window occlusion", function()
        withWindow({Id = "context_occlusion", Title = "Context occlusion", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Blocked", Default = false})
            local upper = ui:CreateWindow({Id = "context_occluder", Title = "Occluder", Size = UDim2.fromOffset(500, 360)})
            upper.Root.Position = window.Root.Position
            upper.Root.Size = window.Root.Size
            local point = toggle.Root.AbsolutePosition + Vector2.new(2, 2)
            assert(ui:CanInteract(toggle.Root, point) == false, "fixture did not place the higher window above the context target")
            assert(ui.Context:Open(toggle, point) == nil, "physical context menu bypassed higher-window occlusion")
            upper:Destroy()
        end)
    end)
    context.test("context menu skips actions removed by an earlier applicability check", function()
        withWindow({Id = "context_removed_action", Title = "Context actions", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Value", Default = false})
            local second
            ui:RegisterContextAction("A", function() end, {AppliesTo = function()
                second:Destroy()
                return true
            end})
            second = ui:RegisterContextAction("B", function() end)
            local opened, record = pcall(ui.Context.Open, ui.Context, toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(opened and record, "removing a later context action during menu build raised an error")
            local labels = {}
            for _, child in ipairs(record.Content:FindFirstChild("Actions"):GetChildren()) do
                if child:IsA("GuiButton") then labels[child.Text] = true end
            end
            assert(labels["A"] and not labels["B"], "context menu rendered an action after it was removed")
            record:Close(true)
        end)
    end)
    context.test("context menu clears its record after an external close", function()
        withWindow({Id = "context_record", Title = "Context record", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Value", Default = false})
            local record = ui.Context:Open(toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(record and ui.Context.Record == record and ui.Context.Root == record.Root, "context menu did not retain its opened record")
            record:Close(true)
            assert(ui.Context.Record == nil and ui.Context.Root == nil, "external close left a stale context menu record")
        end)
    end)
    context.test("toasts size their body from wrapped text measurement", function()
        withWindow({Id = "toast_wrapping", Title = "Toast wrapping", ConfirmClose = false}, function(ui)
            local text = string.rep("wrapped notification body ", 18)
            local entry = ui:Notify({Text = text, Duration = 0})
            local body
            for _, child in ipairs(entry.Root:GetChildren()) do
                if child:IsA("TextLabel") and child.Text == text then body = child end
            end
            assert(body, "toast body label was not created")
            local expected = math.max(17, math.ceil(ui.Layout:MeasureWrapped(text, entry.Root.Size.X.Offset - 32, 12).Y))
            assert(body.Size.Y.Offset == expected and entry.Root.Size.Y.Offset == 52 + expected, "toast did not use its wrapped text height")
            entry:Dismiss()
        end)
    end)
    context.test("own UIScale changes dimensions but not parent-space translation", function()
        withWindow({Id = "scale_space", Size = UDim2.fromOffset(360, 260)}, function(ui)
            local frame = Instance.new("Frame")
            frame.BackgroundTransparency = 1
            frame.Size = UDim2.fromOffset(100, 100)
            frame.Position = UDim2.fromOffset(100, 100)
            frame.Parent = ui.Layer
            local scale = Instance.new("UIScale")
            scale.Scale = 1.5
            scale.Parent = frame
            task.wait()
            local before = frame.AbsolutePosition
            assert(math.abs(frame.AbsoluteSize.X - 150) < 0.01)
            frame.Position = UDim2.fromOffset(160, 160)
            task.wait()
            local delta = frame.AbsolutePosition - before
            assert(math.abs(delta.X - 60) < 0.01 and math.abs(delta.Y - 60) < 0.01, "fixture/engine coordinate spaces disagree")
        end)
    end)
    context.test("minimized windows reject drag until restored", function()
        withWindow({Id = "rolled_drag", Size = UDim2.fromOffset(360, 260)}, function(ui, window)
            window:SetMinimized(true, true)
            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 10, 10))
            assert(not window.Dragging and not ui.Input.Dragging, "minimized window accepted a drag gesture")
            window:SetMinimized(false, true)
            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 10, 10))
            assert(window.Dragging and ui.Input.Dragging, "restored window did not accept a drag gesture")
            ui.Input:_handleMoved(input(Enum.UserInputType.MouseMovement, 30, 30), false)
            ui.Runtime:Step(1)
            ui.Input:_handleEnded(input(Enum.UserInputType.MouseButton1, 30, 30), false)
            ui.Runtime:Step(1)
            assert(not window.Dragging and not window.DragMotion)
        end)
    end)
    context.test("expanding after constrained fit preserves the normal size", function()
        withWindow({Id = "expanded_normal", Size = UDim2.fromOffset(600, 600), ShowExpand = true}, function(ui, window)
            local normal = window.NormalSize
            ui.Layer.Size = UDim2.fromOffset(400, 400)
            window:Fit()
            assert(window.LogicalSize.X < normal.X and window.LogicalSize.Y < normal.Y, "fixture did not constrain the window")
            window:SetExpanded(true)
            ui.Layer.Size = UDim2.fromOffset(1000, 900)
            window:SetExpanded(false)
            assert(window.NormalSize == normal and window.LogicalSize == normal, "expanded fit overwrote the preserved normal geometry")
        end)
    end)
end

end)()
__context.test("window_polish suite runner", function() __suite_window_polish(__require("Core"), __context) end)
local __suite_search_polish = (function()
return function(Poncho, context)
    local function withUi(callback, options)
        options = options or {}
        options.Name = options.Name or "PonchoSearchPolish"
        options.ConfigNamespace = options.ConfigNamespace or "search_polish_contract"
        options.Intro = false
        options.AutoLoad = options.AutoLoad == true
        options.AutoSave = false
        options.DisableAnimations = options.DisableAnimations ~= false
        options.SessionKey = false
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function hasError(ui, needle)
        for _, detail in ipairs(ui.Errors) do
            if tostring(detail):find(needle, 1, true) then return true end
        end
        return false
    end

    context.test("fresh styles expose Poncho controls and loaded themes win", function()
        withUi(function(ui)
            assert(ui.Version == "2.1.0-rc.3")
            assert(ui.Style.CornerRadius == 14 and ui.Style.BorderIntensity == 0.65 and ui.Style.ControlBorders == false)
            assert(ui:SetAppearance("Poncho"))
            assert(ui.Style.Density == "Comfortable" and ui.Style.CornerRadius == 14 and ui.Style.BorderIntensity == 0.65 and ui.Style.ControlBorders == false)
            ui:SetStyle({ControlBorders = true})
            assert(ui.Style.ControlBorders == true)
        end, {ConfigNamespace = "search_polish_style"})

        local first = Poncho.new({Name = "PonchoSearchSavedTheme", ConfigNamespace = "search_polish_saved_theme", Intro = false, AutoLoad = false, AutoSave = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(first) end
        assert(first:SetAppearance("Graphite"))
        assert(first:SaveConfig("saved"))
        first:Unload()

        local restored = Poncho.new({Name = "PonchoSearchSavedTheme", ConfigNamespace = "search_polish_saved_theme", Profile = "saved", Appearance = "Classic", Intro = false, AutoLoad = true, AutoSave = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(restored) end
        assert(restored.Theme.Preset == "Graphite")
        restored:Unload()
    end)

    context.test("search waits for text, prioritizes names, labels locations, and focuses the matched control", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "search", Title = "Search Window"})
            local primary = window:Tab({Name = "General"})
            local named = primary:Section({Name = "Actions"}):Button({Name = "Deploy now"})
            local commands = window:Tab({Name = "Automations"})
            local deploy = commands:SubTab({Name = "Deploy"})
            local target = deploy:Section({Name = "Commands"}):Button({Name = "Publish build"})
            local enabled = deploy:Section({Name = "Conditions"}):Toggle({Name = "Enabled", Flag = "search.enabled", Default = false})
            local hidden = deploy:Section({Name = "Conditions"}):Button({Name = "Hidden command"})
            hidden:DependsOn("search.enabled")

            assert(#ui:Search("") == 0)
            assert(#ui:Search("  \t ") == 0)
            assert(ui:Search("deploy")[1] == named)
            assert(#ui:Search("hidden") == 0)
            assert(ui:FocusWidget(hidden) == false and not hidden.Root.Visible)
            assert(enabled:Get() == false)

            local palette = ui:OpenCommandPalette()
            assert(palette and palette.Root.Name == "CommandPalette")
            local input = palette.Input or palette.Content:FindFirstChild("Search")
            local list = palette.Content:FindFirstChild("Results")
            local empty = list:FindFirstChild("NoResults")
            assert(input and empty == nil and list:FindFirstChild("Result") == nil, "blank search rendered content before typing")
            assert(input.Parent == window.SearchField and not palette.Root.Visible, "blank search is still a detached floating menu")

            input.Text = "Publish build"
            task.wait()
            local row = list:FindFirstChild("Result")
            assert(row and row:FindFirstChild("Name").Text == "Publish build")
            assert(row:FindFirstChild("Location").Text == "Automations / Deploy")

            local scopeItems = target.Scope:Count()
            local gui = game:GetService("GuiService")
            local selected = gui.SelectedObject
            assert(palette:ActivateResult(1))
            ui.Runtime:Step(0)

            assert(gui.SelectedObject == selected, "pointer search forced engine selection navigation")
            assert(window.ActiveTab == commands and commands.ActiveSubTab == deploy)
            assert(#ui.Errors == 0)
            assert(target.Control:FindFirstChild("SearchFocus"))
            ui.Runtime:Step(1)
            assert(not target.Control:FindFirstChild("SearchFocus"))
            assert(ui.Runtime:Snapshot().Timers == 0 and target.Scope:Count() == scopeItems)
            assert(palette:ActivateResult(1) == false, "a stale result remained actionable after close")
        end)
    end)

    context.test("command palette toggles from an icon and keeps reduced motion still", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "palette", Title = "Palette"})
            local anchor = Instance.new("TextButton")
            anchor.Size = UDim2.fromOffset(24, 24)
            anchor.Parent = window.Root
            local icon = Instance.new("Frame")
            icon.Name = "SearchGlyph"
            icon.Size = UDim2.fromOffset(12, 12)
            icon.Parent = anchor

            local first = ui:OpenCommandPalette({Anchor = anchor, Icon = icon, Owner = window})
            assert(first and first.Owner == window and first.Anchor == anchor)
            assert(first.Root.Rotation == 0 and icon.Rotation == 0)
            assert(first.Scale.Scale == first.BaseScale)
            assert(ui:OpenCommandPalette({Anchor = anchor, Icon = icon, Owner = window}) == nil)
            assert(first.Destroyed and #ui.Popups == 0 and icon.Rotation == 0)
        end)
    end)

    context.test("search includes widget kinds and flags, then sizes to real results", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "kind_search"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local amount = section:Slider({Name = "Amount", Flag = "range.amount", Min = 0, Max = 100})
            assert(ui:Search("slider")[1] == amount, "type search missed a control whose label used another word")
            assert(ui:Search("range.amount")[1] == amount)
            local palette = ui:OpenCommandPalette()
            assert(palette.RequestedSize.Y <= 80, "blank search allocated a full empty results panel")
            local input = palette.Input or palette.Content:FindFirstChild("Search")
            input.Text = "slider"
            task.wait()
            assert(palette.RequestedSize.Y < 200 and #palette.Results == 1, "one result retained hundreds of empty pixels")
        end)
    end)
    context.test("anchored overlays convert their parent coordinate space exactly once", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "overlay_space", Size = UDim2.fromOffset(500, 360)})
            ui.PopupLayer.Position = UDim2.fromOffset(0, -58)
            local anchor = window.SearchButton
            local popup = ui.Popup:Open(window, anchor, Vector2.new(240, 96), function() end, {Align = "End", Gap = 14})
            task.wait()
            local expected = anchor.AbsolutePosition + Vector2.new(anchor.AbsoluteSize.X - popup.RequestedSize.X * popup.BaseScale, anchor.AbsoluteSize.Y + 14 * popup.BaseScale)
            assert((popup.Root.AbsolutePosition - expected).Magnitude < 1, "popup used screen coordinates as parent-local coordinates")
            ui.TooltipLayer.Position = UDim2.fromOffset(0, -32)
            ui:_ShowTooltip("Owned tooltip", anchor)
            task.wait()
            assert(ui.Tooltip.AbsolutePosition.Y >= anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y, "tooltip drifted above its anchor")
        end)
    end)
    context.test("confirmation accepts once, cancels on escape, and releases popup ownership", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "confirm_accept", Title = "Confirm"})
            local calls = 0
            local record
            record = ui:Confirm({Owner = window, Title = "Close", Text = "Unload now?", OnConfirm = function()
                assert(record.Destroyed)
                calls += 1
                ui:Unload()
            end})
            assert(record and record.Owner == window and type(record.Accept) == "function" and type(record.Cancel) == "function")
            assert(record.Backdrop and record.Backdrop.Parent == ui.PopupLayer, "confirmation has no owned modal separation")
            local center = (ui.Layer.AbsoluteSize - record.RequestedSize * record.BaseScale) / 2
            assert(math.abs(record.Root.Position.X.Offset - center.X) < 1 and math.abs(record.Root.Position.Y.Offset - center.Y) < 1, "confirmation opened in a corner instead of centered")
            local completed, accepted = pcall(record.Accept, record)
            assert(completed and accepted == true and calls == 1 and ui.Unloading)
            assert(record:Accept() == false)
        end, {ConfigNamespace = "search_polish_confirm_accept"})

        withUi(function(ui)
            local window = ui:CreateWindow({Id = "confirm_cancel", Title = "Confirm"})
            local before = #ui.Errors
            local unsafe = ui:Confirm({Owner = window, Title = "Unsafe", Text = "Callback", OnConfirm = function() error("confirm callback failure") end})
            local completed, accepted = pcall(unsafe.Accept, unsafe)
            assert(completed and accepted == true and #ui.Errors == before + 1 and hasError(ui, "confirm callback failure"))

            local cancels = 0
            for _ = 1, 3 do
                local record = ui:Confirm({Owner = window, Title = "Cancel", Text = "Keep", OnCancel = function() cancels += 1 end})
                assert(record:Cancel() == true and record.Destroyed)
            end
            local escape = ui:Confirm({Owner = window, Title = "Escape", Text = "Keep", OnCancel = function() cancels += 1 end})
            ui.Input.Began:Fire({KeyCode = Enum.KeyCode.Escape})
            assert(escape.Destroyed and cancels == 4 and #ui.Popups == 0)
            assert(ui.Runtime:Snapshot().Timers == 0)
        end, {ConfigNamespace = "search_polish_confirm_cancel"})
    end)
end

end)()
__context.test("search_polish suite runner", function() __suite_search_polish(__require("Core"), __context) end)
local __suite_style_polish = (function()
return function(Poncho, context)
    local function withUi(callback)
        local ui = Poncho.new({Name = "PonchoStylePolish", ConfigNamespace = "style_polish", SessionKey = false, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true})
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end
    context.test("transparent toggles never carry a second outlined wrapper", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "controls"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local toggle = section:Toggle({Name = "Toggle", Default = false})
            assert(toggle.Control.BackgroundTransparency == 1)
            assert(toggle.Control:FindFirstChildOfClass("UIStroke") == nil, "toggle still has the phantom wrapper outline")
            local button = section:Button({Name = "Button"})
            local border = button.Control:FindFirstChildOfClass("UIStroke")
            assert(not border or border.Transparency == 1, "ordinary buttons still have unrequested outlines")
        end)
    end)
    context.test("control outlines remain an explicit developer option", function()
        withUi(function(ui)
            ui:SetStyle({ControlBorders = true})
            local section = ui:CreateWindow({Id = "borders"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local button = section:Button({Name = "Outlined"})
            local stroke = button.Control:FindFirstChildOfClass("UIStroke")
            assert(stroke and stroke.Transparency < 1)
            ui:SetStyle({ControlBorders = false})
            assert(stroke.Transparency == 1, "style update did not remove control outlines")
            ui:SetStyle({ControlBorders = true})
            assert(stroke.Transparency < 1)
        end)
    end)
    context.test("Poncho is neutral with semantic colors and bubbly reduced-motion controls", function()
        withUi(function(ui)
            assert(ui.Theme:SetPreset("Poncho", true))
            local accent, rain = ui.Theme:Get("Accent"), ui.Theme:Get("Rain")
            assert(accent.R == accent.G and accent.G == accent.B and rain.R == rain.G and rain.G == rain.B)
            assert(ui.Theme:Get("Error").R > ui.Theme:Get("Error").G and ui.Theme:Get("Success").G > ui.Theme:Get("Success").R)
            ui:SetStyle({CornerRadius = 14})
            local section = ui:CreateWindow({Id = "bubble"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local button = section:Button({Name = "Bubbly"})
            local radius = button.Control:FindFirstChildOfClass("UICorner").CornerRadius.Offset
            assert(radius >= 10, "bubbly control corner radius is not applied")
            local motion = button.Control:FindFirstChild("ButtonMotion")
            assert(motion and motion.Scale == 1, "reduced motion changed the button's baseline scale")
            assert(ui.Runtime:Snapshot().Jobs == 0, "reduced-motion construction scheduled control animation")
        end)
    end)
    context.test("binding edits do not rescan unrelated theme subscriptions", function()
        withUi(function(ui)
            local target = Instance.new("Frame")
            target.Parent = ui.Layer
            ui.Theme:Bind(target, "Accent", "BackgroundColor3")
            local originals, probes = {}, 0
            for index, binding in ipairs(ui.Theme.Bindings) do
                originals[index] = binding
                ui.Theme.Bindings[index] = setmetatable({}, {__index = function(_, key)
                    if key == "Instance" then probes += 1 end
                    return binding[key]
                end})
            end
            local ok, detail = xpcall(function()
                ui.Theme:Bind(target, "Info", "BackgroundColor3")
                ui.Theme:Override(target, "BackgroundColor3", ui.Theme:Get("TextStrong"), true)
                assert(probes <= 2, "theme bind/override scanned unrelated subscriptions: " .. probes)
            end, debug.traceback)
            for index, binding in ipairs(originals) do ui.Theme.Bindings[index] = binding end
            assert(ok, detail)
        end)
    end)
    context.test("disabled controls cannot masquerade as enabled actions", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "disabled_style"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local toggle = section:Toggle({Name = "Disabled", Default = true, Disabled = true})
            local track = toggle.Control:FindFirstChild("Track")
            local knob = track:FindFirstChild("Knob")
            assert(track.BackgroundColor3 ~= ui.Theme:Get("Accent"), "disabled on-state still looks active")
            assert(knob.BackgroundColor3 == ui.Theme:Get("TextDisabled"))
            local button = section:Button({Name = "Disabled action", Disabled = true})
            assert(button.Control.TextColor3 == ui.Theme:Get("TextDisabled"), "disabled action retained enabled text")
            button:SetEnabled(true)
            toggle:SetEnabled(true)
            assert(button.Control.TextColor3 == ui.Theme:Get("TextStrong") and track.BackgroundColor3 == ui.Theme:Get("Accent"))
        end)
    end)
    context.test("binding badges have unpadded space instead of a hidden two-pixel slot", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "badge_space"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local toggle = section:Toggle({Name = "Bound", Keybind = Enum.KeyCode.F6})
            local padding = toggle.Control:FindFirstChildOfClass("UIPadding")
            assert(padding and padding.PaddingLeft.Offset == 0 and padding.PaddingRight.Offset == 0, "text padding squeezed the native binding badge")
            local badge = toggle.Control:FindFirstChild("BindingBadge")
            assert(badge and badge.Text == "F6")
        end)
    end)
    context.test("text entry uses an inset surface distinct from an action button", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "field_surface"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local text = section:Input({Name = "Editable", Default = "Edit me"})
            local button = section:Button({Name = "Action"})
            assert(text.Control.BackgroundColor3 == ui.Theme:Get("Window"))
            assert(text.Control.BackgroundColor3 ~= button.Control.BackgroundColor3, "text entry still looks like a command")
        end)
    end)
    context.test("hidden settings do not keep a frame update loop alive", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "settings_idle"})
            local main = window:Tab({Name = "Main"})
            local settingsTab = window:Tab({Name = "Settings"})
            ui:CreateSettings(settingsTab)
            main:Select(true)
            task.wait()
            assert(ui.Runtime:Snapshot().FrameTasks == 0, "hidden settings retained a per-frame diagnostics callback")
            settingsTab:Select(true)
            task.wait()
            assert(ui.Runtime:Snapshot().Timers == 1, "visible diagnostics did not schedule their slow refresh: " .. ui.Runtime:Snapshot().Timers .. ", frames=" .. ui.Runtime:Snapshot().FrameTasks .. ", visible=" .. tostring(settingsTab.Page.Visible) .. ", root=" .. tostring(window.Root.Visible))
            main:Select(true)
            task.wait()
            assert(ui.Runtime:Snapshot().Timers == 0, "hidden diagnostics kept their refresh timer")
        end)
    end)
    context.test("settings reuse the common cancellable confirmation dialog", function()
        withUi(function(ui)
            local tab = ui:CreateWindow({Id = "settings_confirm"}):Tab({Name = "Settings"})
            local settings = ui:CreateSettings(tab)
            assert(settings.Reset:Activate())
            task.wait()
            local dialog = ui.Popup.Active
            assert(dialog and type(dialog.Accept) == "function" and type(dialog.Cancel) == "function", "settings still own a duplicate ad-hoc prompt")
            dialog:Cancel()
            assert(not ui.Unloading)
        end)
    end)
    context.test("indexed theme cleanup preserves unrelated and replacement bindings", function()
        withUi(function(ui)
            local theme = ui.Theme
            local baseline = #theme.Bindings
            local root = Instance.new("Frame")
            root.Parent = ui.Layer
            local one, two, outside = Instance.new("Frame"), Instance.new("Frame"), Instance.new("Frame")
            one.Parent, two.Parent, outside.Parent = root, root, ui.Layer
            local original = theme:Bind(one, "Accent", "BackgroundColor3")
            assert(theme:Bind(one, "Info", "BackgroundColor3") == original)
            local removed = theme:Bind(two, "Accent", "BackgroundColor3")
            local survivor = theme:Bind(outside, "Accent", "BackgroundColor3")
            assert(#theme.Bindings == baseline + 3)
            removed:Disconnect()
            theme:UnbindTree(root)
            assert(#theme.Bindings == baseline + 1 and survivor.Connected)
            assert(not original.Connected and not removed.Connected)
            local rebound = theme:Bind(one, "Accent", "BackgroundColor3")
            assert(rebound ~= original and rebound.Connected)
            rebound:Disconnect()
            survivor:Disconnect()
            assert(#theme.Bindings == baseline)
        end)
    end)
end

end)()
__context.test("style_polish suite runner", function() __suite_style_polish(__require("Core"), __context) end)
local __suite_radial_picker = (function()
return function(Poncho, context)
    local serial = 0

    local function close(ui, detail)
        local ok, unloadDetail = xpcall(function()
            ui:Unload()
        end, debug.traceback)
        if not ok then
            error(unloadDetail, 0)
        end
        if detail then
            error(detail, 0)
        end
    end

    local function withPicker(label, callback, extra)
        serial += 1
        local options = {
            Name = "PonchoRadialPicker" .. serial,
            ConfigFolder = "PonchoContract",
            ConfigNamespace = "radial_picker_" .. label .. "_" .. serial,
            AutoLoad = false,
            AutoSave = false,
            Intro = false,
            DisableAnimations = true,
        }
        for key, value in pairs(extra or {}) do
            options[key] = value
        end
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow({Title = "Radial picker", Size = UDim2.fromOffset(440, 500)})
        local picker = window:Tab({Name = "Controls"}):Section({Name = "Color"}):ColorPicker({Name = "Accent", Flag = "accent", Default = "#336699"})
        local ok, detail = xpcall(function()
            callback(ui, picker)
        end, debug.traceback)
        close(ui, ok and nil or detail)
    end

    local function near(actual, expected, label)
        assert(math.abs(actual - expected) < 0.015, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end

    context.test("radial color picker uses shared HSV and wheel point setters", function()
        withPicker("seams", function(ui, picker)
            assert(picker:Set(Color3.fromRGB(64, 128, 192)) == true, "Color3 setter stopped working")
            local colorValue = picker:Get()
            near(colorValue.R, 64 / 255, "Color3 red")
            near(colorValue.A, 1, "Color3 alpha")
            assert(picker:Set({R = 0.2, G = 0.4, B = 0.6, A = 0.25}) == true, "RGBA setter stopped working")
            near(picker:Get().A, 0.25, "RGBA alpha")

            local record = picker:Open()
            assert(record and record.Opened, "color picker did not open")
            local wheel = record.Content:FindFirstChild("HueWheel")
            assert(wheel and wheel.ClipsDescendants and wheel:FindFirstChildOfClass("UICorner"), "picker did not build a clipped round hue wheel")

            assert(picker:SetHSV(0, 1, 1, 0.35) == true, "SetHSV did not accept a valid HSV color")
            local first = picker:Get()
            near(first.R, 1, "SetHSV red")
            near(first.G, 0, "SetHSV green")
            near(first.B, 0, "SetHSV blue")
            near(first.A, 0.35, "SetHSV alpha")

            local center = wheel.AbsolutePosition + wheel.AbsoluteSize / 2
            assert(picker:SetWheelPoint(center) == true, "SetWheelPoint did not accept the wheel center")
            local neutral = picker:Get()
            near(neutral.R, neutral.G, "wheel center red/green")
            near(neutral.G, neutral.B, "wheel center green/blue")
            near(neutral.A, 0.35, "wheel center preserves alpha")

            local right = wheel.AbsolutePosition + Vector2.new(wheel.AbsoluteSize.X, wheel.AbsoluteSize.Y / 2)
            assert(picker:SetWheelPoint(right) == true, "SetWheelPoint did not accept the wheel edge")
            local red = picker:Get()
            assert(red.R > 0.98 and red.G < 0.03 and red.B < 0.03, "wheel edge did not map to saturated red")
            assert(picker:GetColor() == Color3.new(red.R, red.G, red.B), "GetColor stopped reflecting normalized picker state")
            assert(ui:GetFlag("accent").A == red.A, "picker flag did not retain normalized alpha")
        end)
    end)

    context.test("radial picker registers its embedded wheel through its captured adapter", function()
        withPicker("asset", function(_, picker)
            local adapter = picker.Adapter
            local folders = {}
            local writes = {}
            local originalFolder = adapter.Functions.makefolder
            local originalWrite = adapter.Functions.writefile
            adapter.Functions.makefolder = function(path)
                folders[#folders + 1] = path
                return originalFolder(path)
            end
            adapter.Functions.writefile = function(path, bytes)
                writes[#writes + 1] = {Path = path, Bytes = bytes}
                return originalWrite(path, bytes)
            end
            adapter.Functions.getcustomasset = function(path)
                assert(path == "Poncho/assets/color-wheel.png", "wheel requested an unexpected asset path")
                return "rbxasset://poncho-color-wheel"
            end

            local record = picker:Open()
            local wheel = record and record.Content:FindFirstChild("HueWheel")
            local image = wheel and wheel:FindFirstChild("WheelImage")
            assert(image and image.Image == "rbxasset://poncho-color-wheel", "registered wheel asset was not rendered")
            assert(#folders >= 2 and folders[1] == "Poncho" and folders[2] == "Poncho/assets", "wheel asset did not create only its Poncho asset folders")
            assert(#writes == 1 and writes[1].Path == "Poncho/assets/color-wheel.png", "wheel asset was not written once to its owned path")
            assert(writes[1].Bytes:sub(1, 8) == "\137PNG\r\n\26\n", "wheel asset was not decoded PNG data")
        end)
    end)

    context.test("radial picker keeps working when local wheel assets are unavailable", function()
        withPicker("fallback", function(_, picker)
            picker.Adapter.Functions.getcustomasset = nil
            local record = picker:Open()
            assert(record and record.Opened, "color picker did not open without local assets")
            local wheel = record.Content:FindFirstChild("HueWheel")
            assert(wheel and wheel:FindFirstChild("WheelFallback"), "missing asset did not select the procedural wheel fallback")
            assert(type(picker.WheelAssetError) == "string" and picker.WheelAssetError:find("unavailable", 1, true), "missing asset did not expose its unavailable reason")
            assert(picker:SetHSV(0.5, 0.8, 0.7, 0.4) == true, "fallback picker did not retain HSV controls")
            local value = picker:Get()
            near(value.A, 0.4, "fallback alpha")
        end)
    end)

    context.test("radial picker preserves saturation while value is black", function()
        withPicker("black_value", function(_, picker)
            assert(picker:SetHSV(0.28, 0.74, 1, 0.8, true))
            assert(picker:SetHSV(0.28, 0.74, 0, 0.8, true))
            local hue, saturation, value = picker:_HSV()
            near(hue, 0.28, "black value hue")
            near(saturation, 0.74, "black value saturation")
            near(value, 0, "black value")
            assert(picker:SetHSV(hue, saturation, 1, 0.8, true))
            local restored = picker:GetColor()
            assert(restored.G > restored.R and restored.B < restored.G, "restoring value lost the selected saturated hue")
        end)
    end)

    context.test("radial picker exposes an immediate hex field and commits valid hex", function()
        withPicker("hex_entry", function(ui, picker)
            assert(picker:Set({R = 0.2, G = 0.4, B = 0.6, A = 0.25}) == true, "picker did not accept the alpha fixture")
            local record = picker:Open()
            local hex = record.Content:FindFirstChild("Hex")
            local status = record.Content:FindFirstChild("PickerStatus")
            local precise = record.Content:FindFirstChild("PreciseEntryButton")
            assert(hex and hex.Visible and hex.Parent == record.Content, "hex entry is hidden behind precise controls")
            assert(hex.PlaceholderText == "#RGB or #RRGGBB", "hex entry does not explain its accepted format")
            assert(hex.Text == "#336699", "hex entry did not show the current color")
            assert(status and status.Position.Y.Offset + status.Size.Y.Offset <= record.RequestedSize.Y - 16, "hex status spills below the collapsed popup")
            assert(precise, "picker did not retain optional RGB and alpha controls")
            picker.PreciseExpanded = true
            record = picker:Open()
            hex = record.Content:FindFirstChild("Hex")
            status = record.Content:FindFirstChild("PickerStatus")
            assert(hex and hex.Visible and status and status.Position.Y.Offset + status.Size.Y.Offset <= record.RequestedSize.Y - 16, "expanded hex popup is missing its visible field or clipped status")
            hex.Text = "#F80"
            hex:CaptureFocus()
            task.wait()
            hex:ReleaseFocus(false)
            task.wait()
            local value = picker:Get()
            near(value.R, 1, "hex commit red")
            near(value.G, 136 / 255, "hex commit green")
            near(value.B, 0, "hex commit blue")
            near(value.A, 0.25, "hex commit preserves alpha")
            near(ui:GetFlag("accent").A, 0.25, "hex commit did not synchronize the picker flag")
            assert(hex.Text == "#FF8800", "hex commit did not normalize the visible value")
            hex.Text = "#123456"
            hex:CaptureFocus()
            task.wait()
            hex:ReleaseFocus(false)
            task.wait()
            value = picker:Get()
            near(value.R, 18 / 255, "six-digit hex commit red")
            near(value.G, 52 / 255, "six-digit hex commit green")
            near(value.B, 86 / 255, "six-digit hex commit blue")
            near(value.A, 0.25, "six-digit hex commit preserves alpha")
            assert(hex.Text == "#123456", "six-digit hex commit did not retain its normalized value")
        end)
    end)

    context.test("radial picker rejects invalid immediate hex without changing state", function()
        withPicker("invalid_hex", function(_, picker)
            assert(picker:Set({R = 0.2, G = 0.4, B = 0.6, A = 0.25}) == true, "picker did not accept the invalid fixture")
            local record = picker:Open()
            local hex = record.Content:FindFirstChild("Hex")
            local status = record.Content:FindFirstChild("PickerStatus")
            assert(hex and hex.Visible and hex.Parent == record.Content and status and status.Visible, "immediate hex entry is not visible")
            hex.Text = "#GGGGGG"
            hex:CaptureFocus()
            task.wait()
            hex:ReleaseFocus(false)
            task.wait()
            local value = picker:Get()
            near(value.R, 0.2, "invalid hex changed red")
            near(value.G, 0.4, "invalid hex changed green")
            near(value.B, 0.6, "invalid hex changed blue")
            near(value.A, 0.25, "invalid hex changed alpha")
            assert(hex.Text == "#GGGGGG", "invalid hex was erased before it could be corrected")
            assert(status.Visible and status.Text == "Enter #RGB or #RRGGBB", "invalid hex feedback is hidden while editing")
        end)
    end)

    context.test("radial picker retries a transient embedded wheel registration failure", function()
        local ColorWheel = assert(context.modules.ColorWheel, "ColorWheel module was not preloaded by the native contract context")
        local attempts = 0
        local adapter = {
            Has = function(_, name) return name == "getcustomasset" end,
            Call = function(_, name)
                assert(name == "makefolder" or name == "writefile", "unexpected adapter call")
                return true
            end,
            Asset = function(_, assetPath)
                attempts += 1
                assert(assetPath == "Poncho/assets/color-wheel.png", "wheel retried an unexpected asset path")
                if attempts == 1 then return false, "temporary registration failure" end
                return true, "rbxasset://poncho-color-wheel"
            end,
        }
        local first = ColorWheel.Asset(adapter)
        assert(first == false, "transient registration failure unexpectedly succeeded")
        local second, asset = ColorWheel.Asset(adapter)
        assert(second and asset == "rbxasset://poncho-color-wheel" and attempts == 2, "wheel registration failure was cached instead of retried")
    end)
end

end)()
__context.test("radial_picker suite runner", function() __suite_radial_picker(__require("Core"), __context) end)
local __suite_widget_ux = (function()
return function(Poncho, context)
    local serial = 0

    local function withUI(callback)
        serial += 1
        local ui = Poncho.new({
            Name = "PonchoWidgetUX",
            ConfigNamespace = "widget_ux_" .. tostring(serial),
            AutoLoad = false,
            AutoSave = false,
            Intro = false,
            DisableAnimations = true,
            SessionKey = false,
        })
        if context.prepare then context.prepare(ui) end
        local section = ui:CreateWindow({Id = "widget_ux_" .. tostring(serial)}):Tab({Name = "Main"}):Section({Name = "Controls"})
        local ok, detail = xpcall(function()
            callback(ui, section)
        end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function sameColor(actual, expected, label)
        assert(math.abs(actual.R - expected.R) < 0.001 and math.abs(actual.G - expected.G) < 0.001 and math.abs(actual.B - expected.B) < 0.001, label)
    end

    context.test("tooltips use an explicit info affordance and refresh in place", function()
        withUI(function(ui, section)
            local label = section:Label({Name = "Context", Text = "Details", Tooltip = "Before"})
            local info = label.Info
            assert(info and info.Visible and info ~= label.Root, "tooltip did not create a visible info affordance")
            assert(label.ControlContainer.Size.X.Offset <= -20, "info affordance overlaps label content")
            ui:_ShowTooltip("Before", info)
            label:SetTooltip("After")
            assert(ui.Tooltip.Visible and ui.Tooltip.Text == "After" and ui.TooltipAnchor == info, "SetTooltip did not refresh the active info tooltip")
            label:SetTooltip(nil)
            assert(not info.Visible and not ui.Tooltip.Visible, "clearing tooltip did not hide the info affordance")
        end)
    end)

    context.test("sliders update values immediately and return their thumb after cancellation", function()
        withUI(function(ui, section)
            local changes = 0
            local slider = section:Slider({Name = "Amount", Min = 0, Max = 100, Default = 0, Callback = function() changes += 1 end})
            local bar = slider.Root:FindFirstChild("SliderBar", true)
            local thumb = slider.Root:FindFirstChild("Thumb", true)
            local scale = thumb and thumb:FindFirstChild("DragScale")
            assert(scale and scale.Scale == 1, "slider did not provide a resting thumb scale")
            slider:_SetDragging(true)
            assert(scale.Scale > 1, "slider thumb did not grow during a drag")
            assert(slider:SetFromPosition(Vector2.new(bar.AbsolutePosition.X + bar.AbsoluteSize.X * 0.75, bar.AbsolutePosition.Y)))
            assert(slider:Get() > slider.Min and changes == 1, "slider callback lagged behind its value")
            slider:SetEnabled(false)
            assert(scale.Scale == 1, "disabling a slider did not restore its thumb")
            ui.CanInteract = function() return false end
            assert(not slider:_CanInteract(bar, bar.AbsolutePosition), "widget interaction guard ignored occlusion")
        end)
    end)

    context.test("timed buttons use a warm themed wash with a contrasting caption and reset", function()
        withUI(function(ui, section)
            local calls = 0
            local button = section:Button({Name = "Hold", HoldDuration = 0.2, Callback = function() calls += 1 end})
            local wash = button.Control:FindFirstChild("HoldWash")
            local caption = button.Control:FindFirstChild("HoldCaption")
            local sandy = Color3.fromRGB(255, 239, 205)
            local strong = Color3.fromRGB(235, 79, 100)
            local contrast = Color3.fromRGB(26, 21, 16)
            sameColor(ui.Theme:Get("AccentWarm"), Color3.fromRGB(242, 223, 192), "default hold theme is not the requested sandy pastel")
            assert(ui:SetTheme({Accent = strong, AccentWarm = sandy, Window = contrast}, true), "fixture theme was rejected")
            assert(wash and wash.Size.X.Scale == 0, "timed button did not provide an empty hold wash")
            assert(wash.ClipsDescendants, "hold wash can render its contrast label past the completed area")
            sameColor(wash.BackgroundColor3, sandy, "hold wash ignored the warm pastel theme role")
            assert(wash.BackgroundTransparency <= 0.35, "hold wash is too transparent to read")
            assert(button:Activate(0.19) == false and calls == 0, "short programmatic hold activated")
            ui.CanInteract = function() return false end
            assert(button:Activate(0.2) == true and calls == 1, "programmatic activation was blocked by pointer occlusion")
            assert(button:_BeginHold(), "timed button did not begin a hold")
            ui.Runtime:Step(0.1)
            assert(wash.Size.X.Scale > 0 and wash.Size.X.Scale < 1, "hold wash did not advance during the duration")
            local glow = button.Control:FindFirstChild("HoldGlow")
            local halo = button.Control:FindFirstChild("HoldHalo")
            local fillCaption = wash:FindFirstChild("HoldWashCaption")
            assert(glow and glow.Visible and halo and halo.Transparency < 1, "hold has no luminous leading edge or glow")
            assert(caption and fillCaption, "hold fill can obscure its action label")
            sameColor(caption.TextColor3, ui.Theme:Get("TextStrong"), "hold base caption lost contrast before completion")
            sameColor(fillCaption.TextColor3, contrast, "hold fill does not provide a contrasting label")
            button:_CancelHold()
            assert(wash.Size.X.Scale == 0, "cancelling a hold did not reset its wash")
            sameColor(caption.TextColor3, ui.Theme:Get("TextStrong"), "cancelled hold did not restore its label color")
            assert(button:_BeginHold(), "timed button could not restart after cancellation")
            ui.Runtime:Step(0.1)
            button:SetEnabled(false)
            assert(wash.Size.X.Scale == 0 and calls == 1, "cancelling a hold did not reset its wash")
            sameColor(caption.TextColor3, ui.Theme:Get("TextDisabled"), "disabled hold did not restore its disabled label color")
        end)
    end)

    context.test("silent Always keybind setup preserves active state without activation callbacks", function()
        withUI(function(_, section)
            local constructedCallbacks, constructedSignals = 0, 0
            local constructed = section:Keybind({Name = "Constructed always", Default = "K", Mode = "Always", Callback = function() constructedCallbacks += 1 end})
            constructed.Activated:Connect(function() constructedSignals += 1 end)
            assert(constructed.Active, "silent Always construction did not retain active state")
            task.wait()
            task.wait()
            assert(constructedCallbacks == 0 and constructedSignals == 0, "silent Always construction dispatched activation")

            local callbacks, signals = 0, 0
            local binding = section:Keybind({Name = "Updated always", Default = "K", Mode = "Disabled", Callback = function() callbacks += 1 end})
            binding.Activated:Connect(function() signals += 1 end)
            assert(binding:SetMode("Always", true) and binding.Active, "silent SetMode did not retain Always state")
            task.wait()
            task.wait()
            assert(callbacks == 0 and signals == 0, "silent SetMode dispatched initial Always activation")
            assert(binding:SetKeybind(Enum.KeyCode.J, true) and binding.Active, "silent SetKeybind did not retain Always state")
            task.wait()
            task.wait()
            assert(callbacks == 0 and signals == 0, "silent SetKeybind dispatched initial Always activation")
            assert(binding:SetMode("Disabled", true))
            assert(binding:SetMode("Always") and binding.Active, "non-silent SetMode did not activate Always state")
            task.wait()
            task.wait()
            assert(callbacks == 1 and signals == 1, "non-silent initial Always activation was suppressed")
        end)
    end)

    context.test("binding capture rejects the engine zero key without relying on its name", function()
        withUI(function(ui, section)
            local none
            for _, key in ipairs(Enum.KeyCode:GetEnumItems()) do if key.Value == 0 then none = key; break end end
            assert(none and ui.Input:Parse(none) == nil, "zero key became a usable binding")
            local binding = section:Keybind({Name = "Capture", Default = "K"})
            local token = binding:Capture()
            assert(token and binding.Capturing, "binding capture did not open")
            ui.Input:_handleBegan({UserInputType = Enum.UserInputType.Keyboard, KeyCode = none}, false)
            assert(binding.Capturing, "zero key completed capture")
            token:Cancel()
            assert(not binding.Capturing and binding:GetBinding() == Enum.KeyCode.K, "cancelled capture lost its prior binding")
        end)
    end)

    context.test("dropdowns unfold from their fields without unrequested search chrome", function()
        withUI(function(ui, section)
            local dropdown = section:Dropdown({Name = "Mode", Options = {"One", "Two"}, Default = "One"})
            task.wait()
            local record = dropdown:Open()
            assert(record and record.Attached and record.RevealFrom == "Top" and record.Gap == 0, "dropdown did not request an attached top reveal")
            assert(math.abs(record.RequestedSize.X - dropdown.Control.AbsoluteSize.X / ui.Style.Scale) < 0.01, "dropdown width did not match its field")
            assert(record.Content:FindFirstChild("Search") == nil and record.Content:FindFirstChild("DropdownHeader") == nil, "plain dropdown added extra chrome")
            dropdown:Close()
            local searchable = section:Dropdown({Name = "Filter", Options = {"One", "Two"}, Default = "One", Search = true})
            local searchableRecord = searchable:Open()
            assert(searchableRecord.Content:FindFirstChild("Search"), "searchable dropdown omitted its requested search field")
        end)
    end)
end

end)()
__context.test("widget_ux suite runner", function() __suite_widget_ux(__require("Core"), __context) end)
local __suite_extras = (function()
return function(Poncho, context)
    local function withUi(callback)
        local ui = Poncho.new({Name = "PonchoExtras", ConfigNamespace = "extras_contract", Intro = false, AutoLoad = false, AutoSave = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("cursor covers the visible interface and restores native state on hide", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local watermark = Extras.Watermark(ui, {Brand = "Poncho", Version = "2.1", Position = "BottomRight"})
            local cursor = Extras.Cursor(ui, {Target = watermark.Root})
            assert(cursor.Root and cursor.Root:IsDescendantOf(ui.Layer))
            assert(watermark.Root and watermark.Root:IsDescendantOf(ui.Layer))
            assert(watermark.Label.Text:find("Poncho", 1, true) and watermark.Label.Text:find("2.1", 1, true))
            local input = game:GetService("UserInputService")
            local previousIcon = input.MouseIconEnabled
            ui.Owner:Give(function() input.MouseIconEnabled = previousIcon end)
            input.MouseIconEnabled = true
            local outsideControl = ui.Layer.AbsolutePosition + Vector2.new(24, 24)
            assert(cursor:Update(outsideControl) == true and cursor.Root.Visible and input.MouseIconEnabled == false, "cursor did not cover visible interface space outside owned controls")
            ui:SetVisible(false)
            task.wait()
            assert(not cursor.Root.Visible and input.MouseIconEnabled == true, "library hide did not restore the native icon")
            ui:SetVisible(true)
            task.wait()
            assert(cursor:Update(outsideControl) == true and input.MouseIconEnabled == false)
            assert(cursor:SetVisible(false) == true and not cursor.Root.Visible and input.MouseIconEnabled == true)
            assert(watermark:SetText("Offline") == true and watermark.Label.Text == "Offline")
            cursor:Destroy()
            watermark:Destroy()
            assert(cursor.Root.Parent == nil and watermark.Root.Parent == nil)
        end)
    end)

    context.test("keybind overlay renders registered key mode and state without unbound widgets", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local section = ui:CreateWindow({Id = "bindings"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local toggle = section:Toggle({Name = "Overlay toggle", Default = false, Keybind = Enum.KeyCode.G, Mode = "Toggle"})
            local bind = section:Keybind({Name = "Always preview", Default = Enum.KeyCode.H, Mode = "Always"})
            section:Keybind({Name = "Unbound", Default = "None", Mode = "Toggle"})
            local overlay = Extras.KeybindList(ui, {})
            local rows = overlay:Snapshot()
            assert(#rows == 2, "inactive unbound controls appeared in the overlay")
            local byName = {}
            for _, row in ipairs(rows) do byName[row.Name] = row end
            assert(byName["Overlay toggle"].Key == "G" and byName["Overlay toggle"].Mode == "Toggle" and not byName["Overlay toggle"].Active, "inactive toggle binding details were not displayed")
            assert(byName["Always preview"].Key == "H" and byName["Always preview"].Mode == "Always" and byName["Always preview"].Active == bind.Active, "Always binding state was not displayed")
            local toggleRow = overlay.Body:FindFirstChild("Overlay toggle")
            assert(toggleRow and toggleRow:FindFirstChild("Key").Text == "G" and toggleRow:FindFirstChild("Mode").Text == "TOGGLE" and toggleRow:FindFirstChild("State").Text == "OFF", "inactive row did not render separate key mode and state information")
            local alwaysRow = overlay.Body:FindFirstChild("Always preview")
            assert(alwaysRow and alwaysRow:FindFirstChild("Key").Text == "H" and alwaysRow:FindFirstChild("Mode").Text == "ALWAYS" and alwaysRow:FindFirstChild("State").Text == "ON", "active row did not render separate key mode and state information")
            overlay:SetVisible(false)
            bind:Destroy()
            overlay:SetVisible(true)
            assert(#overlay:Snapshot() == 1 and not overlay.Body:FindFirstChild("Always preview"), "re-enabling the overlay displayed a destroyed binding until its next poll")
            overlay:Destroy()
        end)
    end)

    context.test("floating overlays yield space to large windows instead of covering content", function()
        withUi(function(ui)
            ui.Layer.Size = UDim2.fromOffset(1280, 900)
            workspace.CurrentCamera.ViewportSize = Vector2.new(1280, 900)
            local window = ui:CreateWindow({Id = "overlay-collision", Size = UDim2.fromOffset(900, 780)})
            local section = window:Tab({Name = "Main"}):Section({Name = "Bindings"})
            for index, key in ipairs({Enum.KeyCode.A, Enum.KeyCode.B, Enum.KeyCode.C, Enum.KeyCode.D, Enum.KeyCode.E, Enum.KeyCode.F, Enum.KeyCode.G, Enum.KeyCode.H}) do
                section:Keybind({Name = "Binding " .. index, Default = key, Mode = "Toggle"})
            end
            local function bounds(root)
                local point, size = root.AbsolutePosition, root.AbsoluteSize
                return {left = point.X, top = point.Y, right = point.X + size.X, bottom = point.Y + size.Y}
            end
            local function overlaps(left, right)
                return left.left < right.right and right.left < left.right and left.top < right.bottom and right.top < left.bottom
            end
            local keybinds = ui:CreateKeybindList({Position = "TopRight", Parent = window.Root})
            local watermark = ui:CreateWatermark({Position = "BottomLeft", Parent = window.Root})
            assert(keybinds.Root.Parent == ui.Layer and watermark.Root.Parent == ui.Layer, "floating extras escaped the collision-managed screen layer")
            local validPosition = watermark.Position
            local accepted, reason = watermark:SetPosition("not-a-position")
            assert(not accepted and reason == "unknown position" and watermark.Position == validPosition and watermark.Root.Visible, "invalid position changed the visible watermark")
            local main = bounds(ui.Windows[1].Root)
            assert(#keybinds:Snapshot() == 8, "collision fallback hid binding data")
            assert(keybinds.PlacementBlocked and not keybinds.Root.Visible, "crowded keybind overlay covered the main window")
            assert(not overlaps(main, bounds(watermark.Root)), "watermark overlaps the main window")
            window.Root.Size = UDim2.fromOffset(540, 500)
            task.wait()
            assert(not keybinds.PlacementBlocked and keybinds.Root.Visible, "floating panel did not reclaim space after the main window resized")
            main = bounds(window.Root)
            assert(not overlaps(main, bounds(keybinds.Root)), "keybind overlay overlaps the resized main window")
            window.Root.Position = UDim2.fromOffset(0, 480)
            task.wait()
            main = bounds(window.Root)
            assert(watermark.Root.Visible and not overlaps(main, bounds(watermark.Root)), "watermark did not move clear when the main window moved over it")
            local toast = ui:Notify({Title = "Usable notice", Text = "This toast should stay in the open rail."})
            task.wait()
            local toastRect = bounds(toast.Root)
            assert(toast.Root.Visible and toastRect.left >= 0 and toastRect.top >= 0 and toastRect.right <= 1280 and toastRect.bottom <= 900, "toast is not fully on-screen")
            assert(not overlaps(main, toastRect), "toast overlaps the main window")
            assert(not keybinds.Root.Visible or not overlaps(bounds(keybinds.Root), toastRect), "toast overlaps the keybind overlay")
            assert(not overlaps(bounds(watermark.Root), toastRect), "toast overlaps the watermark")
            toast:Dismiss()
            window.Root.Position = UDim2.fromOffset(0, 0)
            window.Root.Size = UDim2.fromOffset(1280, 900)
            local delayed = ui:Notify({Title = "Waiting for room", Text = "This toast should return when space opens.", Duration = 2})
            ui.Runtime:Step(5)
            assert(ui.Toast.PlacementBlocked and not delayed.Root.Visible and delayed.Remaining == 2, "toast did not wait safely while the main window occupied the viewport")
            window.Root.Size = UDim2.fromOffset(540, 500)
            window.Root.Position = UDim2.fromOffset(0, 480)
            task.wait()
            assert(delayed.Root.Visible and not overlaps(bounds(window.Root), bounds(delayed.Root)) and delayed.Remaining == 2, "toast did not reappear with its timer preserved when space opened")
            delayed:Dismiss()
            keybinds:Destroy()
            watermark:Destroy()
        end)
    end)

    context.test("invalid initial floating positions fail closed and can be corrected", function()
        withUi(function(ui)
            local watermark = ui:CreateWatermark({Position = "invalid"})
            assert(watermark.PlacementBlocked and not watermark.Root.Visible, "invalid watermark placement leaked to the screen origin")
            assert(watermark:SetPosition("TopRight") and watermark.Root.Visible, "watermark did not recover from an invalid initial position")
            local section = ui:CreateWindow({Id = "invalid-overlay-position"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            section:Keybind({Name = "Visible binding", Default = Enum.KeyCode.G, Mode = "Toggle"})
            local overlay = ui:CreateKeybindList({Position = "invalid"})
            assert(overlay.PlacementBlocked and not overlay.Root.Visible, "invalid keybind-list placement leaked to the screen origin")
            assert(overlay:SetPosition("TopRight") and overlay.Root.Visible, "keybind list did not recover from an invalid initial position")
            overlay:Destroy()
            watermark:Destroy()
        end)
    end)

    context.test("toast fallback returns to the requested rail after a window moves", function()
        withUi(function(ui)
            ui.Layer.Size = UDim2.fromOffset(1280, 900)
            workspace.CurrentCamera.ViewportSize = Vector2.new(1280, 900)
            local window = ui:CreateWindow({Id = "toast-rail", Position = UDim2.fromOffset(600, 0), Size = UDim2.fromOffset(500, 500)})
            window.Root.AnchorPoint = Vector2.new(0, 0)
            window.Root.Position = UDim2.fromOffset(600, 0)
            window.Root.Size = UDim2.fromOffset(500, 500)
            local toast = ui:Notify({Position = "TopRight", Text = "Requested rail", Duration = 0})
            assert(toast.Root.Visible and ui.Toast.Position ~= "TopRight", "blocked requested toast rail did not fall back")
            window.Root.Position = UDim2.fromOffset(0, 0)
            task.wait()
            assert(toast.Root.Visible and ui.Toast.Position == "TopRight", "toast did not restore its requested rail after the window moved")
            toast:Dismiss()
        end)
    end)

    context.test("floating overlays reserve the visible minimized-window restore handle", function()
        withUi(function(ui)
            ui.Layer.Size = UDim2.fromOffset(1280, 900)
            workspace.CurrentCamera.ViewportSize = Vector2.new(1280, 900)
            local window = ui:CreateWindow({Id = "minimized-restore-overlap", Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(500, 400)})
            window.Root.AnchorPoint = Vector2.new(0, 0)
            window.Root.Position = UDim2.fromOffset(8, 8)
            window.Root.Size = UDim2.fromOffset(500, 400)
            local watermark = ui:CreateWatermark({Position = "TopLeft"})
            window:SetMinimized(true, true)
            task.wait()
            local function rect(root)
                local point, size = root.AbsolutePosition, root.AbsoluteSize
                return {left = point.X, top = point.Y, right = point.X + size.X, bottom = point.Y + size.Y}
            end
            local function overlaps(left, right)
                return left.left < right.right and right.left < left.right and left.top < right.bottom and right.top < left.bottom
            end
            assert(window.RestoreHandle.Visible and not overlaps(rect(watermark.Root), rect(window.RestoreHandle)), "watermark obscured the minimized-window restore handle")
            watermark:Destroy()
            local toast = ui:Notify({Position = "TopLeft", Text = "Restore remains reachable", Duration = 0})
            assert(toast.Root.Visible and not overlaps(rect(toast.Root), rect(window.RestoreHandle)), "toast obscured the minimized-window restore handle")
            toast:Dismiss()
        end)
    end)

    context.test("priority toast overflow leaves a visible stack and drains finite queued entries", function()
        withUi(function(ui)
            for index = 1, 11 do
                ui:Notify({Title = "Priority " .. index, Text = "Queued notice", Priority = true, Duration = 1})
            end
            local visible = 0
            for _, entry in ipairs(ui.Toast.Entries) do if entry.Root.Visible then visible += 1 end end
            assert(visible > 0 and not ui.Toast.PlacementBlocked, "priority overflow hid every toast and blocked the queue")
            for _ = 1, 3 do
                if #ui.Toast.Entries == 0 then break end
                ui.Runtime:Step(2)
            end
            assert(#ui.Toast.Entries == 0, "finite priority entries did not drain after space became available")
        end)
    end)

    context.test("empty keybind overlays discover later registrations", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local overlay = Extras.KeybindList(ui, {PollInterval = 0.25})
            assert(#overlay:Snapshot() == 0 and not overlay.Root.Visible, "new overlay was not initially empty")
            ui:CreateWindow({Id = "late-bindings"}):Tab({Name = "Main"}):Section({Name = "Controls"}):Keybind({Name = "Late binding", Default = Enum.KeyCode.G, Mode = "Toggle"})
            ui.Runtime:Step(0.3)
            local rows = overlay:Snapshot()
            assert(#rows == 1 and rows[1].Name == "Late binding" and overlay.Root.Visible, "empty keybind overlay did not discover a later binding")
            overlay:Destroy()
        end)
    end)

    context.test("dev tools expose bounded live diagnostics and inspection state", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local tab = ui:CreateWindow({Id = "dev"}):Tab({Name = "Dev"})
            local dev = Extras.DevTools(ui, tab, {})
            local snapshot = dev:Refresh()
            assert(type(snapshot) == "table" and snapshot.Widgets >= 0 and type(snapshot.Errors) == "table")
            assert(dev:SetInspect(true) == true and dev.Inspecting == true)
            assert(dev:SetInspect(false) == true and dev.Inspecting == false)
            assert(dev.Root and dev.Root.Parent ~= nil)
            dev:Destroy()
        end)
    end)

    context.test("image and audio validate local or Roblox sources without pretending URLs work", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local image = Extras.Image(ui, ui.Layer, {Source = 12345, Height = 84})
            assert(image.NoConfig == true and image.Height == 84 and image.Root:IsDescendantOf(ui.Layer))
            assert(image.Image.Image == "rbxassetid://12345")
            ui.Adapter = {Asset = function(_, path)
                if path == "assets/preview.png" then return true, "rbxasset://workspace/assets/preview.png" end
                return false, "unexpected local fixture"
            end}
            local localOk, localId = image:Load("assets/preview.png")
            assert(localOk and localId == "rbxasset://workspace/assets/preview.png" and image.Image.Image == localId)
            local imageOk, imageReason = image:SetSource("https://example.com/image.png")
            assert(not imageOk and type(imageReason) == "string" and imageReason:find("unsupported", 1, true))
            local audio = Extras.Audio(ui, {Source = 45678, Volume = 0.4})
            assert(audio.Sound.SoundId == "rbxassetid://45678" and math.abs(audio.Sound.Volume - 0.4) < 0.001)
            assert(audio:SetVolume(0.8) == true and math.abs(audio.Sound.Volume - 0.8) < 0.001)
            local audioOk, audioReason = audio:Load("https://youtube.com/watch?v=nope")
            assert(not audioOk and type(audioReason) == "string" and audioReason:find("unsupported", 1, true))
            image:Destroy()
            audio:Destroy()
        end)
    end)

    context.test("audio hide and rejected reload stop the old playback source", function()
        withUi(function(ui)
            local audio = ui:CreateAudio({Source = 45678, Looped = true})
            local stops = 0
            local stop = audio.Stop
            audio.Stop = function(self) stops += 1; return stop(self) end
            ui:SetVisible(false)
            assert(stops == 1, "hidden interface left its audio playing")
            ui:SetVisible(true)
            local ok = audio:Load("https://youtube.com/watch?v=invalid")
            assert(not ok and stops == 2 and audio.ContentId == nil and audio.Sound.SoundId == "", "rejected reload kept the previous audio source")
            assert(not audio:Play(), "rejected source remained playable")
        end)
    end)

    context.test("direct part imports sanitize the root physics without changing the source", function()
        withUi(function(ui)
            local part = Instance.new("Part")
            part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = false, true, true, true
            local preview = ui:CreateViewport(ui.Layer, {})
            assert(preview:Load(part))
            local clone = preview.Model:GetChildren()[1]
            assert(clone ~= part and clone.Anchored and not clone.CanCollide and not clone.CanTouch and not clone.CanQuery, "top-level part bypassed sanitization")
            assert(not part.Anchored and part.CanCollide and part.CanTouch and part.CanQuery)
            preview:Destroy(); part:Destroy()
        end)
    end)

    context.test("viewport imports only sanitized visual clones and preserves sources", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local sourceParent = Instance.new("Folder")
            local source = Instance.new("Model")
            source.Name = "SourceModel"
            source.Parent = sourceParent
            local part = Instance.new("Part")
            part.Anchored = true
            part.Parent = source
            local script = Instance.new("LocalScript")
            script.Parent = source
            local preview = Extras.Viewport(ui, ui.Layer, {Source = source, Height = 130, Orbit = false})
            assert(preview.NoConfig == true and preview.Height == 130 and preview.Root:IsDescendantOf(ui.Layer))
            assert(preview.Model and preview.Model ~= source and source.Parent == sourceParent)
            for _, descendant in ipairs(preview.Model:GetDescendants()) do
                assert(not (descendant:IsA("Script") or descendant:IsA("LocalScript") or descendant:IsA("ModuleScript")), "script survived viewport sanitization")
            end
            local primitive = preview:AddPrimitive("Box", {Size = Vector3.new(1, 1, 1)})
            assert(primitive and primitive.Parent == preview.World)
            assert(preview:Fit() == true)
            preview:Destroy()
            assert(source.Parent == sourceParent)
            sourceParent:Destroy()
        end)
    end)

    context.test("viewport uses a closer manual orbit without cloning its owned preview", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local source = Instance.new("Model")
            local part = Instance.new("Part")
            part.Size = Vector3.new(2, 5, 1)
            part.Parent = source
            local preview = Extras.Viewport(ui, ui.Layer, {Source = source, Height = 180})
            assert(preview.OrbitHandle and preview.OrbitHandle.Camera == preview.Camera and preview.OrbitHandle.Model == preview.Model, "viewport did not attach manual orbit to its owned camera and model")
            assert(preview.OrbitHandle.Distance < 6, "viewport retained the distant legacy framing")
            local before = preview.Camera.CFrame.Position
            assert(preview.OrbitHandle:Drag(Vector2.new(46, 26)), "viewport orbit rejected pointer deltas")
            assert(preview.Camera.CFrame.Position ~= before, "viewport drag did not move the owned camera")
            local distance = preview.OrbitHandle.Distance
            assert(preview.OrbitHandle:Zoom(1), "viewport orbit rejected wheel zoom")
            assert(preview.OrbitHandle.Distance < distance, "viewport zoom did not move closer")
            local settled = preview.Camera.CFrame.Position
            ui.Runtime:Step(1)
            assert(preview.Camera.CFrame.Position == settled, "viewport auto-spun without an explicit request")
            assert(preview.Frame.CurrentCamera == preview.Camera and preview.Model.Parent == preview.World, "viewport orbit took ownership outside the preview world")
            preview:Destroy()
            source:Destroy()
        end)
    end)

    context.test("viewport keeps manual framing across a visibility round trip", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local source = Instance.new("Model")
            local part = Instance.new("Part")
            part.Size = Vector3.new(2, 5, 1)
            part.Position = Vector3.new(36, 0, 0)
            part.Parent = source
            local preview = Extras.Viewport(ui, ui.Layer, {Source = source})
            local orbit = preview.OrbitHandle
            assert(orbit:Drag(Vector2.new(36, 24)) and orbit:Zoom(1), "viewport orbit did not accept manual state updates")
            local center, distance, yaw, pitch = orbit.Center, orbit.Distance, orbit.Yaw, orbit.Pitch
            assert(preview:SetVisible(false) == true and preview.OrbitHandle == nil)
            assert(preview:SetVisible(true) == true)
            local restored = preview.OrbitHandle
            assert(restored and restored.Center == center, "viewport lost its fitted center after being shown again")
            assert(restored.Distance == distance, "viewport lost its zoom distance after being shown again")
            assert(restored.Yaw == yaw and restored.Pitch == pitch, "viewport lost its drag orientation after being shown again")
            preview:Destroy()
            source:Destroy()
        end)
    end)

    context.test("viewport keeps an explicit camera through a visibility round trip", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local preview = Extras.Viewport(ui, ui.Layer, {})
            local expected = CFrame.new(Vector3.new(6, 3, -6), Vector3.new(2, 1, 2))
            assert(preview:SetCamera(expected) == true)
            assert(preview:SetVisible(false) == true and preview:SetVisible(true) == true)
            assert(preview.Camera.CFrame.Position == expected.Position, "viewport changed the explicit camera position after being shown again")
            assert((preview.Camera.CFrame.LookVector - expected.LookVector).Magnitude < 0.0001, "viewport changed the explicit camera direction after being shown again")
            preview:Destroy()
        end)
    end)

    context.test("hidden viewport fit survives its next show", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local preview = Extras.Viewport(ui, ui.Layer, {})
            assert(preview:SetVisible(false) == true)
            assert(preview:AddPrimitive("Box", {Size = Vector3.new(4, 4, 4), Position = Vector3.new(80, 0, 0)}))
            local expected = preview.Camera.CFrame
            assert(preview:SetVisible(true) == true)
            assert(preview.Camera.CFrame.Position == expected.Position and (preview.Camera.CFrame.LookVector - expected.LookVector).Magnitude < 0.0001, "viewport lost a fit performed while hidden")
            preview:Destroy()
        end)
    end)

    context.test("viewport fit reserves diagonal clearance for broad previews", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local source = Instance.new("Model")
            local part = Instance.new("Part")
            part.Size = Vector3.new(40, 40, 40)
            part.Parent = source
            local preview = Extras.Viewport(ui, ui.Layer, {Source = source})
            local half = part.Size * 0.5
            local required = half.Magnitude / math.sin(math.rad(preview.Camera.FieldOfView * 0.5))
            assert(preview.OrbitHandle.Distance >= required, "viewport fit cropped the preview diagonal")
            preview:Destroy()
            source:Destroy()
        end)
    end)

    context.test("viewport fit only adjusts its owned camera", function()
        withUi(function(ui)
            local Extras = require("Extras")
            local preview = Extras.Viewport(ui, ui.Layer, {})
            local displayed = Instance.new("Camera")
            displayed.Parent = preview.Frame
            preview.Frame.CurrentCamera = displayed
            local primitive = preview:AddPrimitive("Box", {Size = Vector3.new(4, 4, 4), Position = Vector3.new(120, 0, 0)})
            assert(primitive, "viewport primitive was not created")
            local ownedPosition = Vector3.new(-50, 12, 7)
            local externalPosition = Vector3.new(-80, 0, 0)
            preview.Camera.CFrame = CFrame.new(ownedPosition)
            displayed.CFrame = CFrame.new(externalPosition)
            assert(preview:Fit() == true)
            assert(preview.Frame.CurrentCamera == preview.Camera, "fit did not restore the owned camera")
            assert(preview.Camera.CFrame.Position.X > 120, "fit did not frame the primitive through the owned camera")
            assert(displayed.CFrame.Position == externalPosition, "fit moved a caller-owned camera")
            preview:Destroy()
        end)
    end)
end

end)()
__context.test("extras suite runner", function() __suite_extras(__require("Core"), __context) end)
local __suite_window_ux = (function()
return function(Poncho, context)
    local function withWindow(options, callback)
        local ui = Poncho.new({Name = "PonchoWindowUx", ConfigNamespace = "window_ux", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = false, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow(options or {Id = "window-ux", Title = "Window UX", Size = UDim2.fromOffset(500, 360)})
        local ok, detail = xpcall(function() callback(ui, window) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("visibility pinches vertically then horizontally and reverses without stale close work", function()
        withWindow(nil, function(ui, window)
            local calls = {}
            ui.Animation.Tween = function(_, target, _, goals)
                calls[#calls + 1] = {Target = target, Goals = goals}
                for property, value in pairs(goals) do target[property] = value end
                return {Cancel = function() end}
            end

            assert(window.Presentation, "window has no pinch presentation shell")
            window:SetVisible(false)
            assert(not window.Outline.Enabled, "close left a full-size outer outline behind the pinch")
            assert(calls[1] and calls[1].Target == window.Presentation and calls[1].Goals.Size.X.Scale == 1 and calls[1].Goals.Size.Y.Scale == 0, "close did not collapse vertically first")
            ui.Runtime:Step(1)
            assert(calls[2] and calls[2].Target == window.Presentation and calls[2].Goals.Size.X.Scale == 0 and calls[2].Goals.Size.Y.Scale == 0, "close did not collapse horizontally second")

            window:SetVisible(true)
            assert(calls[3] and calls[3].Target == window.Presentation and calls[3].Goals.Size.X.Scale == 1 and calls[3].Goals.Size.Y.Scale == 0, "open did not expand horizontally first")
            ui.Runtime:Step(1)
            assert(calls[4] and calls[4].Target == window.Presentation and calls[4].Goals.Size.X.Scale == 1 and calls[4].Goals.Size.Y.Scale == 1, "open did not expand vertically second")
            assert(window.Outline.Enabled, "open did not restore the outer outline after the pinch")

            window:SetVisible(false)
            window:SetVisible(true)
            ui.Runtime:Step(1)
            assert(window.Visible and window.Root.Visible and window.Presentation.Size == UDim2.fromScale(1, 1), "cancelled close hid or collapsed the reopened window")

            ui.Flags.DisableAnimations = true
            window:SetVisible(false)
            assert(not window.Root.Visible and window.Presentation.Size == UDim2.fromScale(0, 0), "reduced motion did not hide immediately")
            window:SetVisible(true)
            assert(window.Root.Visible and window.Presentation.Size == UDim2.fromScale(1, 1), "reduced motion did not restore immediately")
        end)
    end)
    context.test("minimize hides the whole window without collapsing saved geometry and restores through its handle API", function()
        withWindow(nil, function(ui, window)
            local size = window.Root.Size
            window:SetMinimized(true, true)
            assert(window.Minimized and not window.Visible and not window.Root.Visible, "minimize left part of the window visible")
            assert(window.Root.Size == size, "minimize overwrote the window geometry")
            assert(window.RestoreHandle and window.RestoreHandle.Visible, "minimize exposed no restore handle")
            local state = window:Serialize()
            assert(state.Minimized and state.Width == size.X.Offset and state.Height == size.Y.Offset, "minimize did not preserve serializable geometry")
            ui:SetVisible(true)
            assert(not window.Minimized and window.Visible and window.Root.Visible and not window.RestoreHandle.Visible, "global visibility restore did not return the minimized window")
            window:SetMinimized(true, true)
            assert(type(window.RestoreMinimized) == "function", "minimize exposed no restore handle API")
            assert(window.RestoreMinimized(window, true), "restore handle API rejected a minimized window")
            assert(not window.Minimized and window.Visible and window.Root.Visible and not window.RestoreHandle.Visible, "restore did not return the whole window")
        end)
    end)

    context.test("window chrome keeps one strong outline around a dark configurable backing", function()
        withWindow({Id = "window-chrome", Title = "Chrome", Size = UDim2.fromOffset(500, 360), BackgroundTransparency = 2}, function(ui, window)
            assert(window.Backdrop and window.Backdrop.Parent == window.Presentation, "window backing does not collapse with the presentation shell")
            assert(window.Backdrop.BackgroundColor3 == ui.Theme:Get("Black"), "window backing is not dark")
            assert(window.BackgroundTransparency == 1 and window.Surface.BackgroundTransparency == 1, "background transparency was not clamped to its safe maximum")
            assert(window.Outline and window.Outline.Parent == window.Root and window.Outline.Thickness >= 1 and window.Outline.Transparency <= 0.4, "window has no strong outer outline")
            local strokes = 0
            for _, child in ipairs(window.Root:GetChildren()) do
                if child:IsA("UIStroke") then strokes += 1 end
            end
            assert(strokes == 1, "window root accumulated duplicate border strokes")
            assert(window:SetBackgroundTransparency(-1) == 0 and window.BackgroundTransparency == 0 and window.Surface.BackgroundTransparency == 0, "background transparency was not clamped to its safe minimum")
        end)
        withWindow({Id = "window-style-transparency", Title = "Style transparency", Size = UDim2.fromOffset(500, 360)}, function(ui, window)
            ui:SetStyle({BackgroundTransparency = 0.65})
            assert(math.abs(window.BackgroundTransparency - 0.65) < 0.001 and math.abs(window.Surface.BackgroundTransparency - 0.65) < 0.001, "style transparency did not propagate to inherited window chrome")
        end)
    end)
    context.test("initial auto placement avoids cooperative rectangles without moving explicit geometry", function()
        local shared = getgenv()
        local previous = shared.__PONCHO_WINDOW_RECTS
        shared.__PONCHO_WINDOW_RECTS = {{X = 360, Y = 300, Width = 300, Height = 300}}
        local ok, detail = xpcall(function()
            withWindow({Id = "avoid-auto", Title = "Avoid", Size = UDim2.fromOffset(360, 260)}, function(_, window)
                local root = {X = window.Root.AbsolutePosition.X, Y = window.Root.AbsolutePosition.Y, Width = window.Root.AbsoluteSize.X, Height = window.Root.AbsoluteSize.Y}
                local blocked = shared.__PONCHO_WINDOW_RECTS[1]
                assert(root.X + root.Width <= blocked.X or blocked.X + blocked.Width <= root.X or root.Y + root.Height <= blocked.Y or blocked.Y + blocked.Height <= root.Y, "automatic placement overlapped a cooperative rectangle")
            end)
            withWindow({Id = "avoid-explicit", Title = "Explicit", Size = UDim2.fromOffset(360, 260), Position = UDim2.fromOffset(320, 320)}, function(_, window)
                assert(window.Root.Position == UDim2.fromOffset(140, 190), "collision avoidance moved explicit geometry")
            end)
        end, debug.traceback)
        shared.__PONCHO_WINDOW_RECTS = previous
        assert(ok, detail)
    end)
    context.test("automatic placement validates the rounded destination", function()
        local shared = getgenv()
        local previous = shared.__PONCHO_WINDOW_RECTS
        local blocked = {X = 300.5, Y = 320, Width = 300, Height = 260}
        shared.__PONCHO_WINDOW_RECTS = {blocked}
        local ok, detail = xpcall(function()
            withWindow({Id = "avoid-rounded", Title = "Rounded", Size = UDim2.fromOffset(360, 260), AvoidPadding = 0}, function(_, window)
                local root = {X = window.Root.AbsolutePosition.X, Y = window.Root.AbsolutePosition.Y, Width = window.Root.AbsoluteSize.X, Height = window.Root.AbsoluteSize.Y}
                assert(root.X + root.Width <= blocked.X or blocked.X + blocked.Width <= root.X or root.Y + root.Height <= blocked.Y or blocked.Y + blocked.Height <= root.Y, "rounded automatic placement still overlaps the cooperative rectangle")
            end)
        end, debug.traceback)
        shared.__PONCHO_WINDOW_RECTS = previous
        assert(ok, detail)
    end)
    context.test("sidebar tree separates tight parent and child highlights with visible branches", function()
        withWindow({Id = "nav-tree", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            local tab = window:Tab({Name = "Catalogue"})
            local controls = tab:SubTab({Name = "Controls"})
            local motion = tab:SubTab({Name = "Motion"})
            local notifications = tab:SubTab({Name = "Notifications"})
            tab:Select(true)
            controls:Select(true)
            tab.Button.Position = UDim2.fromOffset(8, 36)
            controls.Button.Position = UDim2.fromOffset(8, 76)
            motion.Button.Position = UDim2.fromOffset(8, 109)
            notifications.Button.Position = UDim2.fromOffset(8, 142)
            tab:_LayoutTree()
            assert(window.Indicator.BackgroundColor3 == ui.Theme:Get("SurfaceHover") and window.Indicator.Size.Y.Offset <= tab.Button.Size.Y.Offset + 4 and window.Indicator.Size.X.Offset < tab.Button.AbsoluteSize.X, "parent highlight still encloses the entire tree")
            assert(controls.Pill and controls.Pill.Visible and controls.Pill.Size.X.Offset < controls.Button.AbsoluteSize.X, "selected child has no tight independent highlight")
            assert(not motion.Pill.Visible and not notifications.Pill.Visible, "inactive children retained selected highlights")
            assert(controls.Button.TextColor3 == ui.Theme:Get("TextStrong") and motion.Button.TextColor3 == ui.Theme:Get("TextMuted"), "tree children are not distinctly active and muted")
            assert(tab.Tree and tab.Tree.Parent == window.Sidebar and tab.Stem.Visible and controls.Connector.Visible and motion.Connector.Visible and notifications.Connector.Visible, "tree connectors are missing")
        end)
    end)

    context.test("instant visibility restore resets content geometry and active page", function()
        withWindow({Id = "instant-visibility", Size = UDim2.fromOffset(500, 360)}, function(_, window)
            local first = window:Tab({Name = "First"})
            local second = window:Tab({Name = "Second"})
            second:Select(true)
            window.Body.Position = UDim2.fromOffset(73, 71)
            window:SetVisible(false, true)
            window:SetVisible(true, true)
            assert(window.Body.Position == window.BodyOrigin and second.Page.Visible and not first.Page.Visible, "instant visibility restore left detached content geometry")
        end)
    end)
end

end)()
__context.test("window_ux suite runner", function() __suite_window_ux(__require("Core"), __context) end)
local __suite_interaction_polish = (function()
return function(Poncho, context)
    local function withUi(callback)
        local ui = Poncho.new({Name = "PonchoInteractionPolish", ConfigNamespace = "interaction_polish", SessionKey = false, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true})
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function key()
        return {UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.RightShift, Position = Vector3.new()}
    end

    context.test("pointer routing rejects covered windows and controls behind an owned popup", function()
        withUi(function(ui)
            local lower = ui:CreateWindow({Id = "under", Size = UDim2.fromOffset(600, 480)})
            local button = lower:Tab({Name = "Main"}):Section({Name = "Controls"}):Button({Name = "Under"})
            lower.Root.Position = UDim2.fromOffset(100, 100)
            local upper = ui:CreateWindow({Id = "over", Size = UDim2.fromOffset(600, 480)})
            upper.Root.Position = lower.Root.Position
            task.wait()
            local point = button.Control.AbsolutePosition + button.Control.AbsoluteSize / 2
            assert(not ui:CanInteract(button.Control, point), "covered window accepted the pointer")
            upper:SetVisible(false, true)
            assert(ui:CanInteract(button.Control, point))
            ui.Layout:SetHovered(button.Control, true, point)
            local popup = ui.Popup:Open(button, nil, Vector2.new(200, 100), function() end, {Position = point - ui.PopupLayer.AbsolutePosition - Vector2.new(8, 8)})
            assert(not ui.Layout.Hovered[button.Control], "menu retained a hover state behind itself")
            task.wait()
            assert(not ui:CanInteract(button.Control, point), "control behind the menu accepted the pointer")
            assert(ui:CanInteract(popup.Root, point), "front menu rejected its own pointer")
            popup:Close(true)
            assert(ui:CanInteract(button.Control, point))
        end)
    end)

    context.test("button hover changes contrast without changing geometry", function()
        withUi(function(ui)
            local button = ui:CreateWindow({Id = "stationary_hover"}):Tab({Name = "Main"}):Section({Name = "Controls"}):Button({Name = "Stationary"})
            local root = button.Control
            local position, size, color = root.Position, root.Size, root.BackgroundColor3
            local point = root.AbsolutePosition + root.AbsoluteSize / 2
            assert(ui.Layout:SetHovered(root, true, point))
            local motion = root:FindFirstChild("ButtonMotion")
            assert(root.Position == position and root.Size == size and (not motion or motion.Scale == 1), "hover translated or scaled the button")
            assert(root.BackgroundColor3 ~= color, "hover has no visual feedback")
            ui.Layout:SetHovered(root, false)
            assert(root.BackgroundColor3 == color)
        end)
    end)

    context.test("loader uses a real progress track without a rain loop", function()
        withUi(function(ui)
            ui.Flags.DisableAnimations = false
            ui.RainEnabled = true
            ui:PlayIntro({Manual = true, Text = "Preparing preview"})
            assert(ui.IntroCard:FindFirstChild("ProgressTrack"), "loader is still a thin decorative line")
            assert(not ui.RainConnection and not ui.IntroCard:FindFirstChild("Rain", true), "loader still emits rain")
            assert(ui:SetIntroProgress(0.5, "Halfway", true))
            assert(ui.IntroProgress.Size.X.Scale == 0.5 and ui.IntroStatus.Text == "Halfway")
            assert(ui.IntroCard:FindFirstChild("LightSpill"), "loader has no light-spill presentation")
            assert(ui:SetIntroProgress(0/0) == false)
            assert(ui:FinishIntro(true) and ui.Intro == nil)
        end)
    end)

    context.test("global visibility notifies overlays and hides their layer", function()
        withUi(function(ui)
            local values = {}
            local connection = ui.Signals.VisibilityChanged:Connect(function(value) values[#values + 1] = value end)
            ui:SetVisible(false)
            assert(not ui.NotificationLayer.Visible and values[1] == false)
            ui:SetVisible(true)
            assert(ui.NotificationLayer.Visible and values[2] == true)
            connection:Disconnect()
        end)
    end)

    context.test("confirmation centers on its window and uses rounded red green actions", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "owner_confirm", Size = UDim2.fromOffset(500, 380)})
            window.Root.Position = UDim2.fromOffset(120, 60)
            local dialog = ui:Confirm({Owner = window, Title = "Proceed?", Text = "Review this feature first."})
            task.wait()
            local actual = dialog.Root.AbsolutePosition + dialog.Root.AbsoluteSize / 2
            local expected = window.Root.AbsolutePosition + window.Root.AbsoluteSize / 2
            assert((actual - expected).Magnitude < 1, "confirmation centered on the monitor instead of the owner GUI")
            local actions = dialog.Content:FindFirstChild("Actions")
            local accept, cancel = actions:FindFirstChild("Confirm"), actions:FindFirstChild("Cancel")
            assert(accept.BackgroundColor3.G > accept.BackgroundColor3.R and cancel.BackgroundColor3.R > cancel.BackgroundColor3.G)
            assert(accept:FindFirstChildOfClass("UICorner").CornerRadius.Offset >= 8)
            local color = accept.BackgroundColor3
            assert(ui.Layout:SetHovered(accept, true, accept.AbsolutePosition + accept.AbsoluteSize / 2))
            assert(accept.BackgroundColor3 ~= color, "confirmation button has no hover contrast")
            dialog:Cancel()
        end)
    end)

    context.test("attached dropdowns reveal their height without scale or rotation", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "attached_reveal"})
            local from, goal
            local tween = ui.Animation.Tween
            ui.Animation.Tween = function(animation, target, duration, goals, ...)
                if target.Name == "AttachedTest" and goals.Size then from, goal = target.Size.Y.Offset, goals.Size.Y.Offset end
                if context.prepare then for property, value in pairs(goals) do target[property] = value end; return {Cancel = function() end} end
                return tween(animation, target, duration, goals, ...)
            end
            ui.Flags.DisableAnimations = false
            local popup = ui.Popup:Open(window, window.SearchButton, Vector2.new(180, 120), function() end, {Name = "AttachedTest", RevealFrom = "Top", Attached = true, Gap = 0})
            assert(from == 0 and goal == 120, "dropdown opening did not unfold from zero height")
            assert(popup.Root.Rotation == 0 and popup.Scale.Scale == popup.BaseScale and popup.Root.ClipsDescendants, "dropdown uses a floating scale/rotation shell")
            popup:Close(true)
        end)
    end)

    context.test("notifications use separated rounded bubbles with semantic warning icons", function()
        withUi(function(ui)
            local one = ui:Notify({Type = "Warning", Title = "Caution", Text = "Review this option", Duration = 0})
            local two = ui:Notify({Type = "Info", Title = "Information", Text = "A separate entry", Duration = 0})
            local icon = one.Root:FindFirstChild("TypeIcon")
            assert(icon and icon.Text == "⚠", "warning notification has no caution affordance")
            assert(one.Root:FindFirstChildOfClass("UICorner").CornerRadius.Offset >= 14)
            local oneRect, twoRect = one.Root.AbsolutePosition, two.Root.AbsolutePosition
            local gap = twoRect.Y - (oneRect.Y + one.Root.AbsoluteSize.Y)
            assert(gap >= 16, "notification bubbles crowd one another")
            one:Dismiss(); two:Dismiss()
            assert(#ui.Toast.Entries == 0)
        end)
    end)

    context.test("background opacity is configurable without altering logical layout", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "background_alpha"})
            local size = window.LogicalSize
            ui:SetStyle({BackgroundTransparency = 0.35})
            assert(ui.Style.BackgroundTransparency == 0.35, "background opacity option was discarded")
            assert(window.LogicalSize == size)
        end)
    end)

    context.test("extra component entry points are available on the library", function()
        withUi(function(ui)
            for _, name in ipairs({"SetCursor", "CreateWatermark", "CreateKeybindList", "CreateDevTools", "CreateImage", "CreateAudio", "CreateViewport"}) do
                assert(type(ui[name]) == "function", "missing component entry point " .. name)
            end
        end)
    end)

    context.test("risky feature heads up requires explicit confirmation", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "risky_owner", Size = UDim2.fromOffset(500, 380)})
            local calls = 0
            local prompt = ui:Warn({Text = "This changes an advanced option.", OnConfirm = function() calls += 1 end})
            assert(prompt and calls == 0 and prompt.CenterTarget == window.Root)
            assert(prompt.Content:FindFirstChild("Title").Text:find("⚠", 1, true))
            prompt:Cancel()
            assert(calls == 0)
            prompt = ui:Warn({Owner = window, Text = "Confirm again.", OnConfirm = function() calls += 1 end})
            prompt:Accept()
            assert(calls == 1)
        end)
    end)

    context.test("theme choices include complete light dark and semantic accent palettes", function()
        withUi(function(ui)
            for _, name in ipairs({"Obsidian", "Paper", "Nord", "Rose", "Crimson", "Forest", "Amber", "Violet"}) do
                assert(ui:SetAppearance(name), "missing selectable appearance " .. name)
                assert(ui.Theme.Preset == name)
            end
            ui:SetAppearance("Paper")
            assert(ui.Theme:Get("Window").R > 0.8 and ui.Theme:Get("TextStrong").R < 0.2, "light palette has unreadable foreground roles")
            ui:SetAppearance("Obsidian")
            assert(ui.Theme:Get("Window").R < 0.1 and ui.Theme:Get("TextStrong").R > 0.8)
        end)
    end)

    context.test("settings exposes all palettes transparency and semantic color editors", function()
        withUi(function(ui)
            local settings = ui:CreateSettings(ui:CreateWindow({Id = "theme_controls"}):Tab({Name = "Settings"}))
            assert(table.find(settings.Preset.Options, "Paper") and table.find(settings.Preset.Options, "Violet"))
            assert(settings.Transparency and settings.Accent and settings.Background, "customization options are not wired")
            settings.Transparency:Set(0.3)
            assert(math.abs(ui.Style.BackgroundTransparency - 0.3) < 0.001)
            settings.Accent:Set("#AABBCC")
            assert(ui.Theme:Serialize().Accent == "#AABBCC")
        end)
    end)

    context.test("visibility shortcut works while an owned text box has focus", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "focused_shortcut"})
            local text = window:Tab({Name = "Main"}):Section({Name = "Controls"}):Input({Name = "Text", Default = "Editing"})
            text.Control:CaptureFocus()
            ui.Input.TextFocused = true
            ui.Input:_handleBegan(key(), true)
            ui.Runtime:Step(0)
            task.wait()
            assert(not ui.Visible and not window.Visible, "RightShift was swallowed by text focus or processed input")
            ui.Input:_handleEnded(key(), true)
            ui.Input:_handleBegan(key(), true)
            ui.Runtime:Step(0)
            task.wait()
            assert(ui.Visible and window.Visible, "RightShift did not restore the interface")
        end)
    end)
end

end)()
__context.test("interaction_polish suite runner", function() __suite_interaction_polish(__require("Core"), __context) end)
local __passed, __failed = 0, 0
for _, result in ipairs(__results) do if result.Passed then __passed += 1 else __failed += 1 end end
local __report = {SourceHash = "b571628f564a2c9d0d3a436812d0d43ebf1b24f8e2834c07782a2e9abf9cbb2f", Run = getgenv().__PONCHO_TEST_RUN, Passed = __passed, Failed = __failed, Results = __results, ConfigTransport = "isolated in-memory fixture", EnvironmentTransport = "isolated test singleton state", PlaceId = game.PlaceId}
local __run = tostring(getgenv().__PONCHO_TEST_RUN or "unidentified")
__resultWriter("PonchoContracts-" .. __run .. ".json", game:GetService("HttpService"):JSONEncode(__report))
print("PONCHO_CONTRACTS_RESULT", __run, __passed, __failed)
