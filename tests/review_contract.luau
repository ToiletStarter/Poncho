return function(Poncho, context)
    local serial = 0
    local function withUI(callback)
        serial += 1
        local ui = Poncho.new({Name = "Poncho Review Contract", ConfigFolder = "PonchoContract", ConfigNamespace = "review_" .. serial, AutoLoad = false, AutoSave = false, Intro = false, DisableAnimations = true})
        local window = ui:CreateWindow({Title = "Review"})
        local section = window:Tab({Name = "Contract"}):Section({Name = "Review"})
        local ok, detail = xpcall(function() callback(ui, section) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    local function custom(context, options)
        local root = Instance.new("Frame")
        root.Name = options.Name or "Custom"
        root.Size = UDim2.fromOffset(100, 28)
        root.Parent = context.Container
        local widget = {Root = root, Flag = options.Flag, NoConfig = true, Name = options.Name}
        function widget:Refresh() end
        function widget:Destroy() root:Destroy() end
        return widget
    end

    context.test("review saves preserve a separately selected startup profile", function()
        withUI(function(ui)
            assert(ui:SaveConfig("A"))
            assert(ui.Config:Duplicate("A", "B"))
            assert(ui:SetAutoload("B"))
            assert(ui:SaveConfig())
            assert(ui.Config.Profile == "A" and ui.Config:GetAutoload() == "B")
            ui.AutoSave = true
            ui:_QueueSave()
            ui.Runtime:Step(0.5)
            assert(ui.Config:GetAutoload() == "B", "autosave replaced the startup profile")
        end)
    end)

    context.test("review deleted startup profiles are repaired by the next save", function()
        withUI(function(ui)
            assert(ui:SaveConfig("A"))
            assert(ui.Config:Duplicate("A", "B"))
            assert(ui:SetAutoload("B"))
            assert(ui.Config:Delete("B"))
            assert(ui:SaveConfig())
            assert(ui.Config:GetAutoload() == "A", "save preserved a dangling startup marker")
            local _, loaded = ui.Config:Load(ui.Config:GetAutoload())
            assert(loaded)
        end)
    end)

    context.test("review required marker failure is returned as a partial save failure", function()
        withUI(function(ui)
            local original = ui.Config.SetAutoload
            ui.Config.SetAutoload = function() return false, "intentional marker denial" end
            local returned, saved, detail = pcall(ui.SaveConfig, ui, "A")
            ui.Config.SetAutoload = original
            assert(returned and saved == false and type(detail) == "string" and detail:find("autoload", 1, true))
            assert(ui.Config:IsFile(ui.Config:Path("A")), "successful profile write was not retained")
        end)
    end)

    context.test("review failed factories clean roots created outside section columns", function()
        withUI(function(ui, section)
            local sentinel = Instance.new("Frame")
            sentinel.Parent = ui.Layer
            local orphan
            ui:RegisterWidget("Outside", function(builder)
                orphan = Instance.new("Frame")
                orphan.Parent = builder.Library.Layer
                return {Root = orphan}
            end)
            assert(not pcall(function() section:Widget("Outside") end))
            assert(orphan.Parent == nil and sentinel.Parent == ui.Layer)
            assert(#ui.Widgets == 0 and #section.Widgets == 0)
        end)
    end)

    context.test("review malformed factory returns roll back roots and resources", function()
        withUI(function(ui, section)
            local roots, scopes, released = #section.Columns[1]:GetChildren(), section.Scope:Count(), 0
            ui.RegisteredWidgets.Broken = function(builder)
                local root = Instance.new("Frame")
                root.Parent = builder.Container
                builder.Section.Scope:Give(function() released += 1 end)
                return nil
            end
            assert(not pcall(function() section:Widget("Broken") end))
            assert(#section.Columns[1]:GetChildren() == roots and section.Scope:Count() == scopes and released == 1)
        end)
    end)

    context.test("review failed custom reflow preserves indexes values and layout readiness", function()
        withUI(function(ui, section)
            ui.Loaded.reusable = 17
            local widgets, scopes = #ui.Widgets, section.Scope:Count()
            ui.RegisteredWidgets.Broken = function(builder, options)
                local widget = custom(builder, options)
                function widget:Refresh() error("intentional custom refresh rejection") end
                return widget
            end
            assert(not pcall(function() section:Widget("Broken", {Name = "Broken", Flag = "reusable"}) end))
            assert(#ui.Widgets == widgets and #section.Widgets == 0 and section.Scope:Count() == scopes)
            assert(ui.FlagWidgets.reusable == nil and ui.Loaded.reusable == 17 and not section.Reflowing)
            ui.RegisteredWidgets.Custom = custom
            local widget = section:Widget("Custom", {Name = "Replacement", Flag = "reusable"})
            assert(ui.FlagWidgets.reusable == widget)
        end)
    end)

    context.test("review conventional custom widgets unregister on individual and section teardown", function()
        withUI(function(ui, section)
            ui.RegisteredWidgets.Custom = custom
            local widget = section:Widget("Custom", {Name = "Individual", Flag = "custom"})
            widget:Destroy()
            widget:Destroy()
            assert(ui.FlagWidgets.custom == nil and #ui.Widgets == 0 and #section.Widgets == 0)
            section:Widget("Custom", {Name = "Section", Flag = "custom"})
            section:Destroy()
            assert(ui.FlagWidgets.custom == nil and #ui.Widgets == 0)
        end)
    end)

    context.test("review popup close callback errors do not abort replacement", function()
        withUI(function(ui, section)
            local before = #ui.Errors
            ui.Popup:Open(section, nil, Vector2.new(180, 100), function() end, {OnClose = function() error("intentional close rejection") end})
            local replacement
            local ok = pcall(function() replacement = ui.Popup:Open(section, nil, Vector2.new(180, 100), function() end) end)
            assert(ok and replacement and ui.Popup.Active == replacement, "throwing close prevented replacement")
            assert(#ui.Errors == before + 1, "close error was lost or reported twice")
            ui.Popup:Close(true)
            assert(#ui.Popup.Entries == 0)
        end)
    end)

    context.test("review popup scale recomputes after layer shrink grow and logical resize", function()
        withUI(function(ui, section)
            ui.Layer.Size = UDim2.fromOffset(800, 600)
            ui:SetStyle({Scale = 1.5})
            task.wait()
            local popup = ui.Popup:Open(section, nil, Vector2.new(320, 280), function() end)
            ui.Layer.Size = UDim2.fromOffset(200, 200)
            task.wait()
            ui.Popup:Reflow()
            task.wait()
            local size = popup.Root.AbsoluteSize
            assert(size.X <= 188.5 and size.Y <= 188.5, "popup scale ignored the shrunken viewport")
            popup:Resize(Vector2.new(500, 450))
            task.wait()
            size = popup.Root.AbsoluteSize
            assert(size.X <= 188.5 and size.Y <= 188.5, "popup resize used stale viewport bounds")
            ui.Layer.Size = UDim2.fromOffset(800, 600)
            task.wait()
            popup:Resize(Vector2.new(320, 280))
            task.wait()
            assert(math.abs(popup.Root:FindFirstChildOfClass("UIScale").Scale - 1.5) < 0.01)
        end)
    end)
end
