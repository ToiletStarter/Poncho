return function(Poncho, context)
    local function withWindow(callback)
        local ui = Poncho.new({Name = "PonchoNavigationContract", ConfigNamespace = "navigation_contract", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local window = ui:CreateWindow({Id = "navigation", Title = "Poncho", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)})
        local first = window:Tab({Name = "Overview"})
        local second = window:Tab({Name = "Controls"})
        second:Section({Name = "Values"}):Toggle({Name = "Enabled", Flag = "nav.enabled"})
        local ok, detail = xpcall(function() callback(ui, window, first, second) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("sidebar navigation reserves measured content and preserves selection", function()
        withWindow(function(ui, window, first, second)
            assert(window.Sidebar and window.Sidebar.Visible, "sidebar shell was not created")
            assert(window.EffectiveNavigation == "Sidebar", "sidebar navigation was ignored")
            assert(window.TabScroller.Parent == window.Sidebar, "tabs were not moved into sidebar ownership")
            assert(window.Body.Position.X.Offset >= window.SidebarWidth + 20, "content overlaps the sidebar")
            second:Select(true)
            assert(window.ActiveTab == second and second.Page.Visible and not first.Page.Visible)
            assert(window:SetNavigation("Tabs"))
            assert(window.EffectiveNavigation == "Tabs" and not window.Sidebar.Visible)
            assert(window.ActiveTab == second and second.Page.Visible)
            assert(window.TabScroller.Parent == window.Tabbar)
            assert(window:SetNavigation("broken") == false)
        end)
    end)

    context.test("sidebar falls back on narrow widths and returns without control churn", function()
        withWindow(function(ui, window, _, second)
            second:Select(true)
            local count = #ui.Widgets
            window.LogicalSize = Vector2.new(420, 580)
            window:Refresh()
            assert(window.EffectiveNavigation == "Tabs" and window.Body.Position.X.Offset == 12)
            window.LogicalSize = Vector2.new(760, 580)
            window:Refresh()
            assert(window.EffectiveNavigation == "Sidebar" and #ui.Widgets == count)
            assert(window.ActiveTab == second and second.Page.Visible)
            window:SetVisible(false, true)
            window:SetVisible(true, true)
            assert(window.Body.Position == window.BodyOrigin, "show reset the sidebar body geometry")
            window:SetMinimized(true, true)
            assert(not window.Sidebar.Visible)
            window:SetMinimized(false, true)
            assert(window.Sidebar.Visible)
        end)
    end)

    context.test("layout primitives honor initial style and bound text measurement work", function()
        withWindow(function(ui, window)
            ui:SetStyle({BorderIntensity = 0.4, CornerRadius = 0})
            local frame = Instance.new("Frame")
            frame.Parent = window.Root
            local stroke = ui.Layout:Stroke(frame, "Stroke", 0.5)
            assert(math.abs(stroke.Transparency - 0.8) < 0.001, "new stroke ignored initial border intensity")
            local corner = ui.Layout:Round(frame)
            ui:SetStyle({CornerRadius = 8})
            assert(corner.CornerRadius.Offset == 8, "corners created at zero radius cannot be restyled")
            ui.Layout:Measure("cached measurement", 12)
            local before = ui.Layout:Snapshot()
            ui.Layout:Measure("cached measurement", 12)
            local after = ui.Layout:Snapshot()
            assert(after.CacheHits == before.CacheHits + 1 and after.Measurements == before.Measurements)
            for index = 1, 270 do ui.Layout:Measure("bounded measurement " .. index, 12) end
            assert(ui.Layout:Snapshot().CacheEntries <= 256, "text measurement cache is unbounded")
        end)
    end)

    context.test("theme imports validate the whole patch before changing colors", function()
        withWindow(function(ui)
            local values = {Window = "#FFFFFF", Surface = "#FFFFFF", Text = "#FFFFFF", Accent = "#FFFFFF"}
            local last
            for name in pairs(values) do last = name end
            values[last] = "not-a-color"
            local before = ui:GetTheme()
            assert(ui:SetTheme(values) == false)
            local after = ui:GetTheme()
            for name, value in pairs(before) do assert(after[name] == value, "invalid theme partially changed " .. name) end
        end)
    end)

    context.test("theme transactions notify each observer once and skip unchanged colors", function()
        withWindow(function(ui)
            local calls = 0
            local scope = ui:CreateScope()
            for _ = 1, 20 do scope:Give(ui.Theme.Changed:Connect(function() calls += 1 end)) end
            assert(ui.Theme:SetPreset("Warm", true))
            task.wait()
            assert(calls == 20, "theme preset fanned out one render per role")
            assert(ui.Theme:SetPreset("Warm", true))
            task.wait()
            assert(calls == 20, "unchanged theme generated redundant notifications")
        end)
    end)

    context.test("graphite appearance configures one coherent theme and density", function()
        withWindow(function(ui)
            assert(ui:SetAppearance("Graphite"))
            assert(ui.Theme.Preset == "Graphite" and ui.Style.Density == "Compact")
            assert(ui.Style.CornerRadius >= 4 and ui.Style.CornerRadius <= 10)
            local before = ui:GetTheme().Window
            assert(ui:SetAppearance("missing") == false)
            assert(ui:GetTheme().Window == before)
        end)
    end)

    context.test("custom widget rollback leaves unrelated windows outside its failed scope", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Custom"}):Section({Name = "Factory"})
            local failedRoot
            local independent
            ui:RegisterWidget("ScopedFailure", function(context)
                failedRoot = Instance.new("Frame")
                failedRoot.Parent = context.Container
                independent = ui:CreateWindow({Id = "independent-during-failure", Title = "Independent", Size = UDim2.fromOffset(360, 240)})
                context.Scope:Give(failedRoot)
                error("scoped factory failure")
            end)
            assert(not pcall(function() section:Widget("ScopedFailure") end), "failed custom factory unexpectedly succeeded")
            local retained = false
            for _, candidate in ipairs(ui.Windows) do if candidate == independent then retained = true end end
            assert(failedRoot.Parent == nil, "failed factory resources were not released")
            assert(retained and independent.Root.Parent == ui.WindowLayer and not independent.Destroyed, "rollback destroyed an unrelated independently owned window")
            independent:Destroy()
        end)
    end)

    context.test("custom rollback preserves independently registered widgets", function()
        withWindow(function(ui, window)
            local tab = window:Tab({Name = "Independent widgets"})
            local section = tab:Section({Name = "Factory"})
            local other = tab:Section({Name = "Other"})
            local independent
            ui:RegisterWidget("WidgetFailure", function()
                independent = other:Toggle({Name = "Independent", Flag = "independent-widget", Default = false})
                error("widget factory failure")
            end)
            assert(not pcall(function() section:Widget("WidgetFailure") end), "failed custom widget factory unexpectedly succeeded")
            assert(independent and independent.Root.Parent ~= nil and not independent.Destroyed and ui:GetWidget("independent-widget") == independent, "rollback destroyed an independently registered widget")
        end)
    end)

    context.test("custom construction aborts when its section is destroyed", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Destroyed section"}):Section({Name = "Factory"})
            local existing = section:Toggle({Name = "Existing", Flag = "destroyed-existing", Default = false})
            local before = #ui.Widgets
            ui:RegisterWidget("DestroySection", function(context)
                local root = Instance.new("Frame")
                root.Parent = context.Container
                context.Section:Destroy()
                return {Root = root, Refresh = function() end, Destroy = function() root:Destroy() end}
            end)
            assert(not pcall(function() section:Widget("DestroySection", {Flag = "destroyed-section"}) end), "custom construction survived its destroyed section")
            assert(section.Destroyed and section.Scope.Destroyed and existing.Destroyed and #ui.Widgets == before - 1 and ui:GetWidget("destroyed-existing") == nil and ui:GetWidget("destroyed-section") == nil, "destroyed section retained live scope or widgets")
        end)
    end)

    context.test("custom construction reclaims raw layer roots from its failed transaction", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Layer roots"}):Section({Name = "Factory"})
            local orphan
            ui:RegisterWidget("LayerFailure", function(context)
                orphan = Instance.new("Frame")
                orphan.Parent = context.Library.Layer
                error("layer root failure")
            end)
            assert(not pcall(function() section:Widget("LayerFailure") end), "failed layer-root factory unexpectedly succeeded")
            assert(orphan.Parent == nil, "failed construction retained its raw layer root")
        end)
    end)

    context.test("custom factory rollback destroys nested section widgets", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Nested custom"}):Section({Name = "Factory"})
            local child
            ui:RegisterWidget("NestedFailure", function(context)
                child = context.Section:Toggle({Name = "Child", Flag = "nested-child", Default = true})
                error("nested child failure")
            end)
            assert(not pcall(function() section:Widget("NestedFailure") end), "failed nested-widget factory unexpectedly succeeded")
            assert(child and child.Destroyed and child.Root.Parent == nil, "rollback did not destroy the nested child handle")
            assert(ui:GetWidget("nested-child") == nil and ui:GetFlag("nested-child") == nil, "rollback retained the nested child flag")
            assert(section:Toggle({Name = "Replacement", Flag = "nested-child", Default = false}), "rollback did not release the nested child flag")
        end)
    end)

    context.test("custom initial refresh failure cleans layer roots after handle adoption", function()
        withWindow(function(ui, window)
            local section = window:Tab({Name = "Refresh roots"}):Section({Name = "Factory"})
            local sentinel = Instance.new("Frame")
            sentinel.Parent = ui.Layer
            local orphan
            local handle
            ui:RegisterWidget("RefreshLayerFailure", function(context, options)
                local root = Instance.new("Frame")
                root.Parent = context.Container
                handle = {Root = root, Name = options.Name, Flag = options.Flag, NoConfig = true}
                function handle:Refresh()
                    orphan = Instance.new("Frame")
                    orphan.Parent = context.Library.Layer
                    error("initial refresh failure")
                end
                function handle:Destroy() root:Destroy() end
                return handle
            end)
            assert(not pcall(function() section:Widget("RefreshLayerFailure", {Flag = "refresh-layer-failure"}) end), "failing initial refresh unexpectedly succeeded")
            assert(handle and handle.Destroyed and ui:GetWidget("refresh-layer-failure") == nil, "failed refresh retained the adopted handle")
            assert(orphan and orphan.Parent == nil, "failed refresh retained an extra layer root")
            assert(sentinel.Parent == ui.Layer, "rollback destroyed a preexisting layer root")
        end)
    end)
end
