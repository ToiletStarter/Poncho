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