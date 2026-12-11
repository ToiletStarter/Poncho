return function(Poncho, context)
    local function withUi(callback, options)
        options = options or {}
        options.Name = options.Name or "PonchoSearchPolish"
        options.ConfigNamespace = options.ConfigNamespace or "search_polish_contract"
        options.Intro = false
        options.AutoLoad = options.AutoLoad == true
        options.AutoSave = false
        options.DisableAnimations = options.DisableAnimations ~= false
        options.SessionKey = false
        local ui = Poncho.new(options)
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function hasError(ui, needle)
        for _, detail in ipairs(ui.Errors) do
            if tostring(detail):find(needle, 1, true) then return true end
        end
        return false
    end

    context.test("fresh styles expose Poncho controls and loaded themes win", function()
        withUi(function(ui)
            assert(ui.Version == "2.1.0-rc.3")
            assert(ui.Style.CornerRadius == 14 and ui.Style.BorderIntensity == 0.65 and ui.Style.ControlBorders == false)
            assert(ui:SetAppearance("Poncho"))
            assert(ui.Style.Density == "Comfortable" and ui.Style.CornerRadius == 14 and ui.Style.BorderIntensity == 0.65 and ui.Style.ControlBorders == false)
            ui:SetStyle({ControlBorders = true})
            assert(ui.Style.ControlBorders == true)
        end, {ConfigNamespace = "search_polish_style"})

        local first = Poncho.new({Name = "PonchoSearchSavedTheme", ConfigNamespace = "search_polish_saved_theme", Intro = false, AutoLoad = false, AutoSave = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(first) end
        assert(first:SetAppearance("Graphite"))
        assert(first:SaveConfig("saved"))
        first:Unload()

        local restored = Poncho.new({Name = "PonchoSearchSavedTheme", ConfigNamespace = "search_polish_saved_theme", Profile = "saved", Appearance = "Classic", Intro = false, AutoLoad = true, AutoSave = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(restored) end
        assert(restored.Theme.Preset == "Graphite")
        restored:Unload()
    end)

    context.test("search waits for text, prioritizes names, labels locations, and focuses the matched control", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "search", Title = "Search Window"})
            local primary = window:Tab({Name = "General"})
            local named = primary:Section({Name = "Actions"}):Button({Name = "Deploy now"})
            local commands = window:Tab({Name = "Automations"})
            local deploy = commands:SubTab({Name = "Deploy"})
            local target = deploy:Section({Name = "Commands"}):Button({Name = "Publish build"})
            local enabled = deploy:Section({Name = "Conditions"}):Toggle({Name = "Enabled", Flag = "search.enabled", Default = false})
            local hidden = deploy:Section({Name = "Conditions"}):Button({Name = "Hidden command"})
            hidden:DependsOn("search.enabled")

            assert(#ui:Search("") == 0)
            assert(#ui:Search("  \t ") == 0)
            assert(ui:Search("deploy")[1] == named)
            assert(#ui:Search("hidden") == 0)
            assert(ui:FocusWidget(hidden) == false and not hidden.Root.Visible)
            assert(enabled:Get() == false)

            local palette = ui:OpenCommandPalette()
            assert(palette and palette.Root.Name == "CommandPalette")
            local input = palette.Input or palette.Content:FindFirstChild("Search")
            local list = palette.Content:FindFirstChild("Results")
            local empty = list:FindFirstChild("NoResults")
            assert(input and empty == nil and list:FindFirstChild("Result") == nil, "blank search rendered content before typing")
            assert(input.Parent == window.SearchField and not palette.Root.Visible, "blank search is still a detached floating menu")

            input.Text = "Publish build"
            task.wait()
            local row = list:FindFirstChild("Result")
            assert(row and row:FindFirstChild("Name").Text == "Publish build")
            assert(row:FindFirstChild("Location").Text == "Automations / Deploy")

            local scopeItems = target.Scope:Count()
            local gui = game:GetService("GuiService")
            local selected = gui.SelectedObject
            assert(palette:ActivateResult(1))
            ui.Runtime:Step(0)

            assert(gui.SelectedObject == selected, "pointer search forced engine selection navigation")
            assert(window.ActiveTab == commands and commands.ActiveSubTab == deploy)
            assert(#ui.Errors == 0)
            assert(target.Control:FindFirstChild("SearchFocus"))
            ui.Runtime:Step(1)
            assert(not target.Control:FindFirstChild("SearchFocus"))
            assert(ui.Runtime:Snapshot().Timers == 0 and target.Scope:Count() == scopeItems)
            assert(palette:ActivateResult(1) == false, "a stale result remained actionable after close")
        end)
    end)

    context.test("command palette toggles from an icon and keeps reduced motion still", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "palette", Title = "Palette"})
            local anchor = Instance.new("TextButton")
            anchor.Size = UDim2.fromOffset(24, 24)
            anchor.Parent = window.Root
            local icon = Instance.new("Frame")
            icon.Name = "SearchGlyph"
            icon.Size = UDim2.fromOffset(12, 12)
            icon.Parent = anchor

            local first = ui:OpenCommandPalette({Anchor = anchor, Icon = icon, Owner = window})
            assert(first and first.Owner == window and first.Anchor == anchor)
            assert(first.Root.Rotation == 0 and icon.Rotation == 0)
            assert(first.Scale.Scale == first.BaseScale)
            assert(ui:OpenCommandPalette({Anchor = anchor, Icon = icon, Owner = window}) == nil)
            assert(first.Destroyed and #ui.Popups == 0 and icon.Rotation == 0)
        end)
    end)

    context.test("search includes widget kinds and flags, then sizes to real results", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "kind_search"}):Tab({Name = "Main"}):Section({Name = "Controls"})
            local amount = section:Slider({Name = "Amount", Flag = "range.amount", Min = 0, Max = 100})
            assert(ui:Search("slider")[1] == amount, "type search missed a control whose label used another word")
            assert(ui:Search("range.amount")[1] == amount)
            local palette = ui:OpenCommandPalette()
            assert(palette.RequestedSize.Y <= 80, "blank search allocated a full empty results panel")
            local input = palette.Input or palette.Content:FindFirstChild("Search")
            input.Text = "slider"
            task.wait()
            assert(palette.RequestedSize.Y < 200 and #palette.Results == 1, "one result retained hundreds of empty pixels")
        end)
    end)
    context.test("anchored overlays convert their parent coordinate space exactly once", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "overlay_space", Size = UDim2.fromOffset(500, 360)})
            ui.PopupLayer.Position = UDim2.fromOffset(0, -58)
            local anchor = window.SearchButton
            local popup = ui.Popup:Open(window, anchor, Vector2.new(240, 96), function() end, {Align = "End", Gap = 14})
            task.wait()
            local expected = anchor.AbsolutePosition + Vector2.new(anchor.AbsoluteSize.X - popup.RequestedSize.X * popup.BaseScale, anchor.AbsoluteSize.Y + 14 * popup.BaseScale)
            assert((popup.Root.AbsolutePosition - expected).Magnitude < 1, "popup used screen coordinates as parent-local coordinates")
            ui.TooltipLayer.Position = UDim2.fromOffset(0, -32)
            ui:_ShowTooltip("Owned tooltip", anchor)
            task.wait()
            assert(ui.Tooltip.AbsolutePosition.Y >= anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y, "tooltip drifted above its anchor")
        end)
    end)
    context.test("confirmation accepts once, cancels on escape, and releases popup ownership", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "confirm_accept", Title = "Confirm"})
            local calls = 0
            local record
            record = ui:Confirm({Owner = window, Title = "Close", Text = "Unload now?", OnConfirm = function()
                assert(record.Destroyed)
                calls += 1
                ui:Unload()
            end})
            assert(record and record.Owner == window and type(record.Accept) == "function" and type(record.Cancel) == "function")
            assert(record.Backdrop and record.Backdrop.Parent == ui.PopupLayer, "confirmation has no owned modal separation")
            local center = (ui.Layer.AbsoluteSize - record.RequestedSize * record.BaseScale) / 2
            assert(math.abs(record.Root.Position.X.Offset - center.X) < 1 and math.abs(record.Root.Position.Y.Offset - center.Y) < 1, "confirmation opened in a corner instead of centered")
            local completed, accepted = pcall(record.Accept, record)
            assert(completed and accepted == true and calls == 1 and ui.Unloading)
            assert(record:Accept() == false)
        end, {ConfigNamespace = "search_polish_confirm_accept"})

        withUi(function(ui)
            local window = ui:CreateWindow({Id = "confirm_cancel", Title = "Confirm"})
            local before = #ui.Errors
            local unsafe = ui:Confirm({Owner = window, Title = "Unsafe", Text = "Callback", OnConfirm = function() error("confirm callback failure") end})
            local completed, accepted = pcall(unsafe.Accept, unsafe)
            assert(completed and accepted == true and #ui.Errors == before + 1 and hasError(ui, "confirm callback failure"))

            local cancels = 0
            for _ = 1, 3 do
                local record = ui:Confirm({Owner = window, Title = "Cancel", Text = "Keep", OnCancel = function() cancels += 1 end})
                assert(record:Cancel() == true and record.Destroyed)
            end
            local escape = ui:Confirm({Owner = window, Title = "Escape", Text = "Keep", OnCancel = function() cancels += 1 end})
            ui.Input.Began:Fire({KeyCode = Enum.KeyCode.Escape})
            assert(escape.Destroyed and cancels == 4 and #ui.Popups == 0)
            assert(ui.Runtime:Snapshot().Timers == 0)
        end, {ConfigNamespace = "search_polish_confirm_cancel"})
    end)
end
