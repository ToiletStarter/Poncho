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
