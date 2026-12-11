local Util = require("Util")

local Layout = {}
Layout.__index = Layout

function Layout.new(library)
    return setmetatable({Library = library, Bindings = {}, Buttons = {}, Hovered = {}, MeasureCache = {}, MeasureKeys = {}, CacheHits = 0, Measurements = 0}, Layout)
end

function Layout:Tokens()
    local style = self.Library.Style
    local compact = style.Density == "Compact"
    return {Row = compact and 32 or 38, Control = compact and 24 or 28, Gap = compact and 6 or 8, Padding = compact and 10 or 14, Header = compact and 30 or 34, Font = compact and 12 or 13, Radius = style.CornerRadius}
end

function Layout:Round(instance, radius)
    local corner = Util.Create("UICorner", {CornerRadius = UDim.new(0, radius or self.Library.Style.CornerRadius)}, instance)
    self.Bindings[corner] = {Kind = "Corner", Factor = radius == nil and 1 or radius / math.max(1, self.Library.Style.CornerRadius)}
    return corner
end

function Layout:Stroke(instance, role, transparency, control)
    local opacity = Util.Clamp(1 - (1 - (transparency or 0.35)) * self.Library.Style.BorderIntensity, 0, 1)
    if control and not self.Library.Style.ControlBorders then opacity = 1 end
    local stroke = Util.Create("UIStroke", {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1, Transparency = opacity, Color = self.Library.Theme:Get(role or "Stroke")}, instance)
    self.Library.Theme:Bind(stroke, role or "Stroke", "Color")
    self.Bindings[stroke] = {Kind = "Stroke", Transparency = transparency or 0.35, Control = control == true}
    return stroke
end

function Layout:Text(parent, text, options)
    options = options or {}
    local label = Util.Create(options.Class or "TextLabel", {
        Name = options.Name or "Text",
        BackgroundTransparency = 1,
        FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", options.Weight or Enum.FontWeight.Medium, Enum.FontStyle.Normal),
        Text = tostring(text or ""),
        TextSize = options.Size or self:Tokens().Font,
        TextColor3 = self.Library.Theme:Get(options.Role or "Text"),
        TextXAlignment = options.Align or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = options.Wrap and Enum.TextTruncate.None or Enum.TextTruncate.AtEnd,
        TextWrapped = options.Wrap == true,
        Size = options.Bounds or UDim2.fromScale(1, 1),
        ZIndex = options.ZIndex or 1,
    }, parent)
    self.Library.Theme:Bind(label, options.Role or "Text", "TextColor3")
    if label:IsA("TextBox") then
        label.ClearTextOnFocus = false
    end
    return label
end

