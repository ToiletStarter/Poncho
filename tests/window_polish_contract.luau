return function(Poncho, context)
    local function input(kind, x, y)
        return {UserInputType = kind, KeyCode = nil, Position = Vector3.new(x, y, 0)}
    end

    local function withWindow(options, callback)
        local ui = Poncho.new({Name = "PonchoWindowPolish", ConfigNamespace = "window_polish", AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true, SessionKey = false})
        if context.prepare then context.prepare(ui) end
        local unload = ui.Unload
        local unloads = 0
        ui.Unload = function() unloads += 1 end
        local window = ui:CreateWindow(options)
        local ok, detail = xpcall(function()
            callback(ui, window, function() return unloads end)
        end, debug.traceback)
        unload(ui)
        assert(ok, detail)
    end

    context.test("sidebar nests only active parent subtabs and keeps their pages independent", function()
        withWindow({Id = "sidebar-polish", Title = "Polish", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(_, window)
            local overview = window:Tab({Name = "Overview"})
            overview:Section({Name = "Overview section"})
            local alpha = overview:SubTab({Name = "Alpha"})
            local beta = overview:SubTab({Name = "Beta"})
            local controls = window:Tab({Name = "Controls"})
            local detail = controls:SubTab({Name = "Detail"})

            assert(alpha.Page.Parent ~= overview.SectionRoot and alpha.SectionRoot == alpha.Page, "subtab page shares the parent section root")
            assert(overview.SectionRoot ~= alpha.SectionRoot, "tab and subtab roots are not independent")
            assert(overview.SubBar.Visible == false, "sidebar kept the horizontal subtab bar")
            assert(alpha.Button.Parent == window.TabScroller and beta.Button.Parent == window.TabScroller, "sidebar subtab rows were not moved into navigation")
            assert(alpha.Button.Visible and beta.Button.Visible and not detail.Button.Visible, "sidebar showed subtabs outside the active parent")
            assert(alpha.Button.Text == alpha.Name and beta.Button.Text == beta.Name, "sidebar child labels retained a tree glyph")

            if context.prepare then
                overview.Button.Position = UDim2.fromOffset(8, 10)
                controls.Button.Position = UDim2.fromOffset(8, 96)
            end
            overview:Select(true)
            task.wait()
            local firstIndicator = window.Indicator.Position
            controls:Select(true)
            task.wait()
            assert(not alpha.Button.Visible and detail.Button.Visible, "switching parents did not update sidebar subtab rows")
            assert(window.Indicator.Parent == window.Sidebar and window.Indicator.Visible, "sidebar hid the active-tab accent")
            assert(window.Indicator:FindFirstChild("Glow") ~= nil, "active-tab accent has no glow stroke")
            assert(window.Indicator.Position ~= firstIndicator, "sidebar accent did not follow the active parent")
            local settled = window.Indicator.Position
            window:_MoveIndicator(true)
            assert(window.Indicator.Position == settled, "indicator reset after a layout refresh")

            assert(window:SetNavigation("Tabs"))
            overview:Select(true)
            assert(overview.SubBar.Visible and alpha.Button.Parent == overview.SubBar, "horizontal navigation did not restore the subtab bar above content")
            assert(alpha.Button.Text == "Alpha", "horizontal subtab label retained sidebar indentation")
        end)
    end)

    context.test("sidebar distinguishes the active parent from its indented selected child", function()
        withWindow({Id = "nav_hierarchy", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            local tab = window:Tab({Name = "Workspace"})
            local child = tab:SubTab({Name = "Controls"})
            tab:Select(true)
            local padding = child.Button:FindFirstChildOfClass("UIPadding")
            assert(padding.PaddingLeft.Offset >= 20, "child rows are not actually indented")
            assert(tab.Button.BackgroundTransparency == 1, "parent and child compete with the same selection pill")
            assert(window.Indicator.Size.Y.Offset < 34, "active parent pill spans the parent and child group")
            assert(child.Pill.Visible and child.Pill.AbsoluteSize.X < child.Button.AbsoluteSize.X and child.Pill.AbsoluteSize.Y <= child.Button.AbsoluteSize.Y, "selected child has no text-sized pill")
            if context.prepare then
                tab.Button.Position = UDim2.fromOffset(8, 10)
                child.Button.Position = UDim2.fromOffset(8, 44)
            end
            tab:_LayoutTree()
            assert(tab.Tree.Visible and tab.Stem.Visible and child.Connector.Visible and tab.Stem.Size.Y.Offset > 0 and child.Connector.Size.X.Offset > 0, "sidebar hierarchy did not render its tree stem and branch")
            assert(window.Indicator:FindFirstChildOfClass("UICorner").CornerRadius.Offset >= 8)
            local accent = Color3.fromRGB(70, 150, 230)
            assert(ui.Theme:Set("Accent", accent, true))
            task.wait()
            assert(tab.Button.TextColor3 == accent, "active parent stopped following the accent role")
            assert(window:SetNavigation("Tabs"))
            assert(padding.PaddingLeft.Offset == 8, "horizontal tabs kept sidebar-only indentation")
        end)
    end)
    context.test("sidebar aligns tight child pills to connected tree branches", function()
        withWindow({Id = "sidebar_tree_alignment", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            local catalogue = window:Tab({Name = "Catalogue"})
            local controls = catalogue:SubTab({Name = "Controls"})
            local motion = catalogue:SubTab({Name = "Motion"})
            catalogue:Select(true)
            controls:Select(true)
            local padding = controls.Button:FindFirstChildOfClass("UIPadding")
            assert(controls.Button.Text == controls.Name, "sidebar child text includes an indentation glyph")
            assert(catalogue.Button.TextSize == controls.Button.TextSize, "sidebar hierarchy uses mismatched label sizes")
            assert(padding.PaddingLeft.Offset == 30 and controls.Pill.Position.X.Offset == 20, "child pill and label insets are not aligned")
            assert(controls.Pill.Size.X.Offset == ui.Layout:Measure(controls.Name, controls.Button.TextSize) + 20, "selected child pill does not hug its raw label")
            assert(controls.Pill.BackgroundTransparency > window.Indicator.BackgroundTransparency, "parent and child selection states have the same visual weight")
            if context.prepare then
                catalogue.Button.Position = UDim2.fromOffset(8, 10)
                controls.Button.Position = UDim2.fromOffset(8, 44)
                motion.Button.Position = UDim2.fromOffset(8, 77)
            end
            catalogue:_LayoutTree()
            local scale = math.max(0.01, window.Scale.Scale)
            local sidebarPosition = window.Sidebar.AbsolutePosition
            local parentBottom = (catalogue.Button.AbsolutePosition.Y - sidebarPosition.Y + catalogue.Button.AbsoluteSize.Y) / scale
            local childPillLeft = (controls.Button.AbsolutePosition.X - sidebarPosition.X) / scale + controls.Pill.Position.X.Offset
            assert(catalogue.Stem.Position.Y.Offset == math.floor(parentBottom - 1), "tree stem does not begin at the parent row edge")
            assert(controls.Connector.Position.X.Offset == catalogue.Stem.Position.X.Offset, "child branch does not join the shared tree stem")
            assert(controls.Connector.Position.X.Offset + controls.Connector.Size.X.Offset == math.floor(childPillLeft), "child branch does not terminate at its pill edge")
        end)
    end)
    context.test("titlebar search and compact close controls use the window ownership APIs", function()
        withWindow({Id = "controls-polish", Title = "Polish", Size = UDim2.fromOffset(500, 360), OnClose = function() end}, function(ui, window)
            local palette
            local confirmation
            local closed = 0
            local unloads = 0
            ui.OpenCommandPalette = function(_, options)
                palette = options
                return {}
            end
            ui.Confirm = function(_, options)
                confirmation = options
                return {Accept = function() options.OnConfirm() end, Cancel = function() end}
            end
            ui.Unload = function() unloads += 1 end
            window.OnClose = function() closed += 1 end

            assert(window.SearchButton and window.SearchButton.Parent == window.Titlebar and window.SearchButton.Text == "", "search is not an icon-only titlebar trigger")
            assert(window.SearchGlyph and window.SearchGlyph.Name == "SearchGlyph", "search glyph is missing")
            assert(window.SearchGlyph:FindFirstChild("Lens") and window.SearchGlyph:FindFirstChild("Handle"), "search glyph is not a native circle and handle")
            assert(window.Sidebar:FindFirstChild("ControlSearch") == nil, "sidebar retained redundant search text")
            local controlButtons = 0
            for _, child in ipairs(window.Controls:GetChildren()) do if child:IsA("GuiButton") then controlButtons += 1 end end
            assert(window.ExpandButton == nil and controlButtons == 2, "default window controls are not minimize and close only")
            window:OpenSearch()
            assert(palette and palette.Anchor == window.SearchButton and palette.Icon == window.SearchGlyph and palette.Owner == window, "search trigger did not anchor the command palette to its window")
            assert(window.SearchField and window.SearchField.Parent == window.Titlebar and window.SearchField.Visible and window.SearchField.Size.X.Offset > 0, "search did not slide into the titlebar")
            assert(palette.InputParent == window.SearchField)
            assert(window.SearchField.AbsolutePosition.X + window.SearchField.AbsoluteSize.X <= window.SearchButton.AbsolutePosition.X, "expanded search overlaps its magnifier")

            local position = window.Root.Position
            window:SetMinimized(true, true)
            assert(not window.Root.Visible and window.RestoreHandle.Visible and window.Root.Position == position and window.Root.Size.Y.Offset > 40, "minimize did not hide the full root behind a restore handle")
            window:SetMinimized(false, true)
            assert(window.Root.Position == position, "restore moved the titlebar")

            window:RequestClose()
            assert(confirmation and confirmation.Owner == window and confirmation.ConfirmText == "Close script" and confirmation.CancelText == "Keep open" and confirmation.Destructive == true, "close did not request the destructive confirmation")
            assert(unloads == 0, "close unloaded before confirmation")
            confirmation.OnConfirm()
            assert(unloads == 1 and closed == 1, "confirmed default close did not unload once and notify the owner")
            confirmation = nil
            local forced = ui:CreateWindow({Id = "force-polish", Title = "Force", Size = UDim2.fromOffset(360, 240)})
            forced:RequestClose(true)
            assert(unloads == 2 and confirmation == nil, "forced close did not bypass confirmation")

            local hidden = ui:CreateWindow({Id = "hide-polish", Title = "Hide", ConfirmClose = false, CloseBehavior = "Hide", Size = UDim2.fromOffset(360, 240)})
            hidden:RequestClose()
            assert(hidden.Visible == false and not hidden.Destroyed, "Hide close behavior did not hide the window")
            local destroyed = ui:CreateWindow({Id = "destroy-polish", Title = "Destroy", ConfirmClose = false, CloseBehavior = "Destroy", Size = UDim2.fromOffset(360, 240)})
            destroyed:RequestClose()
            assert(destroyed.Destroyed, "Destroy close behavior did not destroy the window")
        end)
    end)
    context.test("close confirmations describe their configured behavior", function()
        withWindow({Id = "confirmation_copy", Title = "Base", ConfirmClose = false}, function(ui, _, unloads)
            local confirmation
            ui.Confirm = function(_, options)
                confirmation = options
                return {}
            end
            local hidden = ui:CreateWindow({Id = "confirmation_hide", Title = "Hide me", CloseBehavior = "Hide"})
            hidden:RequestClose()
            assert(confirmation and confirmation.Title == "Hide Hide me?" and confirmation.Text == "This will hide the window. You can reopen it later." and confirmation.ConfirmText == "Hide window" and confirmation.CancelText == "Keep open" and confirmation.Warning == false, "Hide confirmation described a different close behavior")
            assert(hidden.Visible and not hidden.Destroyed, "Hide closed before confirmation")
            confirmation.OnConfirm()
            assert(not hidden.Visible and not hidden.Destroyed, "Hide confirmation did not hide the window")

            confirmation = nil
            local destroyed = ui:CreateWindow({Id = "confirmation_destroy", Title = "Destroy me", CloseBehavior = "Destroy"})
            destroyed:RequestClose()
            assert(confirmation and confirmation.Title == "Destroy Destroy me?" and confirmation.Text == "This will destroy the window and release its controls." and confirmation.ConfirmText == "Destroy window" and confirmation.Warning == true, "Destroy confirmation described a different close behavior")
            assert(not destroyed.Destroyed, "Destroy closed before confirmation")
            confirmation.OnConfirm()
            assert(destroyed.Destroyed, "Destroy confirmation did not destroy the window")

            confirmation = nil
            local unload = ui:CreateWindow({Id = "confirmation_unload", Title = "Unload me", CloseBehavior = "Unload"})
            unload:RequestClose()
            assert(confirmation and confirmation.Title == "Close Unload me?" and confirmation.Text == "This will unload the interface and run its teardown handlers." and confirmation.ConfirmText == "Close script" and confirmation.Warning == true, "Unload confirmation described a different close behavior")
            assert(unloads() == 0, "Unload closed before confirmation")
            confirmation.OnConfirm()
            assert(unloads() == 1, "Unload confirmation did not unload the interface")
        end)
    end)

    context.test("drag owns one scaled motion loop across dispatcher restarts and cancellations", function()
        withWindow({Id = "drag-polish", Title = "Drag", Size = UDim2.fromOffset(360, 260), Position = UDim2.fromOffset(100, 100)}, function(ui, window)
            ui:SetStyle({Scale = 1.5})
            window.Root.Position = UDim2.fromOffset(100, 100)
            local baseline = ui.Runtime:Snapshot().FrameTasks
            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 10, 10))
            ui.Input:_handleMoved(input(Enum.UserInputType.MouseMovement, 100, 100), false)
            ui.Runtime:Step(1)
            local expected = 190
            assert(math.abs(window.Root.Position.X.Offset - expected) < 0.01 and math.abs(window.Root.Position.Y.Offset - expected) < 0.01, "window position was incorrectly scaled with its size")
            ui.Input:_handleEnded(input(Enum.UserInputType.MouseButton1, 100, 100), false)

            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 40, 40))
            ui.Input:_handleMoved(input(Enum.UserInputType.MouseMovement, 80, 60), false)
            assert(ui.Runtime:Snapshot().FrameTasks == baseline + 1, "rapid drag restart left a stale root motion writer")
            window:SetMinimized(true, true)
            assert(ui.Runtime:Snapshot().FrameTasks == baseline and not window.Dragging, "minimize did not cancel the owned drag loop")
            window:SetMinimized(false, true)

            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 40, 40))
            assert(ui.Runtime:Snapshot().FrameTasks == baseline + 1, "drag did not own one runtime loop")
            window:BeginResize(input(Enum.UserInputType.MouseButton1, 50, 50))
            assert(ui.Runtime:Snapshot().FrameTasks == baseline and not window.Dragging, "resize did not cancel the prior drag loop")
            ui.Input:CancelDrag(window)

            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 40, 40))
            window:SetVisible(false, true)
            assert(ui.Runtime:Snapshot().FrameTasks == baseline and not window.Dragging, "hide did not cancel the owned drag loop")
        end)
    end)
    context.test("main and child navigation animate content without moving the window", function()
        withWindow({Id = "page_motion", Size = UDim2.fromOffset(760, 580)}, function(ui, window)
            window:Tab({Name = "First"})
            local nextTab = window:Tab({Name = "Second"})
            nextTab:SubTab({Name = "One"})
            local child = nextTab:SubTab({Name = "Two"})
            local seen = {}
            local tween = ui.Animation.Tween
            ui.Animation.Tween = function(animation, target, duration, goals, ...)
                if target == nextTab.Page and goals.Position then seen.Main = target.Position end
                if target == child.MotionPadding and goals.PaddingTop then seen.Child = target.PaddingTop end
                if context.prepare then
                    for key, value in pairs(goals) do target[key] = value end
                    return {Cancel = function() end}
                end
                return tween(animation, target, duration, goals, ...)
            end
            local position = window.Root.Position
            ui.Flags.DisableAnimations = false
            nextTab:Select(false)
            child:Select(false)
            assert(seen.Main and seen.Main.Y.Offset > 0, "main-tab content has no entering motion")
            assert(seen.Child and seen.Child.Offset > 0, "subtab content has no entering motion")
            assert(window.Root.Position == position, "content motion touched the window drag transform")
            ui.Flags.DisableAnimations = true
            nextTab:Select(true)
            child:Select(true)
            assert(nextTab.Page.Position == UDim2.fromOffset(0, 0) and child.MotionPadding.PaddingTop.Offset == 0)
        end)
    end)
    context.test("close callbacks cannot recursively re-enter teardown", function()
        withWindow({Id = "close_reentry", ConfirmClose = false}, function(_, window, unloads)
            local callbacks = 0
            window.OnClose = function(owner)
                callbacks += 1
                if callbacks < 3 then owner:RequestClose(true) end
            end
            assert(window:RequestClose(true))
            assert(callbacks == 1 and unloads() == 1, "reentrant close repeated callback or teardown")
        end)
    end)
    context.test("forced close can tear down an already hidden window", function()
        withWindow({Id = "close_hidden", ConfirmClose = false}, function(_, window, unloads)
            window:SetVisible(false, true)
            assert(window:RequestClose(true) and unloads() == 1, "visibility state blocked forced teardown")
        end)
    end)
    context.test("forced close overrides a pending confirmation", function()
        withWindow({Id = "force_pending", Title = "Force pending"}, function(ui, window, unloads)
            local dialog = window:RequestClose()
            assert(dialog and window.ClosePending and unloads() == 0)
            assert(window:RequestClose(true))
            assert(dialog.Destroyed and unloads() == 1 and not window.ClosePending)
        end)
    end)
    context.test("context menus cannot open through a modal backdrop", function()
        withWindow({Id = "context_modal", Title = "Context modal", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Blocked", Default = false})
            local modal = ui:Confirm({Owner = window, Title = "Modal"})
            assert(modal and ui.Popup.Active == modal and modal.Backdrop, "modal confirmation did not open")
            local record = ui.Context:Open(toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(record == nil and ui.Popup.Active == modal and not modal.Destroyed, "context menu bypassed the modal interaction gate")
            modal:Close(true)
        end)
    end)
    context.test("context menus recheck eligibility after a yielding applicability predicate", function()
        withWindow({Id = "context_yielding_modal", Title = "Context yielding modal", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Blocked", Default = false})
            local modal
            ui:RegisterContextAction("Open intervening modal", function() end, {AppliesTo = function()
                task.spawn(function()
                    task.wait()
                    modal = ui:Confirm({Owner = window, Title = "Intervening modal"})
                end)
                repeat task.wait() until modal
                return true
            end})
            local record = ui.Context:Open(toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(record == nil, "context menu opened after a yielding applicability predicate made its target ineligible")
            assert(modal and ui.Popup.Active == modal and not modal.Destroyed and modal.Backdrop, "context menu replaced the intervening modal")
            modal:Close(true)
        end)
    end)
    context.test("physical context menus respect higher-window occlusion", function()
        withWindow({Id = "context_occlusion", Title = "Context occlusion", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Blocked", Default = false})
            local upper = ui:CreateWindow({Id = "context_occluder", Title = "Occluder", Size = UDim2.fromOffset(500, 360)})
            upper.Root.Position = window.Root.Position
            upper.Root.Size = window.Root.Size
            local point = toggle.Root.AbsolutePosition + Vector2.new(2, 2)
            assert(ui:CanInteract(toggle.Root, point) == false, "fixture did not place the higher window above the context target")
            assert(ui.Context:Open(toggle, point) == nil, "physical context menu bypassed higher-window occlusion")
            upper:Destroy()
        end)
    end)
    context.test("context menu skips actions removed by an earlier applicability check", function()
        withWindow({Id = "context_removed_action", Title = "Context actions", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Value", Default = false})
            local second
            ui:RegisterContextAction("A", function() end, {AppliesTo = function()
                second:Destroy()
                return true
            end})
            second = ui:RegisterContextAction("B", function() end)
            local opened, record = pcall(ui.Context.Open, ui.Context, toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(opened and record, "removing a later context action during menu build raised an error")
            local labels = {}
            for _, child in ipairs(record.Content:FindFirstChild("Actions"):GetChildren()) do
                if child:IsA("GuiButton") then labels[child.Text] = true end
            end
            assert(labels["A"] and not labels["B"], "context menu rendered an action after it was removed")
            record:Close(true)
        end)
    end)
    context.test("context menu clears its record after an external close", function()
        withWindow({Id = "context_record", Title = "Context record", ConfirmClose = false}, function(ui, window)
            local toggle = window:Tab({Name = "Controls"}):Section({Name = "Values"}):Toggle({Name = "Value", Default = false})
            local record = ui.Context:Open(toggle, toggle.Root.AbsolutePosition + Vector2.new(2, 2))
            assert(record and ui.Context.Record == record and ui.Context.Root == record.Root, "context menu did not retain its opened record")
            record:Close(true)
            assert(ui.Context.Record == nil and ui.Context.Root == nil, "external close left a stale context menu record")
        end)
    end)
    context.test("toasts size their body from wrapped text measurement", function()
        withWindow({Id = "toast_wrapping", Title = "Toast wrapping", ConfirmClose = false}, function(ui)
            local text = string.rep("wrapped notification body ", 18)
            local entry = ui:Notify({Text = text, Duration = 0})
            local body
            for _, child in ipairs(entry.Root:GetChildren()) do
                if child:IsA("TextLabel") and child.Text == text then body = child end
            end
            assert(body, "toast body label was not created")
            local expected = math.max(17, math.ceil(ui.Layout:MeasureWrapped(text, entry.Root.Size.X.Offset - 32, 12).Y))
            assert(body.Size.Y.Offset == expected and entry.Root.Size.Y.Offset == 52 + expected, "toast did not use its wrapped text height")
            entry:Dismiss()
        end)
    end)
    context.test("own UIScale changes dimensions but not parent-space translation", function()
        withWindow({Id = "scale_space", Size = UDim2.fromOffset(360, 260)}, function(ui)
            local frame = Instance.new("Frame")
            frame.BackgroundTransparency = 1
            frame.Size = UDim2.fromOffset(100, 100)
            frame.Position = UDim2.fromOffset(100, 100)
            frame.Parent = ui.Layer
            local scale = Instance.new("UIScale")
            scale.Scale = 1.5
            scale.Parent = frame
            task.wait()
            local before = frame.AbsolutePosition
            assert(math.abs(frame.AbsoluteSize.X - 150) < 0.01)
            frame.Position = UDim2.fromOffset(160, 160)
            task.wait()
            local delta = frame.AbsolutePosition - before
            assert(math.abs(delta.X - 60) < 0.01 and math.abs(delta.Y - 60) < 0.01, "fixture/engine coordinate spaces disagree")
        end)
    end)
    context.test("minimized windows reject drag until restored", function()
        withWindow({Id = "rolled_drag", Size = UDim2.fromOffset(360, 260)}, function(ui, window)
            window:SetMinimized(true, true)
            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 10, 10))
            assert(not window.Dragging and not ui.Input.Dragging, "minimized window accepted a drag gesture")
            window:SetMinimized(false, true)
            window:BeginDrag(input(Enum.UserInputType.MouseButton1, 10, 10))
            assert(window.Dragging and ui.Input.Dragging, "restored window did not accept a drag gesture")
            ui.Input:_handleMoved(input(Enum.UserInputType.MouseMovement, 30, 30), false)
            ui.Runtime:Step(1)
            ui.Input:_handleEnded(input(Enum.UserInputType.MouseButton1, 30, 30), false)
            ui.Runtime:Step(1)
            assert(not window.Dragging and not window.DragMotion)
        end)
    end)
    context.test("expanding after constrained fit preserves the normal size", function()
        withWindow({Id = "expanded_normal", Size = UDim2.fromOffset(600, 600), ShowExpand = true}, function(ui, window)
            local normal = window.NormalSize
            ui.Layer.Size = UDim2.fromOffset(400, 400)
            window:Fit()
            assert(window.LogicalSize.X < normal.X and window.LogicalSize.Y < normal.Y, "fixture did not constrain the window")
            window:SetExpanded(true)
            ui.Layer.Size = UDim2.fromOffset(1000, 900)
            window:SetExpanded(false)
            assert(window.NormalSize == normal and window.LogicalSize == normal, "expanded fit overwrote the preserved normal geometry")
        end)
    end)
end
