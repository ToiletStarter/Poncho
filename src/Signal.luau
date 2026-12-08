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