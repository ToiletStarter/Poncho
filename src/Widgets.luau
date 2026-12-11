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