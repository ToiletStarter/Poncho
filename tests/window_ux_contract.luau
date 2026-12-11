return function(Poncho, context)
    local function withWindow(options, callback)
        local ui = Poncho.new({Name = "PonchoWindowUx", ConfigNamespace = "window_ux", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = false, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow(options or {Id = "window-ux", Title = "Window UX", Size = UDim2.fromOffset(500, 360)})
        local ok, detail = xpcall(function() callback(ui, window) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("visibility pinches vertically then horizontally and reverses without stale close work", function()
        withWindow(nil, function(ui, window)
            local calls = {}
            ui.Animation.Tween = function(_, target, _, goals)
                calls[#calls + 1] = {Target = target, Goals = goals}
                for property, value in pairs(goals) do target[property] = value end
                return {Cancel = function() end}
            end

            assert(window.Presentation, "window has no pinch presentation shell")
            window:SetVisible(false)
            assert(not window.Outline.Enabled, "close left a full-size outer outline behind the pinch")
            assert(calls[1] and calls[1].Target == window.Presentation and calls[1].Goals.Size.X.Scale == 1 and calls[1].Goals.Size.Y.Scale == 0, "close did not collapse vertically first")
            ui.Runtime:Step(1)
            assert(calls[2] and calls[2].Target == window.Presentation and calls[2].Goals.Size.X.Scale == 0 and calls[2].Goals.Size.Y.Scale == 0, "close did not collapse horizontally second")

            window:SetVisible(true)
            assert(calls[3] and calls[3].Target == window.Presentation and calls[3].Goals.Size.X.Scale == 1 and calls[3].Goals.Size.Y.Scale == 0, "open did not expand horizontally first")
            ui.Runtime:Step(1)
            assert(calls[4] and calls[4].Target == window.Presentation and calls[4].Goals.Size.X.Scale == 1 and calls[4].Goals.Size.Y.Scale == 1, "open did not expand vertically second")
            assert(window.Outline.Enabled, "open did not restore the outer outline after the pinch")

            window:SetVisible(false)
            window:SetVisible(true)
            ui.Runtime:Step(1)
            assert(window.Visible and window.Root.Visible and window.Presentation.Size == UDim2.fromScale(1, 1), "cancelled close hid or collapsed the reopened window")

            ui.Flags.DisableAnimations = true
            window:SetVisible(false)
            assert(not window.Root.Visible and window.Presentation.Size == UDim2.fromScale(0, 0), "reduced motion did not hide immediately")
            window:SetVisible(true)
            assert(window.Root.Visible and window.Presentation.Size == UDim2.fromScale(1, 1), "reduced motion did not restore immediately")
        end)
    end)
    context.test("minimize hides the whole window without collapsing saved geometry and restores through its handle API", function()
        withWindow(nil, function(ui, window)
            local size = window.Root.Size
            window:SetMinimized(true, true)
            assert(window.Minimized and not window.Visible and not window.Root.Visible, "minimize left part of the window visible")
            assert(window.Root.Size == size, "minimize overwrote the window geometry")
            assert(window.RestoreHandle and window.RestoreHandle.Visible, "minimize exposed no restore handle")
            local state = window:Serialize()
            assert(state.Minimized and state.Width == size.X.Offset and state.Height == size.Y.Offset, "minimize did not preserve serializable geometry")
            ui:SetVisible(true)
            assert(not window.Minimized and window.Visible and window.Root.Visible and not window.RestoreHandle.Visible, "global visibility restore did not return the minimized window")
            window:SetMinimized(true, true)
            assert(type(window.RestoreMinimized) == "function", "minimize exposed no restore handle API")
            assert(window.RestoreMinimized(window, true), "restore handle API rejected a minimized window")
            assert(not window.Minimized and window.Visible and window.Root.Visible and not window.RestoreHandle.Visible, "restore did not return the whole window")
        end)
    end)

    context.test("window chrome keeps one strong outline around a dark configurable backing", function()
        withWindow({Id = "window-chrome", Title = "Chrome", Size = UDim2.fromOffset(500, 360), BackgroundTransparency = 2}, function(ui, window)
            assert(window.Backdrop and window.Backdrop.Parent == window.Presentation, "window backing does not collapse with the presentation shell")
            assert(window.Backdrop.BackgroundColor3 == ui.Theme:Get("Black"), "window backing is not dark")
            assert(window.BackgroundTransparency == 1 and window.Surface.BackgroundTransparency == 1, "background transparency was not clamped to its safe maximum")
            assert(window.Outline and window.Outline.Parent == window.Root and window.Outline.Thickness >= 1 and window.Outline.Transparency <= 0.4, "window has no strong outer outline")
            local strokes = 0
            for _, child in ipairs(window.Root:GetChildren()) do
                if child:IsA("UIStroke") then strokes += 1 end
            end
            assert(strokes == 1, "window root accumulated duplicate border strokes")
            assert(window:SetBackgroundTransparency(-1) == 0 and window.BackgroundTransparency == 0 and window.Surface.BackgroundTransparency == 0, "background transparency was not clamped to its safe minimum")
        end)
        withWindow({Id = "window-style-transparency", Title = "Style transparency", Size = UDim2.fromOffset(500, 360)}, function(ui, window)
            ui:SetStyle({BackgroundTransparency = 0.65})
            assert(math.abs(window.BackgroundTransparency - 0.65) < 0.001 and math.abs(window.Surface.BackgroundTransparency - 0.65) < 0.001, "style transparency did not propagate to inherited window chrome")
        end)
    end)
    context.test("initial auto placement avoids cooperative rectangles without moving explicit geometry", function()
        local shared = getgenv()
        local previous = shared.__PONCHO_WINDOW_RECTS
        shared.__PONCHO_WINDOW_RECTS = {{X = 360, Y = 300, Width = 300, Height = 300}}
        local ok, detail = xpcall(function()
            withWindow({Id = "avoid-auto", Title = "Avoid", Size = UDim2.fromOffset(360, 260)}, function(_, window)
                local root = {X = window.Root.AbsolutePosition.X, Y = window.Root.AbsolutePosition.Y, Width = window.Root.AbsoluteSize.X, Height = window.Root.AbsoluteSize.Y}
                local blocked = shared.__PONCHO_WINDOW_RECTS[1]
                assert(root.X + root.Width <= blocked.X or blocked.X + blocked.Width <= root.X or root.Y + root.Height <= blocked.Y or blocked.Y + blocked.Height <= root.Y, "automatic placement overlapped a cooperative rectangle")
            end)
            withWindow({Id = "avoid-explicit", Title = "Explicit", Size = UDim2.fromOffset(360, 260), Position = UDim2.fromOffset(320, 320)}, function(_, window)
                assert(window.Root.Position == UDim2.fromOffset(140, 190), "collision avoidance moved explicit geometry")
            end)
        end, debug.traceback)
        shared.__PONCHO_WINDOW_RECTS = previous
        assert(ok, detail)
    end)
    context.test("automatic placement validates the rounded destination", function()
        local shared = getgenv()
        local previous = shared.__PONCHO_WINDOW_RECTS
        local blocked = {X = 300.5, Y = 320, Width = 300, Height = 260}
        shared.__PONCHO_WINDOW_RECTS = {blocked}
        local ok, detail = xpcall(function()
            withWindow({Id = "avoid-rounded", Title = "Rounded", Size = UDim2.fromOffset(360, 260), AvoidPadding = 0}, function(_, window)
                local root = {X = window.Root.AbsolutePosition.X, Y = window.Root.AbsolutePosition.Y, Width = window.Root.AbsoluteSize.X, Height = window.Root.AbsoluteSize.Y}
                assert(root.X + root.Width <= blocked.X or blocked.X + blocked.Width <= root.X or root.Y + root.Height <= blocked.Y or blocked.Y + blocked.Height <= root.Y, "rounded automatic placement still overlaps the cooperative rectangle")
            end)
        end, debug.traceback)
        shared.__PONCHO_WINDOW_RECTS = previous
        assert(ok, detail)
    end)
    context.test("sidebar tree separates tight parent and child highlights with visible branches", function()
        withWindow({Id = "nav-tree", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            local tab = window:Tab({Name = "Catalogue"})
            local controls = tab:SubTab({Name = "Controls"})
            local motion = tab:SubTab({Name = "Motion"})
            local notifications = tab:SubTab({Name = "Notifications"})
            tab:Select(true)
            controls:Select(true)
            tab.Button.Position = UDim2.fromOffset(8, 36)
            controls.Button.Position = UDim2.fromOffset(8, 76)
            motion.Button.Position = UDim2.fromOffset(8, 109)
            notifications.Button.Position = UDim2.fromOffset(8, 142)
            tab:_LayoutTree()
            assert(window.Indicator.BackgroundColor3 == ui.Theme:Get("SurfaceHover") and window.Indicator.Size.Y.Offset <= tab.Button.Size.Y.Offset + 4 and window.Indicator.Size.X.Offset < tab.Button.AbsoluteSize.X, "parent highlight still encloses the entire tree")
            assert(controls.Pill and controls.Pill.Visible and controls.Pill.Size.X.Offset < controls.Button.AbsoluteSize.X, "selected child has no tight independent highlight")
            assert(not motion.Pill.Visible and not notifications.Pill.Visible, "inactive children retained selected highlights")
            assert(controls.Button.TextColor3 == ui.Theme:Get("TextStrong") and motion.Button.TextColor3 == ui.Theme:Get("TextMuted"), "tree children are not distinctly active and muted")
            assert(tab.Tree and tab.Tree.Parent == window.Sidebar and tab.Stem.Visible and controls.Connector.Visible and motion.Connector.Visible and notifications.Connector.Visible, "tree connectors are missing")
        end)
    end)

    context.test("instant visibility restore resets content geometry and active page", function()
        withWindow({Id = "instant-visibility", Size = UDim2.fromOffset(500, 360)}, function(_, window)
            local first = window:Tab({Name = "First"})
            local second = window:Tab({Name = "Second"})
            second:Select(true)
            window.Body.Position = UDim2.fromOffset(73, 71)
            window:SetVisible(false, true)
            window:SetVisible(true, true)
            assert(window.Body.Position == window.BodyOrigin and second.Page.Visible and not first.Page.Visible, "instant visibility restore left detached content geometry")
        end)
    end)
end
