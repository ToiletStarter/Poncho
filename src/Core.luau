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