local Util = {}

function Util.Finite(value, fallback)
    local numeric = tonumber(value)
    if not numeric or numeric ~= numeric or math.abs(numeric) == math.huge then
        return fallback
    end
    return numeric
end

function Util.Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function Util.Round(value, decimals)
    local scale = 10 ^ (decimals or 0)
    return math.floor(value * scale + 0.5) / scale
end

function Util.Copy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local result = {}
    seen[value] = result
    for key, item in pairs(value) do
        result[Util.Copy(key, seen)] = Util.Copy(item, seen)
    end
    return result
end

function Util.Merge(base, overlay)
    local result = Util.Copy(base or {})
    for key, value in pairs(overlay or {}) do
        if type(value) == "table" and type(result[key]) == "table" then
            result[key] = Util.Merge(result[key], value)
        else
            result[key] = Util.Copy(value)
        end
    end
    return result
end

function Util.Safe(callback, ...)
    if type(callback) ~= "function" then
        return nil
    end
    local args = table.pack(...)
    local ok, result = xpcall(function()
        return callback(table.unpack(args, 1, args.n))
    end, debug.traceback)
    if not ok then
        warn(result)
        return nil, result
    end
    return result
end

function Util.Create(className, properties, parent)
    local instance = Instance.new(className)
    local finalParent = parent
    if instance:IsA("GuiObject") then
        instance.BorderSizePixel = 0
        instance.ZIndex = 1
    end
    if instance:IsA("GuiButton") then
        instance.AutoButtonColor = false
    end
    for key, value in pairs(properties or {}) do
        if key == "Parent" then
            finalParent = value
        else
            instance[key] = value
        end
    end
    instance.Parent = finalParent
    return instance
end

function Util.Bind(instance, eventName, callback)
    return instance[eventName]:Connect(callback)
end

function Util.ColorFromHex(value)
    if type(value) ~= "string" then
        return nil
    end
    local hex = value:match("^#?(%x+)$")
    if not hex then
        return nil
    end
    if #hex == 3 then
        hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2)
    end
    if #hex ~= 6 then
        return nil
    end
    return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end

function Util.ColorToHex(color)
    return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

function Util.FormatNumber(value, decimals)
    return string.format("%." .. tostring(decimals or 0) .. "f", value)
end

function Util.GetViewport()
    local camera = workspace.CurrentCamera
    return camera and camera.ViewportSize or Vector2.new(1920, 1080)
end

function Util.Contains(instance, position)
    if not instance or not instance.Parent or not instance.Visible then
        return false
    end
    local origin, size = instance.AbsolutePosition, instance.AbsoluteSize
    return position.X >= origin.X and position.Y >= origin.Y and position.X <= origin.X + size.X and position.Y <= origin.Y + size.Y
end

function Util.Visible(instance)
    while instance and not instance:IsA("ScreenGui") do
        if instance:IsA("GuiObject") and not instance.Visible then
            return false
        end
        instance = instance.Parent
    end
    return instance ~= nil
end

function Util.Remove(list, value)
    local index = table.find(list, value)
    if index then
        table.remove(list, index)
    end
end

function Util.GetOrCreate(parent, className, name)
    return parent:FindFirstChild(name) or Util.Create(className, {Name = name}, parent)
end

return Util