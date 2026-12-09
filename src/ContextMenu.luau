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