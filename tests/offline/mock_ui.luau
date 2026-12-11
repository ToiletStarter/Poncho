local Roblox = require("@lune/roblox")
local Task = require("@lune/task")

local Mock = {}
local nodes = setmetatable({}, {__mode = "k"})
local nativeNodes = setmetatable({}, {__mode = "k"})
local events = {InputBegan = true, InputEnded = true, InputChanged = true, Activated = true, MouseEnter = true, MouseLeave = true, MouseButton1Click = true, MouseButton2Click = true, MouseButton1Down = true, MouseButton1Up = true, Focused = true, FocusLost = true, SelectionGained = true, SelectionLost = true, Destroying = true, DescendantAdded = true, AncestryChanged = true}

function Mock.signal()
    local signal = {Listeners = {}}
    function signal:Connect(callback)
        local connection = {Connected = true, Callback = callback}
        function connection:Disconnect()
            self.Connected = false
            local index = table.find(signal.Listeners, self)
            if index then table.remove(signal.Listeners, index) end
        end
        connection.Destroy = connection.Disconnect
        self.Listeners[#self.Listeners + 1] = connection
        return connection
    end
    function signal:Fire(...)
        for _, connection in ipairs(table.clone(self.Listeners)) do
            if connection.Connected then connection.Callback(...) end
        end
    end
    return signal
end

local function scale(node)
    local value = 1
    while node do
        local native = nodes[node].Native
        for _, child in ipairs(native:GetChildren()) do
            if child.ClassName == "UIScale" then value *= child.Scale end
        end
        node = nodes[node].Parent
    end
    return value
end

local function absoluteSize(node)
    local data = nodes[node]
    local native = data.Native
    if not native:IsA("GuiObject") then return Roblox.Vector2.new(0, 0) end
    local parent = data.Parent
    local parentSize = parent and absoluteSize(parent) or Roblox.Vector2.new(1000, 900)
    local parentScale = parent and scale(parent) or 1
    local ownScale = 1
    for _, child in ipairs(native:GetChildren()) do if child.ClassName == "UIScale" then ownScale *= child.Scale end end
    return Roblox.Vector2.new((native.Size.X.Scale * parentSize.X + native.Size.X.Offset * parentScale) * ownScale, (native.Size.Y.Scale * parentSize.Y + native.Size.Y.Offset * parentScale) * ownScale)
end

local function absolutePosition(node)
    local data = nodes[node]
    local native = data.Native
    if not native:IsA("GuiObject") then return Roblox.Vector2.new(0, 0) end
    local parent = data.Parent
    local origin = parent and absolutePosition(parent) or Roblox.Vector2.new(0, 0)
    local bounds = parent and absoluteSize(parent) or Roblox.Vector2.new(1000, 900)
    local size = absoluteSize(node)
    local parentScale = parent and scale(parent) or 1
    return origin + Roblox.Vector2.new(native.Position.X.Scale * bounds.X + native.Position.X.Offset * parentScale - native.AnchorPoint.X * size.X, native.Position.Y.Scale * bounds.Y + native.Position.Y.Offset * parentScale - native.AnchorPoint.Y * size.Y)
end

local function wrap(native)
    local node = {}
    local data = {Native = native, Parent = nil, Children = {}, Events = {}, Properties = {}, Attributes = {}, References = {}}
    nodes[node] = data
    nativeNodes[native] = node
    local methods = {}
    function methods:IsA(className) return native:IsA(className) end
    function methods:GetChildren() return table.clone(data.Children) end
    function methods:GetDescendants()
        local result = {}
        for _, child in ipairs(data.Children) do
            result[#result + 1] = child
            for _, descendant in ipairs(child:GetDescendants()) do result[#result + 1] = descendant end
        end
        return result
    end
    function methods:FindFirstChild(name, recursive)
        for _, child in ipairs(recursive and self:GetDescendants() or data.Children) do if child.Name == name then return child end end
        return nil
    end
    function methods:FindFirstChildOfClass(className)
        for _, child in ipairs(data.Children) do if child.ClassName == className then return child end end
        return nil
    end
    function methods:IsDescendantOf(ancestor)
        local current = data.Parent
        while current do if current == ancestor then return true end; current = nodes[current].Parent end
        return false
    end
    function methods:GetPropertyChangedSignal(name)
        data.Properties[name] = data.Properties[name] or Mock.signal()
        return data.Properties[name]
    end
    function methods:SetAttribute(name, value) data.Attributes[name] = value end
    function methods:GetAttribute(name) return data.Attributes[name] end
    function methods:CaptureFocus() data.Events.Focused = data.Events.Focused or Mock.signal(); data.Events.Focused:Fire() end
    function methods:ReleaseFocus() data.Events.FocusLost = data.Events.FocusLost or Mock.signal(); data.Events.FocusLost:Fire() end
    function methods:Destroy()
        if data.Destroyed then return end
        data.Destroyed = true
        if data.Events.Destroying then data.Events.Destroying:Fire() end
        for _, child in ipairs(table.clone(data.Children)) do child:Destroy() end
        self.Parent = nil
        native:Destroy()
        nativeNodes[native] = nil
    end
    return setmetatable(node, {
        __index = function(self, key)
            if methods[key] then return methods[key] end
            if key == "Parent" then return data.Parent end
            if key == "AbsoluteSize" then return absoluteSize(self) end
            if key == "AbsolutePosition" then return absolutePosition(self) end
            if events[key] then data.Events[key] = data.Events[key] or Mock.signal(); return data.Events[key] end
            if key == "TextBounds" then return Roblox.Vector2.new(#native.Text * native.TextSize * 0.5, native.TextSize) end
            if key == "TextFits" then return true end
            if data.References[key] ~= nil then return data.References[key] end
            local value = native[key]
            return nativeNodes[value] or value
        end,
        __newindex = function(self, key, value)
            if key == "Parent" then
                local changed = {self}
                for _, descendant in ipairs(self:GetDescendants()) do changed[#changed + 1] = descendant end
                if data.Parent then local list = nodes[data.Parent].Children; local index = table.find(list, self); if index then table.remove(list, index) end end
                data.Parent = value
                if value then nodes[value].Children[#nodes[value].Children + 1] = self end
                native.Parent = value and nodes[value].Native or nil
                if value then
                    local added = {self}
                    for _, descendant in ipairs(self:GetDescendants()) do added[#added + 1] = descendant end
                    local ancestor = value
                    while ancestor do
                        local ancestorData = nodes[ancestor]
                        if not ancestorData then break end
                        local signal = ancestorData.Events.DescendantAdded
                        if signal then for _, descendant in ipairs(added) do signal:Fire(descendant) end end
                        ancestor = ancestorData.Parent
                    end
                end
                for _, instance in ipairs(changed) do
                    local instanceData = nodes[instance]
                    local signal = instanceData.Events.AncestryChanged
                    if signal then signal:Fire(instance, instanceData.Parent) end
                end
            else
                native[key] = nodes[value] and nodes[value].Native or value
                if key == "CurrentCamera" then data.References[key] = value end
            end
            if data.Properties[key] then data.Properties[key]:Fire() end
            if key == "Parent" or key == "Position" or key == "Size" or key == "AnchorPoint" then
                for _, absoluteProperty in ipairs({"AbsolutePosition", "AbsoluteSize"}) do
                    if data.Properties[absoluteProperty] then data.Properties[absoluteProperty]:Fire() end
                end
            end
        end,
    })
end

function Mock.instance(className) return wrap(Roblox.Instance.new(className)) end

function Mock.registryCounts()
    local wrapperCount, nativeCount = 0, 0
    for _ in pairs(nodes) do wrapperCount += 1 end
    for _ in pairs(nativeNodes) do nativeCount += 1 end
    return {Wrappers = wrapperCount, Native = nativeCount}
end

local noKeyCode
for _, key in ipairs(Roblox.Enum.KeyCode:GetEnumItems()) do if key.Value == 0 then noKeyCode = key; break end end
assert(noKeyCode, "fixture enum lacks a zero key")

function Mock.input(kind, point)
    local values = {UserInputType = kind, UserInputState = Roblox.Enum.UserInputState.Begin, KeyCode = noKeyCode, Position = point or Roblox.Vector3.new(0, 0, 0), Delta = Roblox.Vector3.new(0, 0, 0)}
    local input = setmetatable({}, {__index = function(_, key)
        if values[key] == nil then error(tostring(key) .. " is not a valid member of InputObject", 2) end
        return values[key]
    end})
    return input, function(point) values.Position = point end
end

function Mock.environment()
    local errors = {}
    local service = {InputBegan = Mock.signal(), InputEnded = Mock.signal(), InputChanged = Mock.signal(), WindowFocusReleased = Mock.signal(), TextBoxFocused = Mock.signal(), TextBoxFocusReleased = Mock.signal()}
    function service:GetFocusedTextBox() return nil end
    function service:GetMouseLocation() return Roblox.Vector2.new(0, 0) end
    local heartbeat = Mock.signal()
    local guiService = {SelectedObject = nil, GuiNavigationEnabled = true}
    local camera = {ViewportSize = Roblox.Vector2.new(1000, 900)}
    local environment = {task = Task, workspace = {CurrentCamera = camera}, Enum = Roblox.Enum, Instance = {new = Mock.instance}, warn = function(detail) errors[#errors + 1] = tostring(detail) end}
    for _, name in ipairs({"Color3", "Vector2", "Vector3", "UDim2", "UDim", "CFrame", "Font", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint"}) do environment[name] = Roblox[name] end
    environment.typeof = function(value) return nodes[value] and "Instance" or typeof(value) end
    environment.game = {GetService = function(_, name)
        if name == "UserInputService" then return service end
        if name == "RunService" then return {Heartbeat = heartbeat} end
        if name == "GuiService" then return guiService end
        error("Unmocked service: " .. name)
    end}
    return environment, errors, service, heartbeat
end

return Mock
