local Signal = require("Signal")
local Util = require("Util")

local Theme = {}
Theme.__index = Theme

local defaults = {
    Window = "#0D0D10", Surface = "#141417", SurfaceRaised = "#202024", SurfaceHover = "#2B2B31",
    Stroke = "#44444B", StrokeStrong = "#72727C", Accent = "#F2F2F5", AccentSoft = "#34343B", AccentWarm = "#F2DFC0",
    Rain = "#D8D8E1", Text = "#D2D2DB", TextStrong = "#F8F8FB", TextMuted = "#9898A6", TextDisabled = "#60606A",
    Success = "#A5D6B6", Warning = "#FFD166", Error = "#FF5C5C", Info = "#E6E6EB", Black = "#000000", White = "#FFFFFF", Transparent = "#FFFFFF",
}

Theme.Presets = {
    Poncho = {Window = "#101010", Surface = "#181818", SurfaceRaised = "#262626", SurfaceHover = "#323232", Stroke = "#454545", StrokeStrong = "#787878", Accent = "#F4F4F4", AccentSoft = "#353535", AccentWarm = "#F2DFC0", Rain = "#DADADA", Text = "#D4D4D4", TextStrong = "#F8F8F8", TextMuted = "#A0A0A0", TextDisabled = "#686868", Info = "#8FB9E8"},
    Mono = {},
    Graphite = {Window = "#111214", Surface = "#191B1E", SurfaceRaised = "#222429", SurfaceHover = "#2C2F35", Stroke = "#3C3F45", StrokeStrong = "#626873", Accent = "#ECEEF2", AccentSoft = "#30343B", Text = "#D1D5DC", TextStrong = "#F4F6F8", TextMuted = "#A0A6B0", TextDisabled = "#6D737E"},
    Slate = {Window = "#101318", Surface = "#191E26", SurfaceRaised = "#232A35", SurfaceHover = "#2D3745", Stroke = "#3D4858", StrokeStrong = "#63748D", Accent = "#8FB9E8", AccentSoft = "#293C52", Text = "#D1D8E2", TextStrong = "#F2F5FA", TextMuted = "#A2ADBD"},
    Sky = {Accent = "#85D6FF", AccentSoft = "#233641", AccentWarm = "#E8EDF5", Rain = "#C2E9FF", Info = "#85D6FF"},
    Warm = {Accent = "#FFD166", AccentSoft = "#3E3420", AccentWarm = "#FFE2A3", Rain = "#F3E4C0", Info = "#FFE2A3"},
    Obsidian = {Window = "#080808", Surface = "#101010", SurfaceRaised = "#1C1C1C", SurfaceHover = "#303030", Stroke = "#393939", StrokeStrong = "#858585", Accent = "#FFFFFF", AccentSoft = "#363636", Text = "#D8D8D8", TextStrong = "#FAFAFA", TextMuted = "#ABABAB", TextDisabled = "#737373"},
    Paper = {Window = "#FAFAFC", Surface = "#F0F0F4", SurfaceRaised = "#FFFFFF", SurfaceHover = "#E3E3EA", Stroke = "#C7C7D1", StrokeStrong = "#858593", Accent = "#23232B", AccentSoft = "#DBDBE5", AccentWarm = "#4E4E60", Text = "#363642", TextStrong = "#171720", TextMuted = "#5E5E70", TextDisabled = "#9393A0", Info = "#315E91", Success = "#3D7650", Warning = "#946613", Error = "#A23737"},
    Nord = {Window = "#171C24", Surface = "#202733", SurfaceRaised = "#2A3443", SurfaceHover = "#364457", Stroke = "#46556B", StrokeStrong = "#7E93AB", Accent = "#A9CBDD", AccentSoft = "#324D60", Text = "#D0D8E3", TextStrong = "#F3F6FA", TextMuted = "#A5B2C4", TextDisabled = "#738198", Info = "#A9CBDD"},
    Rose = {Window = "#181316", Surface = "#221A20", SurfaceRaised = "#30242C", SurfaceHover = "#44323D", Stroke = "#5C4353", StrokeStrong = "#94758A", Accent = "#EDB5CD", AccentSoft = "#4F3041", Text = "#E3D1DB", TextStrong = "#FCF5F9", TextMuted = "#B79BAA", TextDisabled = "#816A78", Info = "#D8BBD7"},
    Crimson = {Window = "#151112", Surface = "#21191B", SurfaceRaised = "#302327", SurfaceHover = "#453036", Stroke = "#5C3D45", StrokeStrong = "#986672", Accent = "#ED8E9F", AccentSoft = "#502F38", Text = "#E3D3D7", TextStrong = "#FFF5F7", TextMuted = "#BB9EA6", TextDisabled = "#816D73", Info = "#D7B2C7"},
    Forest = {Window = "#101713", Surface = "#18221C", SurfaceRaised = "#23322A", SurfaceHover = "#304539", Stroke = "#40594A", StrokeStrong = "#6F957E", Accent = "#AED5B9", AccentSoft = "#304C3B", Text = "#D1DFD5", TextStrong = "#F1FCF5", TextMuted = "#9EB5A6", TextDisabled = "#6C8274", Info = "#A3CFC3"},
    Amber = {Window = "#17140E", Surface = "#231E14", SurfaceRaised = "#342C1D", SurfaceHover = "#473C28", Stroke = "#5D4E32", StrokeStrong = "#9B8258", Accent = "#EAC486", AccentSoft = "#4F4029", Text = "#E0D8C8", TextStrong = "#FFF8E9", TextMuted = "#B9AA8C", TextDisabled = "#82765F", Info = "#DCC9A6"},
    Violet = {Window = "#15121D", Surface = "#201B2C", SurfaceRaised = "#2E263E", SurfaceHover = "#403556", Stroke = "#57476F", StrokeStrong = "#8F77B2", Accent = "#C7A9EC", AccentSoft = "#49355F", Text = "#DBD1E8", TextStrong = "#F9F4FF", TextMuted = "#AF9DC4", TextDisabled = "#7B6B90", Info = "#B8BAEC"},
}

