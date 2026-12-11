return function(Poncho, context)
    local serial = 0

    local function trace(detail)
        if debug and type(debug.traceback) == "function" then
            return debug.traceback(tostring(detail), 2)
        end
        return tostring(detail)
    end

    local function guiParent()
        if type(gethui) == "function" then
            local ok, parent = pcall(gethui)
            if ok and parent then
                return parent
            end
        end
        return game:GetService("CoreGui")
    end

    local function rootCount(name)
        local count = 0
        for _, child in ipairs(guiParent():GetChildren()) do
            if child.Name == name then
                count += 1
            end
        end
        return count
    end

    local function runToken()
        local environment = _G
        if type(getgenv) == "function" then
            local ok, value = pcall(getgenv)
            if ok and type(value) == "table" then
                environment = value
            end
        end
        local value = tostring(environment.__PONCHO_TEST_RUN or "local")
        value = value:gsub("[^%w_-]", "_")
        return value:sub(1, 24)
    end

    local function makeUi(label, extra)
        serial += 1
        local namespace = string.format("ui_%s_%02d", runToken(), serial)
        local options = {}
        for key, value in pairs(extra or {}) do
            options[key] = value
        end
        options.Name = "PonchoContract_" .. namespace
        options.ConfigFolder = "PonchoContract"
        options.ConfigNamespace = namespace
        options.Profile = "default"
        options.AutoLoad = false
        options.AutoSave = false
        options.Intro = false
        local rootsBefore = rootCount(options.Name)
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        return ui, options.Name, rootsBefore
    end

    local function withUi(label, callback, extra)
        local ui, name, before = makeUi(label, extra)
        assert(rootCount(name) == before + 1, "library did not create exactly one owned root for " .. label)

        local ok, detail = xpcall(function()
            callback(ui)
        end, trace)
        local unloaded, unloadDetail = xpcall(function()
            ui:Unload()
            assert(rootCount(name) == before, "owned root count did not return to baseline for " .. label)
        end, trace)

        if not unloaded then
            error(unloadDetail, 0)
        end
        if not ok then
            error(detail, 0)
        end
    end

    local function keyboard(key)
        return {
            UserInputType = Enum.UserInputType.Keyboard,
            KeyCode = key,
            Position = Vector2.new(0, 0),
        }
    end

    local function assertNear(actual, expected, label)
        assert(math.abs(actual - expected) < 2, string.format("%s expected %.3f, got %.3f", label, expected, actual))
    end

    local function resizeDelta(size, minimum, maximum)
        local grow = math.floor(maximum - size - 4)
        if grow >= 4 then
            return math.min(16, grow)
        end
        local shrink = math.floor(size - minimum - 4)
        assert(shrink >= 4, "viewport is too constrained for resize verification")
        return -math.min(16, shrink)
    end

    context.test("builder API exposes state and restores ownership baselines", function()
        withUi("builder", function(ui)
            local baseline = ui:Snapshot()
            local ownerBaseline = ui.Owner:Count()
            local window = ui:CreateWindow({
                Title = "Builder contract",
                Size = UDim2.fromOffset(440, 360),
            })
            local tab = window:Tab({Name = "Main"})
            local section = tab:Section({Name = "Controls", Columns = 2})
            local changed = false
            local toggle = section:Toggle({Name = "Builder toggle", Flag = "builder_toggle", Default = false})
            local slider = section:Slider({Name = "Builder slider", Flag = "builder_slider", Min = 0, Max = 10, Default = 2})
            local dropdown = section:Dropdown({Name = "Builder dropdown", Flag = "builder_dropdown", Options = {"Alpha", "Beta"}, Default = "Alpha"})
            local color = section:ColorPicker({Name = "Builder color", Flag = "builder_color", Default = "#102030"})
            local keybind = section:Keybind({Name = "Builder keybind", Flag = "builder_keybind", Default = Enum.KeyCode.J})
            local input = section:Input({Name = "Builder input", Flag = "builder_input", Default = "idle"})
            local activations = 0
            local button = section:Button({Name = "Builder button", Callback = function()
                activations += 1
            end})
            local label = section:Label({Name = "Builder label", Text = "ready"})
            local subtab = tab:SubTab({Name = "Advanced"})
            local sublabel = subtab:Section({Name = "Details"}):Label({Name = "Builder sublabel", Text = "present"})

            toggle:OnChanged(function(value)
                changed = value
            end)
            toggle:Set(true)
            slider:Set(7)
            dropdown:Set("Beta")
            color:Set("#336699")
            keybind:SetKeybind(Enum.KeyCode.K)
            input:Set("updated")
            label:Set("updated label")
            assert(button:Activate() == true, "button handle did not activate")

            assert(window.ActiveTab == tab and tab.Page.Visible, "first tab was not selected")
            assert(toggle:Get() == true and changed == true, "toggle Set/Get/OnChanged contract failed")
            assert(slider:Get() == 7, "slider Set/Get contract failed")
            assert(dropdown:Get() == "Beta", "dropdown Set/Get contract failed")
            assert(color:GetColor() == Color3.fromRGB(51, 102, 153), "color picker Set/Get contract failed")
            assert(keybind:Get() == "K", "keybind Set/Get contract failed")
            assert(input:Get() == "updated", "input Set/Get contract failed")
            assert(label:Get() == "updated label" and sublabel:Get() == "present", "label builder contract failed")
            assert(activations == 1, "button callback did not run")
            assert(ui.FlagWidgets.builder_toggle == toggle, "toggle flag was not registered")
            assert(#ui:Search("builder slider") == 1, "builder-created widget was not searchable")

            local built = ui:Snapshot()
            assert(built.Windows == baseline.Windows + 1, "window count did not reflect builder output")
            assert(built.Widgets == baseline.Widgets + 9, "widget count did not reflect builder output")
            assert(built.Flags.builder_toggle == true and built.Flags.builder_slider == 7, "flag snapshot did not reflect widget state")

            window:Destroy()
            local restored = ui:Snapshot()
            assert(restored.Windows == baseline.Windows, "destroyed window remained registered")
            assert(restored.Widgets == baseline.Widgets, "destroyed widgets remained registered")
            assert(restored.Bindings == baseline.Bindings, "destroyed keybind remained registered")
            assert(restored.Runtime.Jobs == baseline.Runtime.Jobs, "destroyed builder resources left runtime work")
            assert(ui.Owner:Count() == ownerBaseline, "library ownership count did not return to baseline")
            assert(next(ui.FlagWidgets) == nil and next(ui.Loaded) == nil, "destroyed flags remained registered")
        end)
    end)

    context.test("invalid ApplyConfig is atomic and preserves live values", function()
        withUi("invalid_config", function(ui)
            local window = ui:CreateWindow({Title = "Atomic config", Size = UDim2.fromOffset(360, 260)})
            local section = window:Tab({Name = "Main"}):Section({Name = "Values"})
            local toggle = section:Toggle({Name = "Enabled", Flag = "atomic_toggle", Default = true})
            local slider = section:Slider({Name = "Amount", Flag = "atomic_amount", Min = 0, Max = 20, Default = 7})
            local dropdown = section:Dropdown({Name = "Mode", Flag = "atomic_mode", Options = {"Alpha", "Beta"}, Default = "Beta"})
            local before = ui:Snapshot().Flags

            local ok, detail = ui:ApplyConfig({
                atomic_toggle = false,
                atomic_amount = 11,
                atomic_mode = "Not an option",
            })
            assert(ok == false and type(detail) == "string", "invalid dropdown config was accepted")
            assert(toggle:Get() == true, "failed config changed a prior toggle")
            assert(slider:Get() == 7, "failed config changed a prior slider")
            assert(dropdown:Get() == "Beta", "failed config changed the invalid dropdown")
            local after = ui:Snapshot().Flags
            assert(after.atomic_toggle == before.atomic_toggle, "failed config changed saved toggle state")
            assert(after.atomic_amount == before.atomic_amount, "failed config changed saved slider state")
            assert(after.atomic_mode == before.atomic_mode, "failed config changed saved dropdown state")

            local notTable = ui:ApplyConfig("not a table")
            assert(notTable == false, "non-table config was accepted")
            assert(toggle:Get() == true and slider:Get() == 7 and dropdown:Get() == "Beta", "non-table config changed live state")
        end)
    end)

    context.test("dropdown opens filters rows and closes through its handle", function()
        withUi("dropdown", function(ui)
            local window = ui:CreateWindow({Title = "Dropdown contract", Size = UDim2.fromOffset(360, 260)})
            local dropdown = window:Tab({Name = "Main"}):Section({Name = "Choices"}):Dropdown({
                Name = "Searchable choice",
                Options = {"Alpha", "Bravo", "Gamma"},
                Default = "Alpha",
                Search = true,
            })
            task.wait()

            local record = dropdown:Open()
            assert(record ~= nil and record.Opened == true, "dropdown did not open")
            assert(ui.Popup.Active == record and dropdown.Popup == record.Root, "dropdown did not become active popup")
            local search = record.Content:FindFirstChild("Search")
            local list = record.Content:FindFirstChild("Options")
            assert(search and list, "searchable dropdown did not build filter controls")
            search.Text = "br"
            task.wait()

            local visible = {}
            for _, child in ipairs(list:GetChildren()) do
                if child:IsA("GuiButton") and child.Visible then
                    visible[#visible + 1] = child.Text
                end
            end
            assert(#visible == 1 and visible[1]:find("Bravo", 1, true) ~= nil, "dropdown filter did not hide non-matching options")

            dropdown:Close()
            assert(record.Opened == false and ui.Popup.Active == nil, "dropdown close did not clear active popup state")
            record:Close(true)
            assert(record.Destroyed == true and dropdown.Popup == nil and #ui.Popups == 0, "dropdown close did not release its popup")
        end)
    end)

    context.test("keybind activates releases and captures a replacement binding", function()
        withUi("keybind", function(ui)
            local window = ui:CreateWindow({Title = "Keybind contract", Size = UDim2.fromOffset(360, 240)})
            local states = {}
            local bind = window:Tab({Name = "Main"}):Section({Name = "Input"}):Keybind({
                Name = "Hold action",
                Default = Enum.KeyCode.H,
                Mode = "Hold",
                Callback = function(active)
                    states[#states + 1] = active
                end,
            })

            local hold = keyboard(Enum.KeyCode.H)
            ui.Input:_Handle(hold, false, true)
            ui.Input:_Handle(hold, true, false)
            task.wait()
            assert(states[1] == true and states[2] == false, "hold keybind did not publish activation and processed release")
            assert(bind.Active == false and bind:GetMode() == "Hold", "hold keybind remained active after release")

            bind:Capture()
            assert(bind.Capturing == true and ui.Input.Capturing ~= nil, "keybind did not enter capture mode")
            ui.Input:_Handle(keyboard(Enum.KeyCode.Escape), false, true)
            assert(bind.Capturing == false and bind:Get() == "H", "Escape capture cancel changed the binding")

            bind:Capture()
            local replacement = keyboard(Enum.KeyCode.K)
            ui.Input:_Handle(replacement, false, true)
            ui.Input:_Handle(replacement, false, false)
            assert(bind.Capturing == false and bind:Get() == "K", "keybind capture did not install the replacement binding")
            assert(bind:GetBinding() == Enum.KeyCode.K, "keybind capture did not expose the parsed binding")
        end)
    end)

    context.test("resize harness preserves the top-left corner across scales", function()
        withUi("resize", function(ui)
            task.wait()
            for _, requestedScale in ipairs({0.75, 1, 1.25}) do
                ui:SetStyle({Scale = requestedScale})
                local window = ui:CreateWindow({
                    Title = "Resize " .. tostring(requestedScale),
                    Position = UDim2.fromOffset(260, 190),
                    Size = UDim2.fromOffset(240, 180),
                    MinimumSize = Vector2.new(160, 120),
                })
                window:Refresh()
                local scale = window.Scale.Scale
                local viewport = ui.Layer.AbsoluteSize
                assert(scale > 0 and viewport.X > 0 and viewport.Y > 0, "resize test did not receive a layout viewport")

                local startPosition = window.Root.Position
                local startSize = Vector2.new(window.Root.Size.X.Offset, window.Root.Size.Y.Offset)
                local maxWidth = math.max(window.MinimumSize.X, (viewport.X - 16) / scale)
                local maxHeight = math.max(window.MinimumSize.Y, (viewport.Y - 16) / scale)
                local logicalX = resizeDelta(startSize.X, window.MinimumSize.X, maxWidth)
                local logicalY = resizeDelta(startSize.Y, window.MinimumSize.Y, maxHeight)
                local pointer = Vector2.new(320, 220)
                local fakeInput = {
                    UserInputType = Enum.UserInputType.MouseButton1,
                    KeyCode = nil,
                    Position = pointer,
                }

                window:BeginResize(fakeInput)
                window:ResizeTo(pointer + Vector2.new(logicalX * scale, logicalY * scale))
                assertNear(window.Root.Position.X.Offset, startPosition.X.Offset, "resize changed top-left X at scale " .. tostring(requestedScale))
                assertNear(window.Root.Position.Y.Offset, startPosition.Y.Offset, "resize changed top-left Y at scale " .. tostring(requestedScale))
                assertNear(window.LogicalSize.X, startSize.X + logicalX, "resize width did not convert pointer scale " .. tostring(requestedScale))
                assertNear(window.LogicalSize.Y, startSize.Y + logicalY, "resize height did not convert pointer scale " .. tostring(requestedScale))
                ui.Input:CancelDrag(window)
                window:Destroy()
            end
        end)
    end)

    context.test("rapid hide show preserves selected tab and window visibility", function()
        withUi("rapid_visibility", function(ui)
            local window = ui:CreateWindow({Title = "Rapid visibility", Size = UDim2.fromOffset(360, 260)})
            local first = window:Tab({Name = "First"})
            first:Section({Name = "First section"}):Label({Name = "First label", Text = "first"})
            local second = window:Tab({Name = "Second"})
            second:Section({Name = "Second section"}):Label({Name = "Second label", Text = "second"})
            second:Select(true)

            for _ = 1, 5 do
                window:SetVisible(false)
                window:SetVisible(true)
            end
            ui.Runtime:Step(1)

            assert(window.Visible == true and window.Root.Visible == true, "rapid show left the window hidden")
            assert(window.ActiveTab == second and second.Page.Visible, "rapid show lost selected tab state")
            assert(first.Page.Visible == false, "rapid show exposed an inactive tab")
        end)
    end)

    context.test("notifications use contract colors and enforce normal cap with priority bypass", function()
        withUi("notifications", function(ui)
            local info = ui:Notify({Type = "Info", Text = "style contract", Duration = 2})
            assert(info ~= nil and info.Root.BackgroundColor3 == ui.Theme:Get("Black"), "notification card did not use black surface")
            assert(info.Progress.BackgroundColor3 == ui.Theme:Get("White"), "notification duration rail did not use white")
            assert(info.Root:FindFirstChild("DurationTrack") ~= nil, "notification duration rail was not created")

            for index = 1, ui.Toast.Limit + 1 do
                ui:Notify({Type = "Success", Text = "normal " .. tostring(index), Duration = 0})
            end
            local priority = ui:Notify({Type = "Warning", Text = "priority", Duration = 0, Priority = true})
            local normal, foundPriority = 0, false
            for _, entry in ipairs(ui.Toast.Entries) do
                if entry.Priority then
                    foundPriority = foundPriority or entry == priority
                else
                    normal += 1
                end
            end
            assert(normal == ui.Toast.Limit, "normal notification cap was not enforced")
            assert(foundPriority and #ui.Toast.Entries == ui.Toast.Limit + 1, "priority notification did not bypass normal cap")
        end, {DisableAnimations = true})
    end)

    context.test("destroyed widgets unregister flags and permit replacement", function()
        withUi("flags", function(ui)
            local window = ui:CreateWindow({Title = "Flag contract", Size = UDim2.fromOffset(340, 240)})
            local section = window:Tab({Name = "Main"}):Section({Name = "Flags"})
            local flag = "reusable_flag"
            local first = section:Toggle({Name = "First flag", Flag = flag, Default = false})
            assert(ui.FlagWidgets[flag] == first and ui:Snapshot().Flags[flag] == false, "flag was not registered")

            first:Destroy()
            assert(ui.FlagWidgets[flag] == nil and ui.Loaded[flag] == nil, "destroyed flag remained registered")
            assert(#ui:Search("first flag") == 0, "destroyed widget remained searchable")

            local replacement = section:Toggle({Name = "Replacement flag", Flag = flag, Default = true})
            assert(ui.FlagWidgets[flag] == replacement and replacement:Get() == true, "released flag could not be reused")
            section:Destroy()
            assert(ui.FlagWidgets[flag] == nil and ui.Loaded[flag] == nil, "section destruction did not unregister descendant flag")
        end)
    end)

    context.test("settings callbacks update style and wire the menu key", function()
        withUi("settings", function(ui)
            local window = ui:CreateWindow({Title = "Settings contract", Size = UDim2.fromOffset(440, 520)})
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            assert(controls.Preset and controls.Density and controls.Scale and controls.ReducedMotion and controls.MenuKey, "settings builder did not expose controls")

            controls.Preset:Set("Sky")
            controls.Density:Set("Compact")
            controls.Radius:Set(6)
            controls.Scale:Set(1.15)
            controls.ReducedMotion:Set(true)
            assert(ui.Theme.Preset == "Sky", "palette callback did not update theme")
            assert(ui.Style.Density == "Compact" and ui.Style.CornerRadius == 6, "appearance callbacks did not update style")
            assertNear(ui.Style.Scale, 1.15, "scale callback")
            assert(ui.Flags.DisableAnimations == true, "reduced-motion callback did not update library state")

            local bindings = #ui.Input.Binds
            controls.MenuKey:SetKeybind(Enum.KeyCode.F8)
            assert(ui.Input:Label(ui.ToggleKey) == "F8", "menu key control did not call SetToggleKey")
            assert(#ui.Input.Binds == bindings, "menu key rebinding leaked an input record")
            ui.Input:_Handle(keyboard(Enum.KeyCode.F8), false, true)
            ui.Input:_Handle(keyboard(Enum.KeyCode.F8), false, false)
            task.wait()
            assert(ui.Visible == false, "configured menu key did not toggle library visibility")
            ui:SetVisible(true)
        end)
    end)
end
