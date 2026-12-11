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
