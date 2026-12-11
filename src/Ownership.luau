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