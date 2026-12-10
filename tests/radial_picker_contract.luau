return function(Poncho, context)
    local serial = 0

    local function close(ui, detail)
        local ok, unloadDetail = xpcall(function()
            ui:Unload()
        end, debug.traceback)
        if not ok then
            error(unloadDetail, 0)
        end
        if detail then
            error(detail, 0)
        end
    end

    local function withPicker(label, callback, extra)
        serial += 1
        local options = {
            Name = "PonchoRadialPicker" .. serial,
            ConfigFolder = "PonchoContract",
            ConfigNamespace = "radial_picker_" .. label .. "_" .. serial,
            AutoLoad = false,
            AutoSave = false,
            Intro = false,
            DisableAnimations = true,
        }
        for key, value in pairs(extra or {}) do
            options[key] = value
        end
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow({Title = "Radial picker", Size = UDim2.fromOffset(440, 500)})
        local picker = window:Tab({Name = "Controls"}):Section({Name = "Color"}):ColorPicker({Name = "Accent", Flag = "accent", Default = "#336699"})
        local ok, detail = xpcall(function()
            callback(ui, picker)
        end, debug.traceback)
        close(ui, ok and nil or detail)
    end

    local function near(actual, expected, label)
        assert(math.abs(actual - expected) < 0.015, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end

    context.test("radial color picker uses shared HSV and wheel point setters", function()
        withPicker("seams", function(ui, picker)
            assert(picker:Set(Color3.fromRGB(64, 128, 192)) == true, "Color3 setter stopped working")
            local colorValue = picker:Get()
            near(colorValue.R, 64 / 255, "Color3 red")
            near(colorValue.A, 1, "Color3 alpha")
            assert(picker:Set({R = 0.2, G = 0.4, B = 0.6, A = 0.25}) == true, "RGBA setter stopped working")
            near(picker:Get().A, 0.25, "RGBA alpha")

            local record = picker:Open()
            assert(record and record.Opened, "color picker did not open")
            local wheel = record.Content:FindFirstChild("HueWheel")
            assert(wheel and wheel.ClipsDescendants and wheel:FindFirstChildOfClass("UICorner"), "picker did not build a clipped round hue wheel")

            assert(picker:SetHSV(0, 1, 1, 0.35) == true, "SetHSV did not accept a valid HSV color")
            local first = picker:Get()
            near(first.R, 1, "SetHSV red")
            near(first.G, 0, "SetHSV green")
            near(first.B, 0, "SetHSV blue")
            near(first.A, 0.35, "SetHSV alpha")

            local center = wheel.AbsolutePosition + wheel.AbsoluteSize / 2
            assert(picker:SetWheelPoint(center) == true, "SetWheelPoint did not accept the wheel center")
            local neutral = picker:Get()
            near(neutral.R, neutral.G, "wheel center red/green")
            near(neutral.G, neutral.B, "wheel center green/blue")
            near(neutral.A, 0.35, "wheel center preserves alpha")

            local right = wheel.AbsolutePosition + Vector2.new(wheel.AbsoluteSize.X, wheel.AbsoluteSize.Y / 2)
            assert(picker:SetWheelPoint(right) == true, "SetWheelPoint did not accept the wheel edge")
            local red = picker:Get()
            assert(red.R > 0.98 and red.G < 0.03 and red.B < 0.03, "wheel edge did not map to saturated red")
            assert(picker:GetColor() == Color3.new(red.R, red.G, red.B), "GetColor stopped reflecting normalized picker state")
            assert(ui:GetFlag("accent").A == red.A, "picker flag did not retain normalized alpha")
        end)
    end)

    context.test("radial picker registers its embedded wheel through its captured adapter", function()
        withPicker("asset", function(_, picker)
            local adapter = picker.Adapter
            local folders = {}
            local writes = {}
            local originalFolder = adapter.Functions.makefolder
            local originalWrite = adapter.Functions.writefile
            adapter.Functions.makefolder = function(path)
                folders[#folders + 1] = path
                return originalFolder(path)
            end
            adapter.Functions.writefile = function(path, bytes)
                writes[#writes + 1] = {Path = path, Bytes = bytes}
                return originalWrite(path, bytes)
            end
            adapter.Functions.getcustomasset = function(path)
                assert(path == "Poncho/assets/color-wheel.png", "wheel requested an unexpected asset path")
                return "rbxasset://poncho-color-wheel"
            end

            local record = picker:Open()
            local wheel = record and record.Content:FindFirstChild("HueWheel")
            local image = wheel and wheel:FindFirstChild("WheelImage")
            assert(image and image.Image == "rbxasset://poncho-color-wheel", "registered wheel asset was not rendered")
            assert(#folders >= 2 and folders[1] == "Poncho" and folders[2] == "Poncho/assets", "wheel asset did not create only its Poncho asset folders")
            assert(#writes == 1 and writes[1].Path == "Poncho/assets/color-wheel.png", "wheel asset was not written once to its owned path")
            assert(writes[1].Bytes:sub(1, 8) == "\137PNG\r\n\26\n", "wheel asset was not decoded PNG data")
        end)
    end)

    context.test("radial picker keeps working when local wheel assets are unavailable", function()
        withPicker("fallback", function(_, picker)
            picker.Adapter.Functions.getcustomasset = nil
            local record = picker:Open()
            assert(record and record.Opened, "color picker did not open without local assets")
            local wheel = record.Content:FindFirstChild("HueWheel")
            assert(wheel and wheel:FindFirstChild("WheelFallback"), "missing asset did not select the procedural wheel fallback")
            assert(type(picker.WheelAssetError) == "string" and picker.WheelAssetError:find("unavailable", 1, true), "missing asset did not expose its unavailable reason")
            assert(picker:SetHSV(0.5, 0.8, 0.7, 0.4) == true, "fallback picker did not retain HSV controls")
            local value = picker:Get()
            near(value.A, 0.4, "fallback alpha")
        end)
    end)

    context.test("radial picker preserves saturation while value is black", function()
        withPicker("black_value", function(_, picker)
            assert(picker:SetHSV(0.28, 0.74, 1, 0.8, true))
            assert(picker:SetHSV(0.28, 0.74, 0, 0.8, true))
            local hue, saturation, value = picker:_HSV()
            near(hue, 0.28, "black value hue")
            near(saturation, 0.74, "black value saturation")
            near(value, 0, "black value")
            assert(picker:SetHSV(hue, saturation, 1, 0.8, true))
            local restored = picker:GetColor()
            assert(restored.G > restored.R and restored.B < restored.G, "restoring value lost the selected saturated hue")
        end)
    end)

    context.test("radial picker exposes an immediate hex field and commits valid hex", function()
        withPicker("hex_entry", function(ui, picker)
            assert(picker:Set({R = 0.2, G = 0.4, B = 0.6, A = 0.25}) == true, "picker did not accept the alpha fixture")
            local record = picker:Open()
            local hex = record.Content:FindFirstChild("Hex")
            local status = record.Content:FindFirstChild("PickerStatus")
            local precise = record.Content:FindFirstChild("PreciseEntryButton")
            assert(hex and hex.Visible and hex.Parent == record.Content, "hex entry is hidden behind precise controls")
            assert(hex.PlaceholderText == "#RGB or #RRGGBB", "hex entry does not explain its accepted format")
            assert(hex.Text == "#336699", "hex entry did not show the current color")
            assert(status and status.Position.Y.Offset + status.Size.Y.Offset <= record.RequestedSize.Y - 16, "hex status spills below the collapsed popup")
            assert(precise, "picker did not retain optional RGB and alpha controls")
            picker.PreciseExpanded = true
            record = picker:Open()
            hex = record.Content:FindFirstChild("Hex")
            status = record.Content:FindFirstChild("PickerStatus")
            assert(hex and hex.Visible and status and status.Position.Y.Offset + status.Size.Y.Offset <= record.RequestedSize.Y - 16, "expanded hex popup is missing its visible field or clipped status")
            hex.Text = "#F80"
            hex:CaptureFocus()
            task.wait()
            hex:ReleaseFocus(false)
            task.wait()
            local value = picker:Get()
            near(value.R, 1, "hex commit red")
            near(value.G, 136 / 255, "hex commit green")
            near(value.B, 0, "hex commit blue")
            near(value.A, 0.25, "hex commit preserves alpha")
            near(ui:GetFlag("accent").A, 0.25, "hex commit did not synchronize the picker flag")
            assert(hex.Text == "#FF8800", "hex commit did not normalize the visible value")
            hex.Text = "#123456"
            hex:CaptureFocus()
            task.wait()
            hex:ReleaseFocus(false)
            task.wait()
            value = picker:Get()
            near(value.R, 18 / 255, "six-digit hex commit red")
            near(value.G, 52 / 255, "six-digit hex commit green")
            near(value.B, 86 / 255, "six-digit hex commit blue")
            near(value.A, 0.25, "six-digit hex commit preserves alpha")
            assert(hex.Text == "#123456", "six-digit hex commit did not retain its normalized value")
        end)
    end)

    context.test("radial picker rejects invalid immediate hex without changing state", function()
        withPicker("invalid_hex", function(_, picker)
            assert(picker:Set({R = 0.2, G = 0.4, B = 0.6, A = 0.25}) == true, "picker did not accept the invalid fixture")
            local record = picker:Open()
            local hex = record.Content:FindFirstChild("Hex")
            local status = record.Content:FindFirstChild("PickerStatus")
            assert(hex and hex.Visible and hex.Parent == record.Content and status and status.Visible, "immediate hex entry is not visible")
            hex.Text = "#GGGGGG"
            hex:CaptureFocus()
            task.wait()
            hex:ReleaseFocus(false)
            task.wait()
            local value = picker:Get()
            near(value.R, 0.2, "invalid hex changed red")
            near(value.G, 0.4, "invalid hex changed green")
            near(value.B, 0.6, "invalid hex changed blue")
            near(value.A, 0.25, "invalid hex changed alpha")
            assert(hex.Text == "#GGGGGG", "invalid hex was erased before it could be corrected")
            assert(status.Visible and status.Text == "Enter #RGB or #RRGGBB", "invalid hex feedback is hidden while editing")
        end)
    end)

    context.test("radial picker retries a transient embedded wheel registration failure", function()
        local ColorWheel = assert(context.modules.ColorWheel, "ColorWheel module was not preloaded by the native contract context")
        local attempts = 0
        local adapter = {
            Has = function(_, name) return name == "getcustomasset" end,
            Call = function(_, name)
                assert(name == "makefolder" or name == "writefile", "unexpected adapter call")
                return true
            end,
            Asset = function(_, assetPath)
                attempts += 1
                assert(assetPath == "Poncho/assets/color-wheel.png", "wheel retried an unexpected asset path")
                if attempts == 1 then return false, "temporary registration failure" end
                return true, "rbxasset://poncho-color-wheel"
            end,
        }
        local first = ColorWheel.Asset(adapter)
        assert(first == false, "transient registration failure unexpectedly succeeded")
        local second, asset = ColorWheel.Asset(adapter)
        assert(second and asset == "rbxasset://poncho-color-wheel" and attempts == 2, "wheel registration failure was cached instead of retried")
    end)
end
