local Util = require("Util")
local Ownership = require("Ownership")

local Toast = {}
Toast.__index = Toast

function Toast.new(library)
    return setmetatable({Library = library, Scope = Ownership.new(), Entries = {}, AllEntries = {}, Counter = 0, Limit = 3, Position = "BottomRight", Destroyed = false}, Toast)
end

function Toast:_layout()
    local viewport = self.Library.Layer.AbsoluteSize
    local offset = 24
    for _, entry in ipairs(self.Entries) do
        local root = entry.Root
        entry.UIScale.Scale = math.min(self.Library.Style.Scale, math.max(0.1, (viewport.X - 32) / root.Size.X.Offset))
        local top = self.Position ~= "BottomRight"
        root.AnchorPoint = self.Position == "TopCenter" and Vector2.new(0.5, 0) or Vector2.new(1, top and 0 or 1)
        entry.TargetPosition = UDim2.fromOffset(self.Position == "TopCenter" and viewport.X / 2 or viewport.X - 16, top and offset or viewport.Y - offset)
        self.Library.Animation:Tween(root, 0.18, {Position = entry.TargetPosition})
        offset += root.Size.Y.Offset * entry.UIScale.Scale + 18
    end
end

function Toast:_remove(entry)
    if not entry or entry.Removed or entry.Destroyed then return end
    entry.Removed = true
    Util.Remove(self.Entries, entry)
    self.Library.Animation:Tween(entry.Root, 0.15, {Position = UDim2.fromOffset(self.Library.Layer.AbsoluteSize.X + entry.Root.Size.X.Offset + 16, entry.Root.Position.Y.Offset)})
    if self.Library.Flags.DisableAnimations then entry:Destroy()
    else self.Library.Runtime:Delay(0.17 / self.Library.Flags.AnimationSpeed, function() entry:Destroy() end, entry.Scope) end
    self:_layout()
end

function Toast:Push(options)
    if self.Destroyed then return nil end
    options = type(options) == "string" and {Text = options} or options or {}
    local library = self.Library
    if options.Position == "TopRight" or options.Position == "TopCenter" or options.Position == "BottomRight" then self.Position = options.Position end
    local width = math.min(320, math.max(120, (library.Layer.AbsoluteSize.X - 32) / library.Style.Scale))
    local text = tostring(options.Text or "")
    local lines = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do lines += math.max(1, math.ceil(library.Layout:Measure(line, 12) / math.max(1, width - 32))) end
    local height = 52 + lines * 17
    local scope = Ownership.new()
    local root = Util.Create("Frame", {Name = "Toast", BackgroundColor3 = library.Theme:Get("Black"), Size = UDim2.fromOffset(width, height), Position = UDim2.fromOffset(library.Layer.AbsoluteSize.X + width + 16, library.Layer.AbsoluteSize.Y - 16)}, library.NotificationLayer)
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
    body.Position = UDim2.fromOffset(16, 36); body.Size = UDim2.new(1, -32, 0, lines * 17)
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
        local deadline = library.Runtime.Time + duration
        library.Runtime:Every(function()
            progress.Size = UDim2.fromScale(Util.Clamp((deadline - library.Runtime.Time) / duration, 0, 1), 1)
            if library.Runtime.Time >= deadline then entry:Dismiss() end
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