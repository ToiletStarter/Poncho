return function(Poncho, context)
    local serial = 0

    local function withUI(callback)
        serial += 1
        local ui = Poncho.new({
            Name = "PonchoWidgetUX",
            ConfigNamespace = "widget_ux_" .. tostring(serial),
            AutoLoad = false,
            AutoSave = false,
            Intro = false,
            DisableAnimations = true,
            SessionKey = false,
        })
        if context.prepare then context.prepare(ui) end
        local section = ui:CreateWindow({Id = "widget_ux_" .. tostring(serial)}):Tab({Name = "Main"}):Section({Name = "Controls"})
        local ok, detail = xpcall(function()
            callback(ui, section)
        end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function sameColor(actual, expected, label)
        assert(math.abs(actual.R - expected.R) < 0.001 and math.abs(actual.G - expected.G) < 0.001 and math.abs(actual.B - expected.B) < 0.001, label)
    end

    context.test("tooltips use an explicit info affordance and refresh in place", function()
        withUI(function(ui, section)
            local label = section:Label({Name = "Context", Text = "Details", Tooltip = "Before"})
            local info = label.Info
            assert(info and info.Visible and info ~= label.Root, "tooltip did not create a visible info affordance")
            assert(label.ControlContainer.Size.X.Offset <= -20, "info affordance overlaps label content")
            ui:_ShowTooltip("Before", info)
            label:SetTooltip("After")
            assert(ui.Tooltip.Visible and ui.Tooltip.Text == "After" and ui.TooltipAnchor == info, "SetTooltip did not refresh the active info tooltip")
            label:SetTooltip(nil)
            assert(not info.Visible and not ui.Tooltip.Visible, "clearing tooltip did not hide the info affordance")
        end)
    end)

    context.test("sliders update values immediately and return their thumb after cancellation", function()
        withUI(function(ui, section)
            local changes = 0
            local slider = section:Slider({Name = "Amount", Min = 0, Max = 100, Default = 0, Callback = function() changes += 1 end})
            local bar = slider.Root:FindFirstChild("SliderBar", true)
            local thumb = slider.Root:FindFirstChild("Thumb", true)
            local scale = thumb and thumb:FindFirstChild("DragScale")
            assert(scale and scale.Scale == 1, "slider did not provide a resting thumb scale")
            slider:_SetDragging(true)
            assert(scale.Scale > 1, "slider thumb did not grow during a drag")
            assert(slider:SetFromPosition(Vector2.new(bar.AbsolutePosition.X + bar.AbsoluteSize.X * 0.75, bar.AbsolutePosition.Y)))
            assert(slider:Get() > slider.Min and changes == 1, "slider callback lagged behind its value")
            slider:SetEnabled(false)
            assert(scale.Scale == 1, "disabling a slider did not restore its thumb")
            ui.CanInteract = function() return false end
            assert(not slider:_CanInteract(bar, bar.AbsolutePosition), "widget interaction guard ignored occlusion")
        end)
    end)

    context.test("timed buttons use a warm themed wash with a contrasting caption and reset", function()
        withUI(function(ui, section)
            local calls = 0
            local button = section:Button({Name = "Hold", HoldDuration = 0.2, Callback = function() calls += 1 end})
            local wash = button.Control:FindFirstChild("HoldWash")
            local caption = button.Control:FindFirstChild("HoldCaption")
            local sandy = Color3.fromRGB(255, 239, 205)
            local strong = Color3.fromRGB(235, 79, 100)
            local contrast = Color3.fromRGB(26, 21, 16)
            sameColor(ui.Theme:Get("AccentWarm"), Color3.fromRGB(242, 223, 192), "default hold theme is not the requested sandy pastel")
            assert(ui:SetTheme({Accent = strong, AccentWarm = sandy, Window = contrast}, true), "fixture theme was rejected")
            assert(wash and wash.Size.X.Scale == 0, "timed button did not provide an empty hold wash")
            assert(wash.ClipsDescendants, "hold wash can render its contrast label past the completed area")
            sameColor(wash.BackgroundColor3, sandy, "hold wash ignored the warm pastel theme role")
            assert(wash.BackgroundTransparency <= 0.35, "hold wash is too transparent to read")
            assert(button:Activate(0.19) == false and calls == 0, "short programmatic hold activated")
            ui.CanInteract = function() return false end
            assert(button:Activate(0.2) == true and calls == 1, "programmatic activation was blocked by pointer occlusion")
            assert(button:_BeginHold(), "timed button did not begin a hold")
            ui.Runtime:Step(0.1)
            assert(wash.Size.X.Scale > 0 and wash.Size.X.Scale < 1, "hold wash did not advance during the duration")
            local glow = button.Control:FindFirstChild("HoldGlow")
            local halo = button.Control:FindFirstChild("HoldHalo")
            local fillCaption = wash:FindFirstChild("HoldWashCaption")
            assert(glow and glow.Visible and halo and halo.Transparency < 1, "hold has no luminous leading edge or glow")
            assert(caption and fillCaption, "hold fill can obscure its action label")
            sameColor(caption.TextColor3, ui.Theme:Get("TextStrong"), "hold base caption lost contrast before completion")
            sameColor(fillCaption.TextColor3, contrast, "hold fill does not provide a contrasting label")
            button:_CancelHold()
            assert(wash.Size.X.Scale == 0, "cancelling a hold did not reset its wash")
            sameColor(caption.TextColor3, ui.Theme:Get("TextStrong"), "cancelled hold did not restore its label color")
            assert(button:_BeginHold(), "timed button could not restart after cancellation")
            ui.Runtime:Step(0.1)
            button:SetEnabled(false)
            assert(wash.Size.X.Scale == 0 and calls == 1, "cancelling a hold did not reset its wash")
            sameColor(caption.TextColor3, ui.Theme:Get("TextDisabled"), "disabled hold did not restore its disabled label color")
        end)
    end)

    context.test("silent Always keybind setup preserves active state without activation callbacks", function()
        withUI(function(_, section)
            local constructedCallbacks, constructedSignals = 0, 0
            local constructed = section:Keybind({Name = "Constructed always", Default = "K", Mode = "Always", Callback = function() constructedCallbacks += 1 end})
            constructed.Activated:Connect(function() constructedSignals += 1 end)
            assert(constructed.Active, "silent Always construction did not retain active state")
            task.wait()
            task.wait()
            assert(constructedCallbacks == 0 and constructedSignals == 0, "silent Always construction dispatched activation")

            local callbacks, signals = 0, 0
            local binding = section:Keybind({Name = "Updated always", Default = "K", Mode = "Disabled", Callback = function() callbacks += 1 end})
            binding.Activated:Connect(function() signals += 1 end)
            assert(binding:SetMode("Always", true) and binding.Active, "silent SetMode did not retain Always state")
            task.wait()
            task.wait()
            assert(callbacks == 0 and signals == 0, "silent SetMode dispatched initial Always activation")
            assert(binding:SetKeybind(Enum.KeyCode.J, true) and binding.Active, "silent SetKeybind did not retain Always state")
            task.wait()
            task.wait()
            assert(callbacks == 0 and signals == 0, "silent SetKeybind dispatched initial Always activation")
            assert(binding:SetMode("Disabled", true))
            assert(binding:SetMode("Always") and binding.Active, "non-silent SetMode did not activate Always state")
            task.wait()
            task.wait()
            assert(callbacks == 1 and signals == 1, "non-silent initial Always activation was suppressed")
        end)
    end)

    context.test("binding capture rejects the engine zero key without relying on its name", function()
        withUI(function(ui, section)
            local none
            for _, key in ipairs(Enum.KeyCode:GetEnumItems()) do if key.Value == 0 then none = key; break end end
            assert(none and ui.Input:Parse(none) == nil, "zero key became a usable binding")
            local binding = section:Keybind({Name = "Capture", Default = "K"})
            local token = binding:Capture()
            assert(token and binding.Capturing, "binding capture did not open")
            ui.Input:_handleBegan({UserInputType = Enum.UserInputType.Keyboard, KeyCode = none}, false)
            assert(binding.Capturing, "zero key completed capture")
            token:Cancel()
            assert(not binding.Capturing and binding:GetBinding() == Enum.KeyCode.K, "cancelled capture lost its prior binding")
        end)
    end)

    context.test("dropdowns unfold from their fields without unrequested search chrome", function()
        withUI(function(ui, section)
            local dropdown = section:Dropdown({Name = "Mode", Options = {"One", "Two"}, Default = "One"})
            task.wait()
            local record = dropdown:Open()
            assert(record and record.Attached and record.RevealFrom == "Top" and record.Gap == 0, "dropdown did not request an attached top reveal")
            assert(math.abs(record.RequestedSize.X - dropdown.Control.AbsoluteSize.X / ui.Style.Scale) < 0.01, "dropdown width did not match its field")
            assert(record.Content:FindFirstChild("Search") == nil and record.Content:FindFirstChild("DropdownHeader") == nil, "plain dropdown added extra chrome")
            dropdown:Close()
            local searchable = section:Dropdown({Name = "Filter", Options = {"One", "Two"}, Default = "One", Search = true})
            local searchableRecord = searchable:Open()
            assert(searchableRecord.Content:FindFirstChild("Search"), "searchable dropdown omitted its requested search field")
        end)
    end)
end
