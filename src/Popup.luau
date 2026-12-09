local Util = require("Util")
local Ownership = require("Ownership")

local Popup = {}
Popup.__index = Popup

function Popup.new(library)
    local self = setmetatable({Library = library, Scope = Ownership.new(), Entries = {}, Active = nil, Destroyed = false}, Popup)
    self.Scope:Give(library.Input.Began:Connect(function(input)
        local active = self.Active
        if not active then
            return
        end
        if input.KeyCode == Enum.KeyCode.Escape then
            self:Close()
        elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
            if not Util.Contains(active.Root, input.Position) and not Util.Contains(active.Anchor, input.Position) and not Util.Contains(active.HitArea, input.Position) then
                self:Close()
            end
        end
    end))
    return self
end

function Popup:_effectiveScale(size)
    local viewport = self.Library.Layer.AbsoluteSize
    local width = math.max(1, tonumber(size.X) or 1)
    local height = math.max(1, tonumber(size.Y) or 1)
    local styleScale = tonumber(self.Library.Style.Scale) or 1
    return math.min(styleScale, math.max(0.1, (viewport.X - 12) / width), math.max(0.1, (viewport.Y - 12) / height))
end

function Popup:_refresh(record)
    record.BaseScale = self:_effectiveScale(record.RequestedSize or Vector2.new(record.Root.Size.X.Offset, record.Root.Size.Y.Offset))
    local scale = record.Scale
    if scale then
        self.Library.Animation:Cancel(scale, "Scale")
        scale.Scale = record.BaseScale * (record.Closing and 0.98 or 1)
    end
    self:_position(record)
    local target = record.CenterTarget
    if record.Backdrop and target and target.Parent then
        record.Backdrop.Position = UDim2.fromOffset(target.AbsolutePosition.X - self.Library.PopupLayer.AbsolutePosition.X, target.AbsolutePosition.Y - self.Library.PopupLayer.AbsolutePosition.Y)
        record.Backdrop.Size = UDim2.fromOffset(target.AbsoluteSize.X, target.AbsoluteSize.Y)
    end
end

function Popup:_position(record)
    local viewport = self.Library.Layer.AbsoluteSize
    local size = record.RequestedSize
    local width, height = size.X * record.BaseScale, size.Y * record.BaseScale
    local anchor = record.Anchor
    local anchorPosition = anchor and anchor.AbsolutePosition - self.Library.PopupLayer.AbsolutePosition
    local gap = (record.Gap or 6) * record.BaseScale
    local position = record.Position or (anchorPosition and anchorPosition + Vector2.new(record.Align == "End" and anchor.AbsoluteSize.X - width or 0, anchor.AbsoluteSize.Y + gap)) or Vector2.new(16, 16)
    if record.Center then
        local target = record.CenterTarget
        if target and target.Parent then position = target.AbsolutePosition - self.Library.PopupLayer.AbsolutePosition + (target.AbsoluteSize - Vector2.new(width, height)) / 2
        else position = Vector2.new((viewport.X - width) / 2, (viewport.Y - height) / 2) end
    end
    local x = Util.Clamp(position.X, 6, math.max(6, viewport.X - width - 6))
    local y = position.Y
    if y + height > viewport.Y - 6 and anchor then
        y = anchorPosition.Y - height - gap
    end
    record.Root.Position = UDim2.fromOffset(math.floor(x), math.floor(Util.Clamp(y, 6, math.max(6, viewport.Y - height - 6))))
end

