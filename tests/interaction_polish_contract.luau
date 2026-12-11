return function(Poncho, context)
    local function withUi(callback)
        local ui = Poncho.new({Name = "PonchoInteractionPolish", ConfigNamespace = "interaction_polish", SessionKey = false, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true})
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function key()
        return {UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.RightShift, Position = Vector3.new()}
    end

    context.test("pointer routing rejects covered windows and controls behind an owned popup", function()
        withUi(function(ui)
            local lower = ui:CreateWindow({Id = "under", Size = UDim2.fromOffset(600, 480)})
            local button = lower:Tab({Name = "Main"}):Section({Name = "Controls"}):Button({Name = "Under"})
            lower.Root.Position = UDim2.fromOffset(100, 100)
            local upper = ui:CreateWindow({Id = "over", Size = UDim2.fromOffset(600, 480)})
            upper.Root.Position = lower.Root.Position
            task.wait()
            local point = button.Control.AbsolutePosition + button.Control.AbsoluteSize / 2
            assert(not ui:CanInteract(button.Control, point), "covered window accepted the pointer")
            upper:SetVisible(false, true)
            assert(ui:CanInteract(button.Control, point))
            ui.Layout:SetHovered(button.Control, true, point)
            local popup = ui.Popup:Open(button, nil, Vector2.new(200, 100), function() end, {Position = point - ui.PopupLayer.AbsolutePosition - Vector2.new(8, 8)})
            assert(not ui.Layout.Hovered[button.Control], "menu retained a hover state behind itself")
            task.wait()
            assert(not ui:CanInteract(button.Control, point), "control behind the menu accepted the pointer")
            assert(ui:CanInteract(popup.Root, point), "front menu rejected its own pointer")
            popup:Close(true)
            assert(ui:CanInteract(button.Control, point))
        end)
    end)

    context.test("button hover changes contrast without changing geometry", function()
        withUi(function(ui)
            local button = ui:CreateWindow({Id = "stationary_hover"}):Tab({Name = "Main"}):Section({Name = "Controls"}):Button({Name = "Stationary"})
            local root = button.Control
            local position, size, color = root.Position, root.Size, root.BackgroundColor3
            local point = root.AbsolutePosition + root.AbsoluteSize / 2
            assert(ui.Layout:SetHovered(root, true, point))
            local motion = root:FindFirstChild("ButtonMotion")
            assert(root.Position == position and root.Size == size and (not motion or motion.Scale == 1), "hover translated or scaled the button")
            assert(root.BackgroundColor3 ~= color, "hover has no visual feedback")
            ui.Layout:SetHovered(root, false)
            assert(root.BackgroundColor3 == color)
        end)
    end)

    context.test("loader uses a real progress track without a rain loop", function()
        withUi(function(ui)
            ui.Flags.DisableAnimations = false
            ui.RainEnabled = true
            ui:PlayIntro({Manual = true, Text = "Preparing preview"})
            assert(ui.IntroCard:FindFirstChild("ProgressTrack"), "loader is still a thin decorative line")
            assert(not ui.RainConnection and not ui.IntroCard:FindFirstChild("Rain", true), "loader still emits rain")
            assert(ui:SetIntroProgress(0.5, "Halfway", true))
            assert(ui.IntroProgress.Size.X.Scale == 0.5 and ui.IntroStatus.Text == "Halfway")
            assert(ui.IntroCard:FindFirstChild("LightSpill"), "loader has no light-spill presentation")
            assert(ui:SetIntroProgress(0/0) == false)
            assert(ui:FinishIntro(true) and ui.Intro == nil)
        end)
    end)

    context.test("global visibility notifies overlays and hides their layer", function()
        withUi(function(ui)
            local values = {}
            local connection = ui.Signals.VisibilityChanged:Connect(function(value) values[#values + 1] = value end)
            ui:SetVisible(false)
            assert(not ui.NotificationLayer.Visible and values[1] == false)
            ui:SetVisible(true)
            assert(ui.NotificationLayer.Visible and values[2] == true)
            connection:Disconnect()
        end)
    end)

    context.test("confirmation centers on its window and uses rounded red green actions", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "owner_confirm", Size = UDim2.fromOffset(500, 380)})
            window.Root.Position = UDim2.fromOffset(120, 60)
            local dialog = ui:Confirm({Owner = window, Title = "Proceed?", Text = "Review this feature first."})
            task.wait()
            local actual = dialog.Root.AbsolutePosition + dialog.Root.AbsoluteSize / 2
            local expected = window.Root.AbsolutePosition + window.Root.AbsoluteSize / 2
            assert((actual - expected).Magnitude < 1, "confirmation centered on the monitor instead of the owner GUI")
            local actions = dialog.Content:FindFirstChild("Actions")
            local accept, cancel = actions:FindFirstChild("Confirm"), actions:FindFirstChild("Cancel")
            assert(accept.BackgroundColor3.G > accept.BackgroundColor3.R and cancel.BackgroundColor3.R > cancel.BackgroundColor3.G)
            assert(accept:FindFirstChildOfClass("UICorner").CornerRadius.Offset >= 8)
            local color = accept.BackgroundColor3
            assert(ui.Layout:SetHovered(accept, true, accept.AbsolutePosition + accept.AbsoluteSize / 2))
            assert(accept.BackgroundColor3 ~= color, "confirmation button has no hover contrast")
            dialog:Cancel()
        end)
    end)

    context.test("attached dropdowns reveal their height without scale or rotation", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "attached_reveal"})
            local from, goal
            local tween = ui.Animation.Tween
            ui.Animation.Tween = function(animation, target, duration, goals, ...)
                if target.Name == "AttachedTest" and goals.Size then from, goal = target.Size.Y.Offset, goals.Size.Y.Offset end
                if context.prepare then for property, value in pairs(goals) do target[property] = value end; return {Cancel = function() end} end
                return tween(animation, target, duration, goals, ...)
            end
            ui.Flags.DisableAnimations = false
            local popup = ui.Popup:Open(window, window.SearchButton, Vector2.new(180, 120), function() end, {Name = "AttachedTest", RevealFrom = "Top", Attached = true, Gap = 0})
            assert(from == 0 and goal == 120, "dropdown opening did not unfold from zero height")
            assert(popup.Root.Rotation == 0 and popup.Scale.Scale == popup.BaseScale and popup.Root.ClipsDescendants, "dropdown uses a floating scale/rotation shell")
            popup:Close(true)
        end)
    end)

    context.test("notifications use separated rounded bubbles with semantic warning icons", function()
        withUi(function(ui)
            local one = ui:Notify({Type = "Warning", Title = "Caution", Text = "Review this option", Duration = 0})
            local two = ui:Notify({Type = "Info", Title = "Information", Text = "A separate entry", Duration = 0})
            local icon = one.Root:FindFirstChild("TypeIcon")
            assert(icon and icon.Text == "⚠", "warning notification has no caution affordance")
            assert(one.Root:FindFirstChildOfClass("UICorner").CornerRadius.Offset >= 14)
            local oneRect, twoRect = one.Root.AbsolutePosition, two.Root.AbsolutePosition
            local gap = twoRect.Y - (oneRect.Y + one.Root.AbsoluteSize.Y)
            assert(gap >= 16, "notification bubbles crowd one another")
            one:Dismiss(); two:Dismiss()
            assert(#ui.Toast.Entries == 0)
        end)
    end)

    context.test("background opacity is configurable without altering logical layout", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "background_alpha"})
            local size = window.LogicalSize
            ui:SetStyle({BackgroundTransparency = 0.35})
            assert(ui.Style.BackgroundTransparency == 0.35, "background opacity option was discarded")
            assert(window.LogicalSize == size)
        end)
    end)

    context.test("extra component entry points are available on the library", function()
        withUi(function(ui)
            for _, name in ipairs({"SetCursor", "CreateWatermark", "CreateKeybindList", "CreateDevTools", "CreateImage", "CreateAudio", "CreateViewport"}) do
                assert(type(ui[name]) == "function", "missing component entry point " .. name)
            end
        end)
    end)

    context.test("risky feature heads up requires explicit confirmation", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "risky_owner", Size = UDim2.fromOffset(500, 380)})
            local calls = 0
            local prompt = ui:Warn({Text = "This changes an advanced option.", OnConfirm = function() calls += 1 end})
            assert(prompt and calls == 0 and prompt.CenterTarget == window.Root)
            assert(prompt.Content:FindFirstChild("Title").Text:find("⚠", 1, true))
            prompt:Cancel()
            assert(calls == 0)
            prompt = ui:Warn({Owner = window, Text = "Confirm again.", OnConfirm = function() calls += 1 end})
            prompt:Accept()
            assert(calls == 1)
        end)
    end)

    context.test("theme choices include complete light dark and semantic accent palettes", function()
        withUi(function(ui)
            for _, name in ipairs({"Obsidian", "Paper", "Nord", "Rose", "Crimson", "Forest", "Amber", "Violet"}) do
                assert(ui:SetAppearance(name), "missing selectable appearance " .. name)
                assert(ui.Theme.Preset == name)
            end
            ui:SetAppearance("Paper")
            assert(ui.Theme:Get("Window").R > 0.8 and ui.Theme:Get("TextStrong").R < 0.2, "light palette has unreadable foreground roles")
            ui:SetAppearance("Obsidian")
            assert(ui.Theme:Get("Window").R < 0.1 and ui.Theme:Get("TextStrong").R > 0.8)
        end)
    end)

    context.test("settings exposes all palettes transparency and semantic color editors", function()
        withUi(function(ui)
            local settings = ui:CreateSettings(ui:CreateWindow({Id = "theme_controls"}):Tab({Name = "Settings"}))
            assert(table.find(settings.Preset.Options, "Paper") and table.find(settings.Preset.Options, "Violet"))
            assert(settings.Transparency and settings.Accent and settings.Background, "customization options are not wired")
            settings.Transparency:Set(0.3)
            assert(math.abs(ui.Style.BackgroundTransparency - 0.3) < 0.001)
            settings.Accent:Set("#AABBCC")
            assert(ui.Theme:Serialize().Accent == "#AABBCC")
        end)
    end)

    context.test("visibility shortcut works while an owned text box has focus", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "focused_shortcut"})
            local text = window:Tab({Name = "Main"}):Section({Name = "Controls"}):Input({Name = "Text", Default = "Editing"})
            text.Control:CaptureFocus()
            ui.Input.TextFocused = true
            ui.Input:_handleBegan(key(), true)
            ui.Runtime:Step(0)
            task.wait()
            assert(not ui.Visible and not window.Visible, "RightShift was swallowed by text focus or processed input")
            ui.Input:_handleEnded(key(), true)
            ui.Input:_handleBegan(key(), true)
            ui.Runtime:Step(0)
            task.wait()
            assert(ui.Visible and window.Visible, "RightShift did not restore the interface")
        end)
    end)
end