function Layout:Measure(text, size, weight)
    text = tostring(text)
    size = size or self:Tokens().Font
    weight = weight or Enum.FontWeight.Medium
    local key = tostring(size) .. ":" .. tostring(weight) .. ":" .. text
    if self.MeasureCache[key] ~= nil then
        self.CacheHits += 1
        return self.MeasureCache[key]
    end
    self.Measurements += 1
    local params = Instance.new("GetTextBoundsParams")
    params.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", weight, Enum.FontStyle.Normal)
    params.Size = size
    params.Width = 100000
    params.Text = tostring(text)
    local ok, bounds = pcall(function()
        return game:GetService("TextService"):GetTextBoundsAsync(params)
    end)
    params:Destroy()
    local width = ok and bounds.X or game:GetService("TextService"):GetTextSize(text, size, Enum.Font.SourceSans, Vector2.new(100000, 1000)).X
    if #text <= 512 then
        if #self.MeasureKeys >= 256 then self.MeasureCache[table.remove(self.MeasureKeys, 1)] = nil end
        self.MeasureKeys[#self.MeasureKeys + 1] = key
        self.MeasureCache[key] = width
    end
    return width
end

function Layout:MeasureWrapped(text, width, size)
    text = tostring(text)
    width = math.max(1, Util.Finite(width, 1))
    size = size or self:Tokens().Font
    local key = "wrapped:" .. tostring(width) .. ":" .. tostring(size) .. ":" .. text
    if self.MeasureCache[key] then self.CacheHits += 1; return self.MeasureCache[key] end
    self.Measurements += 1
    local params = Instance.new("GetTextBoundsParams")
    params.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
    params.Text = text
    params.Size = size
    params.Width = width
    local ok, bounds = pcall(function() return game:GetService("TextService"):GetTextBoundsAsync(params) end)
    params:Destroy()
    if not ok then bounds = game:GetService("TextService"):GetTextSize(text, size, Enum.Font.SourceSans, Vector2.new(width, 100000)) end
    if #text <= 512 then
        if #self.MeasureKeys >= 256 then self.MeasureCache[table.remove(self.MeasureKeys, 1)] = nil end
        self.MeasureKeys[#self.MeasureKeys + 1] = key
        self.MeasureCache[key] = bounds
    end
    return bounds
end

function Layout:SetHovered(button, hovered, point)
    local record = self.Buttons[button]
    if not record or not button.Parent then return false end
    hovered = hovered == true and button.Selectable
    if hovered and self.Library.CanInteract and not self.Library:CanInteract(button, point) then hovered = false end
    self.Hovered[button] = hovered and true or nil
    local background = record.Background
    local color = background.Override or self.Library.Theme:Get(background.Role)
    local goal = color
    if hovered then goal = background.Role == "SurfaceRaised" and not background.Override and self.Library.Theme:Get("SurfaceHover") or color:Lerp(self.Library.Theme:Get("White"), 0.12) end
    self.Library.Animation:Tween(button, 0.1, {BackgroundColor3 = goal})
    return hovered
end

function Layout:ResetHovered()
    local pending = {}
    for button in pairs(self.Hovered) do pending[#pending + 1] = button end
    for _, button in ipairs(pending) do self:SetHovered(button, false) end
end

function Layout:Button(parent, text, scope, options)
    options = options or {}
    local button = self:Text(parent, text, {Class = "TextButton", Role = options.Role or "TextStrong", Weight = options.Weight or Enum.FontWeight.SemiBold, Size = options.TextSize, Align = options.Align or Enum.TextXAlignment.Center, Name = options.Name or "Button"})
    button.BackgroundTransparency = options.Transparent and 1 or 0
    button.BackgroundColor3 = self.Library.Theme:Get("SurfaceRaised")
    button.Selectable = true
    local background = self.Library.Theme:Bind(button, "SurfaceRaised", "BackgroundColor3")
    self:Round(button)
    local border
    if options.Border ~= false then border = self:Stroke(button, "Stroke", options.Transparent and 1 or 0.55, options.Border ~= true) end
    if not options.Transparent and options.Motion ~= false then Util.Create("UIScale", {Name = "ButtonMotion", Scale = 1}, button) end
    self.Buttons[button] = {Background = background}
    scope:Give(function() self.Hovered[button] = nil; self.Buttons[button] = nil end)
    local inset = Util.Clamp(Util.Finite(options.Padding, 8), 0, 24)
    local padding = Util.Create("UIPadding", {PaddingLeft = UDim.new(0, inset), PaddingRight = UDim.new(0, inset)}, button)
    scope:Give(button.MouseEnter:Connect(function()
        self:SetHovered(button, true, self.Library.PointerPosition and self.Library:PointerPosition())
    end))
    scope:Give(button.MouseLeave:Connect(function()
        self:SetHovered(button, false)
    end))
    scope:Give(button.SelectionGained:Connect(function()
        if border and (options.Border == true or self.Library.Style.ControlBorders) then
            border.Color = self.Library.Theme:Get("Accent")
            border.Transparency = 0
        end
    end))
    scope:Give(button.SelectionLost:Connect(function()
        if not border or not border.Parent then return end
        local record = self.Bindings[border]
        if not record then return end
        border.Color = self.Library.Theme:Get("Stroke")
        border.Transparency = record.Control and not self.Library.Style.ControlBorders and 1 or Util.Clamp(1 - (1 - record.Transparency) * self.Library.Style.BorderIntensity, 0, 1)
    end))
    return button, border, padding
end

function Layout:Apply()
    for instance, record in pairs(self.Bindings) do
        if not instance.Parent then
            self.Bindings[instance] = nil
        elseif record.Kind == "Corner" then
            instance.CornerRadius = UDim.new(0, self.Library.Style.CornerRadius * record.Factor)
        elseif record.Kind == "Stroke" then
            instance.Transparency = record.Control and not self.Library.Style.ControlBorders and 1 or Util.Clamp(1 - (1 - record.Transparency) * self.Library.Style.BorderIntensity, 0, 1)
        end
    end
end

function Layout:UnbindTree(root)
    for instance in pairs(self.Bindings) do
        if instance == root or instance:IsDescendantOf(root) then
            self.Bindings[instance] = nil
        end
    end
end

function Layout:Snapshot()
    local count = 0
    for _ in pairs(self.Bindings) do count += 1 end
    return {Bindings = count, CacheEntries = #self.MeasureKeys, CacheHits = self.CacheHits, Measurements = self.Measurements}
end

function Layout:Destroy()
    table.clear(self.Bindings)
    table.clear(self.Buttons)
    table.clear(self.Hovered)
    table.clear(self.MeasureCache)
    table.clear(self.MeasureKeys)
end

return Layout