function Popup:Open(owner, anchor, size, builder, options)
    local function valid()
        return not self.Destroyed and not (owner and (owner.Destroyed or owner.Scope and owner.Scope.Destroyed))
    end
    if not valid() then
        return nil
    end
    self:Close(true)
    for _, record in ipairs(table.clone(self.Entries)) do
        record:Destroy()
    end
    if not valid() then
        return nil
    end
    options = options or {}
    local library = self.Library
    if library.Layout.ResetHovered then library.Layout:ResetHovered() end
    local scope = Ownership.new()
    local reveal = options.RevealFrom == "Top"
    local backdrop
    if options.Modal then
        backdrop = Util.Create("Frame", {Name = "ModalBackdrop", Active = true, BackgroundColor3 = library.Theme:Get("Black"), BackgroundTransparency = 0.5, Size = UDim2.fromScale(1, 1), ZIndex = 0}, library.PopupLayer)
        if options.CenterTarget then
            backdrop.Position = UDim2.fromOffset(options.CenterTarget.AbsolutePosition.X - library.PopupLayer.AbsolutePosition.X, options.CenterTarget.AbsolutePosition.Y - library.PopupLayer.AbsolutePosition.Y)
            backdrop.Size = UDim2.fromOffset(options.CenterTarget.AbsoluteSize.X, options.CenterTarget.AbsoluteSize.Y)
            library.Layout:Round(backdrop)
        end
        scope:Give(function() library:_DisposeTree(backdrop) end)
    end
    local baseScale = self:_effectiveScale(size)
    local openingScale = Util.Clamp(Util.Finite(options.OpeningScale, 0.98), 0.8, 1)
    local openingRotation = Util.Clamp(Util.Finite(options.OpeningRotation, 0), -12, 12)
    local root = Util.Create("Frame", {Name = options.Name or "Popup", Active = true, BackgroundColor3 = library.Theme:Get("SurfaceRaised"), Rotation = library.Flags.DisableAnimations and 0 or openingRotation, Size = UDim2.fromOffset(size.X, size.Y), ZIndex = 1}, library.PopupLayer)
    if reveal then root.ClipsDescendants = true; root.Rotation = 0 end
    library.Theme:Bind(root, "SurfaceRaised", "BackgroundColor3")
    library.Layout:Round(root, library.Style.CornerRadius)
    library.Layout:Stroke(root, "StrokeStrong", options.Attached and 1 or 0.2)
    local content = Util.Create("Frame", {Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), ClipsDescendants = true}, root)
    if options.Attached then content.Position = UDim2.fromOffset(4, 4); content.Size = UDim2.new(1, -8, 1, -8) end
    local scale = Util.Create("UIScale", {Scale = baseScale * (library.Flags.DisableAnimations and 1 or openingScale)}, root)
    local manager = self
    local record = {Root = root, Content = content, Backdrop = backdrop, Scope = scope, Owner = owner, Anchor = anchor, HitArea = options.HitArea, Position = options.Position, Center = options.Center == true, CenterTarget = options.CenterTarget, Attached = options.Attached == true, RevealFrom = reveal and "Top" or nil, Align = options.Align, Gap = Util.Clamp(Util.Finite(options.Gap, 6), 0, 32), RequestedSize = size, BaseScale = baseScale, Scale = scale, Name = options.Name, Kind = options.Kind, Opened = true, Destroyed = false}
    local function notifyClosing()
        if record.ClosingNotified then return end
        record.ClosingNotified = true
        if options.OnClosing then
            local ok, detail = xpcall(options.OnClosing, debug.traceback)
            if not ok then library:_Error(detail) end
        end
    end
    function record:Destroy()
        if self.Destroyed then
            return
        end
        notifyClosing()
        if self.Destroyed then return end
        self.Destroyed = true
        self.Opened = false
        if manager.Active == self then
            manager.Active = nil
        end
        Util.Remove(manager.Entries, self)
        if self.Owner and self.Owner.Scope then
            self.Owner.Scope:Remove(self)
        end
        manager.Scope:Remove(self)
        self.Scope:Destroy()
        library:_DisposeTree(self.Root)
        if options.OnClose then
            local ok, detail = xpcall(options.OnClose, debug.traceback)
            if not ok then
                library:_Error(detail)
            end
        end
    end
    function record:Close(instant)
        if not self.Opened then
            if instant then
                self:Destroy()
            end
            return
        end
        self.Opened = false
        notifyClosing()
        if manager.Active == self then
            manager.Active = nil
        end
        if instant or library.Flags.DisableAnimations then
            self:Destroy()
        else
            self.Closing = true
            if reveal then library.Animation:Tween(root, 0.16, {Size = UDim2.fromOffset(self.RequestedSize.X, 0)}, Enum.EasingStyle.Quint)
            else library.Animation:Tween(scale, 0.1, {Scale = self.BaseScale * 0.98}) end
            library.Runtime:Delay((reveal and 0.18 or 0.11) / library.Flags.AnimationSpeed, function()
                self:Destroy()
            end, scope)
        end
    end
    function record:Resize(nextSize, animate)
        self.RequestedSize = Vector2.new(math.max(80, nextSize.X), math.max(self.Attached and 24 or 80, nextSize.Y))
        local goal = UDim2.fromOffset(self.RequestedSize.X, self.RequestedSize.Y)
        if animate and not library.Flags.DisableAnimations then library.Animation:Tween(self.Root, 0.12, {Size = goal}, Enum.EasingStyle.Quint)
        else self.Root.Size = goal end
        manager:_refresh(self)
    end
    self.Entries[#self.Entries + 1] = record
    self.Active = record
    if owner and owner.Scope then
        owner.Scope:Give(record)
    else
        self.Scope:Give(record)
    end
    if not valid() or record.Destroyed then
        if not record.Destroyed then record:Destroy() end
        return nil
    end
    self:_position(record)
    local ok, detail = xpcall(function()
        builder(content, scope, record)
    end, debug.traceback)
    if not ok then
        record:Destroy()
        library:_Error(detail)
        return nil
    end
    record.Built = true
    if reveal then
        scale.Scale = record.BaseScale
        local goal = UDim2.fromOffset(record.RequestedSize.X, record.RequestedSize.Y)
        if not library.Flags.DisableAnimations then root.Size = UDim2.fromOffset(record.RequestedSize.X, 0) end
        library.Animation:Tween(root, 0.18, {Size = goal}, Enum.EasingStyle.Quint)
    else
        scale.Scale = record.BaseScale * (library.Flags.DisableAnimations and 1 or openingScale)
        library.Animation:Tween(scale, 0.12, {Scale = record.BaseScale})
        if not library.Flags.DisableAnimations and openingRotation ~= 0 then library.Animation:Tween(root, 0.16, {Rotation = 0}, Enum.EasingStyle.Quint) end
    end
    return record
end

function Popup:Close(instant)
    if self.Active then
        self.Active:Close(instant)
    end
end

function Popup:CloseOwner(owner)
    for _, record in ipairs(table.clone(self.Entries)) do
        local candidate = record.Owner
        while candidate do
            if candidate == owner then
                record:Destroy()
                break
            end
            candidate = candidate.Section or candidate.Owner or candidate.Tab or candidate.Window
            if candidate and getmetatable(candidate) == Ownership then
                break
            end
        end
    end
end

function Popup:Reflow()
    if self.Active then
        self:_refresh(self.Active)
    end
end

function Popup:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    for _, record in ipairs(table.clone(self.Entries)) do
        record:Destroy()
    end
    self.Scope:Destroy()
end

return Popup
