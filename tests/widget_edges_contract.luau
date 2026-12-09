return function(Poncho, context)
    local serial = 0

    local function withUI(callback)
        serial += 1
        local parent = context.createParent and context.createParent() or nil
        local options = {
            Name = "PonchoWidgetEdges",
            ConfigNamespace = "widget_edges_" .. tostring(serial),
            AutoLoad = false,
            AutoSave = false,
            Intro = false,
            DisableAnimations = true,
            SessionKey = false,
        }
        if parent then options.Parent = parent end
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        local section = ui:CreateWindow({Id = "widget_edges_" .. tostring(serial)}):Tab({Name = "Main"}):Section({Name = "Controls"})
        local ok, detail = xpcall(function()
            callback(ui, section)
        end, debug.traceback)
        ui:Unload()
        if parent then parent:Destroy() end
        assert(ok, detail)
    end

    context.test("binding parser rejects malformed serialized chords without throwing", function()
        withUI(function(ui)
            local malformed = {
                "Ctrl+",
                "+K",
                "Ctrl++K",
                {Key = "K", Modifiers = "LeftControl"},
                {Key = "K", Modifiers = {[2] = "LeftControl"}},
            }
            for _, value in ipairs(malformed) do
                local completed, parsed = pcall(function()
                    return ui.Input:Parse(value)
                end)
                assert(completed, "malformed binding raised instead of rejecting")
                assert(parsed == nil, "malformed binding parsed: " .. tostring(value))
            end
        end)
    end)

    context.test("unbound toggle binding modes persist their serialized envelope", function()
        withUI(function(ui, section)
            local toggle = section:Toggle({Name = "Unbound mode", Flag = "unbound_mode", Default = false, Mode = "Hold"})
            local serialized = toggle:Serialize()
            assert(type(serialized) == "table", "unbound non-toggle mode serialized as a bare value")
            assert(serialized.Value == false and serialized.Binding.Key == "None" and #serialized.Binding.Modifiers == 0 and serialized.Binding.Mode == "Hold", "unbound toggle serialization lost its binding mode")
            assert(ui:ApplyConfig({unbound_mode = serialized}) == true, "unbound toggle envelope did not restore")
            assert(toggle:Get() == false and toggle:GetBinding() == nil and toggle:GetMode() == "Hold", "unbound toggle restore changed its mode or value")
        end)
    end)

    context.test("invalid toggle binding config is rejected without unbinding", function()
        withUI(function(ui, section)
            local toggle = section:Toggle({
                Name = "Atomic binding",
                Flag = "atomic_binding",
                Default = true,
                Keybind = Enum.KeyCode.G,
                Mode = "Hold",
            })
            local before = toggle:Serialize()
            for _, binding in ipairs({
                {Key = "NotAKey", Modifiers = {}, Mode = "Hold"},
                {Key = "G", Modifiers = {}, Mode = "Broken"},
            }) do
                local applied, detail = ui:ApplyConfig({
                    atomic_binding = {Value = false, Binding = binding},
                })
                assert(applied == false and type(detail) == "string", "invalid binding config was accepted")
            end
            local after = toggle:Serialize()
            assert(toggle:Get() == true, "invalid binding config changed toggle value")
            assert(toggle:GetMode() == "Hold", "invalid binding config changed binding mode")
            assert(after.Value == before.Value and after.Binding.Key == before.Binding.Key and after.Binding.Mode == before.Binding.Mode, "invalid binding config unbound the toggle")
        end)
    end)

    context.test("keybind modes reject false while false toggle values remain valid", function()
        withUI(function(ui, section)
            local keybind = section:Keybind({Name = "Mode type", Flag = "mode_type", Default = Enum.KeyCode.G, Mode = "Hold"})
            local accepted, detail = ui:ApplyConfig({mode_type = {Key = "H", Modifiers = {}, Mode = false}})
            assert(accepted == false and type(detail) == "string", "keybind accepted a false mode")
            assert(keybind:GetBinding() == Enum.KeyCode.G and keybind:GetMode() == "Hold", "rejected keybind mode changed live state")
            local toggle = section:Toggle({Name = "Value type", Flag = "value_type", Default = true, Keybind = Enum.KeyCode.G, Mode = "Hold"})
            accepted, detail = ui:ApplyConfig({value_type = {Value = false, Binding = {Key = "H", Modifiers = {}, Mode = false}}})
            assert(accepted == false and type(detail) == "string", "toggle accepted a false binding mode")
            assert(toggle:Get() == true and toggle:GetBinding() == Enum.KeyCode.G and toggle:GetMode() == "Hold", "rejected toggle mode changed live state")
            assert(toggle:Set({Value = false, Binding = {Key = "H", Modifiers = {}, Mode = "Hold"}}, true) == true, "toggle rejected a valid false value")
            assert(toggle:Get() == false and toggle:GetBinding() == Enum.KeyCode.H and toggle:GetMode() == "Hold", "valid false value did not apply")
        end)
    end)

    context.test("input validator exceptions reject public and focus commits", function()
        withUI(function(_, section)
            local input = section:Input({
                Name = "Guarded input",
                Default = "safe",
                Validate = function(value)
                    if value == "explode" then error("validator failure") end
                    return true
                end,
            })
            local called, accepted, detail = pcall(function()
                return input:Set("explode")
            end)
            assert(called and accepted == false and type(detail) == "string", "validator exception escaped Set")
            assert(input:Get() == "safe", "validator exception changed the stored value")
            input.Control:CaptureFocus()
            task.wait()
            input.Control.Text = "explode"
            local committed = pcall(function()
                input.Control:ReleaseFocus(false)
            end)
            task.wait()
            assert(committed, "validator exception escaped FocusLost")
            assert(input:Get() == "safe" and input.Control.Text == "safe", "failed focus commit did not restore the value")
        end)
    end)

    context.test("labels measure wrapped height and active tooltips update immediately", function()
        withUI(function(ui, section)
            local label = section:Label({Name = "Wrapped", Text = string.rep("Readable wrapped content ", 16)})
            label:Refresh(160)
            assert(label.Root.Size.Y.Offset > ui.Layout:Tokens().Row, "wrapped label kept a one-row height")
            local tall = label.Root.Size.Y.Offset
            label:Set("Short")
            label:Refresh(160)
            assert(label.Root.Size.Y.Offset < tall, "label height did not shrink with its text")
            label:SetTooltip("Before")
            ui:_ShowTooltip("Before", label.Root)
            label:SetTooltip("After")
            assert(ui.Tooltip.Visible and ui.Tooltip.Text == "After", "visible tooltip retained stale text")
            label:SetTooltip(nil)
            assert(not ui.Tooltip.Visible)
        end)
    end)

    context.test("dropdown preserves false as a real option and default", function()
        withUI(function(_, section)
            local dropdown = section:Dropdown({
                Name = "Boolean selection",
                Options = {true, false},
                Default = false,
            })
            assert(dropdown:Get() == false, "false default fell through to the first option")
            assert(dropdown.Control.Text:find("false", 1, true), "false selection rendered as empty")
            assert(not dropdown.Control.Text:find("None", 1, true), "false selection rendered as no selection")
            assert(dropdown:Set(true, true) == true and dropdown:Get() == true, "true option stopped working")
            assert(dropdown:Set(false, true) == true and dropdown:Get() == false, "false option stopped working")
        end)
    end)
end
