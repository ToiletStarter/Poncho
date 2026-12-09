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

    context.test("timed buttons wash to completion and reset when cancelled", function()
        withUI(function(ui, section)
            local calls = 0
            local button = section:Button({Name = "Hold", HoldDuration = 0.2, Callback = function() calls += 1 end})
            local wash = button.Control:FindFirstChild("HoldWash")
            assert(wash and wash.Size.X.Scale == 0, "timed button did not provide an empty hold wash")
            assert(button:Activate(0.19) == false and calls == 0, "short programmatic hold activated")
            ui.CanInteract = function() return false end
            assert(button:Activate(0.2) == true and calls == 1, "programmatic activation was blocked by pointer occlusion")
            assert(button:_BeginHold(), "timed button did not begin a hold")
            ui.Runtime:Step(0.1)
            assert(wash.Size.X.Scale > 0 and wash.Size.X.Scale < 1, "hold wash did not advance during the duration")
            local glow = button.Control:FindFirstChild("HoldGlow")
            local halo = button.Control:FindFirstChild("HoldHalo")
            assert(glow and glow.Visible and halo and halo.Transparency < 1, "hold has no luminous leading edge or glow")
            assert(button.Control:FindFirstChild("HoldCaption"), "hold fill can obscure its action label")
            button:SetEnabled(false)
            assert(wash.Size.X.Scale == 0 and calls == 1, "cancelling a hold did not reset its wash")
        end)
    end)

    context.test("timed pointer holds recheck target eligibility before activation", function()
        withUI(function(ui, section)
            local calls = 0
            local button = section:Button({Name = "Eligibility", HoldDuration = 0.2, Callback = function() calls += 1 end})
            button:Refresh(400)
            local origin = button.Control.AbsolutePosition
            local input = {UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(origin.X + 2, origin.Y + 2, 0)}
            button.Control.InputBegan:Fire(input)
            assert(button.Hold ~= nil, "pointer hold did not begin from an eligible target")
            ui.CanInteract = function() return false end
            ui.Runtime:Step(0.2)
            assert(calls == 0 and button.Hold == nil, "ineligible timed hold still activated")
        end)
    end)

    context.test("timed pointer holds recheck target eligibility on release", function()
        withUI(function(ui, section)
            local calls = 0
            local button = section:Button({Name = "Release eligibility", HoldDuration = 0, Callback = function() calls += 1 end})
            button:Refresh(400)
            local origin = button.Control.AbsolutePosition
            local input = {UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(origin.X + 2, origin.Y + 2, 0)}
            button.Control.InputBegan:Fire(input)
            assert(button.Hold ~= nil, "zero-duration pointer hold did not begin")
            ui.CanInteract = function() return false end
            ui.Input:_handleEnded(input, false)
            assert(calls == 0 and button.Hold == nil, "ineligible zero-duration release still activated")
        end)
    end)

    context.test("replaced timed hold drags cannot cancel their successor", function()
        withUI(function(ui, section)
            local calls = 0
            local button = section:Button({Name = "Replacement", HoldDuration = 0.2, Callback = function() calls += 1 end})
            button:Refresh(400)
            local origin = button.Control.AbsolutePosition
            local function press()
                return {UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(origin.X + 2, origin.Y + 2, 0)}
            end
            button.Control.InputBegan:Fire(press())
            local first = button.Hold
            assert(first ~= nil, "initial hold did not start")
            button.Control.InputBegan:Fire(press())
            assert(button.Hold ~= nil and button.Hold ~= first, "old drag callback cancelled the replacement hold")
            ui.Runtime:Step(0.2)
            assert(calls == 1, "replacement hold did not complete exactly once")
            ui.Input:CancelDrag(button)
        end)
    end)

    context.test("stale timed hold moves cannot cancel a replacement hold", function()
        withUI(function(ui, section)
            local button = section:Button({Name = "Move replacement", HoldDuration = 0.2})
            button:Refresh(400)
            local origin = button.Control.AbsolutePosition
            local firstInput = {UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(origin.X + 2, origin.Y + 2, 0)}
            local replacementInput = {UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(origin.X + 3, origin.Y + 3, 0)}
            button.Control.InputBegan:Fire(firstInput)
            local first = button.Hold
            local replaced = false
            ui.CanInteract = function()
                if not replaced then
                    replaced = true
                    button:_BeginHold(replacementInput)
                end
                return false
            end
            ui.Input:_handleMoved({UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(origin.X + 4, origin.Y + 4, 0)}, false)
            assert(replaced and button.Hold ~= nil and button.Hold ~= first, "stale move callback cancelled the replacement hold")
            ui.Input:CancelDrag(button)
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