function Theme.new(animation)
    local values = {}
    for name, hex in pairs(defaults) do
        values[name] = Util.ColorFromHex(hex)
    end
    return setmetatable({Values = values, Animation = animation, Bindings = {}, BindingIndex = {}, Changed = Signal.new(), Destroyed = false, Preset = "Mono"}, Theme)
end

function Theme:Get(name)
    return self.Values[name] or self.Values.Text
end

function Theme:Set(name, value, instant)
    if self.Destroyed or defaults[name] == nil then
        return false, "unknown theme role"
    end
    value = type(value) == "string" and Util.ColorFromHex(value) or value
    if typeof(value) ~= "Color3" then
        return false, "expected color or hex"
    end
    if self.Values[name] == value then return true end
    self.Values[name] = value
    for _, binding in ipairs(table.clone(self.Bindings)) do
        if not binding.Instance.Parent then
            binding:Disconnect()
        elseif binding.Role == name then
            local nextValue = binding.Override or value
            if instant then
                self.Animation:Cancel(binding.Instance, binding.Property)
                binding.Instance[binding.Property] = nextValue
            else
                self.Animation:Tween(binding.Instance, 0.14, {[binding.Property] = nextValue})
            end
        end
    end
    self.Changed:Fire(name, value)
    return true
end

function Theme:Import(values, instant)
    if self.Destroyed then return false, "theme is destroyed" end
    if type(values) ~= "table" then return false, "expected theme values" end
    local changed = {}
    for name, value in pairs(values) do
        if defaults[name] == nil then return false, "unknown theme role" end
        local color = type(value) == "string" and Util.ColorFromHex(value) or value
        if typeof(color) ~= "Color3" then return false, "expected color or hex" end
        if self.Values[name] ~= color then changed[name] = color end
    end
    if next(changed) == nil then return true, nil, false end
    for name, color in pairs(changed) do self.Values[name] = color end
    for _, binding in ipairs(table.clone(self.Bindings)) do
        if not binding.Instance.Parent then binding:Disconnect()
        elseif changed[binding.Role] then
            local value = binding.Override or changed[binding.Role]
            if instant then
                self.Animation:Cancel(binding.Instance, binding.Property)
                binding.Instance[binding.Property] = value
            else self.Animation:Tween(binding.Instance, 0.14, {[binding.Property] = value}) end
        end
    end
    self.Changed:Fire(nil, Util.Copy(changed))
    return true, nil, true
end

function Theme:SetPreset(name, instant)
    if self.Destroyed or not Theme.Presets[name] then
        return false, "unknown preset"
    end
    local previous = self.Preset
    self.Preset = name
    local values = Util.Merge(defaults, Theme.Presets[name])
    local ok, detail, changed = self:Import(values, instant)
    if not ok then self.Preset = previous; return false, detail end
    if not changed and previous ~= name then self.Changed:Fire("Preset", name) end
    return true
end

function Theme:Export()
    return Util.Copy(self.Values)
end

function Theme:Serialize()
    local values = {}
    for name, color in pairs(self.Values) do
        values[name] = Util.ColorToHex(color)
    end
    return values
end

function Theme:Bind(instance, role, property, override)
    local properties = self.BindingIndex[instance]
    local existing = properties and properties[property]
    if existing then
        existing.Role = role
        existing.Override = override
        instance[property] = override or self:Get(role)
        return existing
    end
    local theme = self
    local binding = {Instance = instance, Role = role, Property = property, Override = override, Connected = true, Index = #self.Bindings + 1}
    function binding:Disconnect()
        if not self.Connected then
            return
        end
        self.Connected = false
        local last = table.remove(theme.Bindings)
        if last ~= self then theme.Bindings[self.Index] = last; last.Index = self.Index end
        self.Index = nil
        local indexed = theme.BindingIndex[self.Instance]
        if indexed then
            indexed[self.Property] = nil
            if next(indexed) == nil then theme.BindingIndex[self.Instance] = nil end
        end
    end
    binding.Destroy = binding.Disconnect
    properties = properties or {}
    self.BindingIndex[instance] = properties
    properties[property] = binding
    self.Bindings[#self.Bindings + 1] = binding
    instance[property] = override or self:Get(role)
    return binding
end

function Theme:Override(instance, property, value, instant)
    local properties = self.BindingIndex[instance]
    local binding = properties and properties[property]
    if not binding then return end
    binding.Override = value
    if instant then instance[property] = value or self:Get(binding.Role)
    else self.Animation:Tween(instance, 0.14, {[property] = value or self:Get(binding.Role)}) end
end

function Theme:Unbind(instance)
    local properties = self.BindingIndex[instance]
    if not properties then return end
    for _, binding in pairs(table.clone(properties)) do binding:Disconnect() end
end

function Theme:UnbindTree(root)
    self:Unbind(root)
    for _, instance in ipairs(root:GetDescendants()) do self:Unbind(instance) end
end

function Theme:Destroy()
    self.Destroyed = true
    for _, binding in ipairs(table.clone(self.Bindings)) do
        binding:Disconnect()
    end
    self.Changed:Destroy()
end

return Theme