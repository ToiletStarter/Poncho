return function(Poncho, context)
    local function withUi(callback, options)
        local settings = {Name = "PonchoCoreEdges", ConfigNamespace = "core_edges", Intro = false, AutoLoad = false, AutoSave = false, DisableAnimations = true, SessionKey = false}
        for name, value in pairs(options or {}) do settings[name] = value end
        local ui = Poncho.new(settings)
        if context.prepare then context.prepare(ui) end
        local ok, detail = xpcall(function() callback(ui) end, debug.traceback)
        ui:Unload()
        assert(ok, detail)
    end

    context.test("rejected profile values restore the complete Config transaction", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "profiles"}):Tab({Name = "Main"}):Section({Name = "Values"})
            local dropdown = section:Dropdown({Name = "Mode", Flag = "mode", Options = {"A", "B"}, Default = "A"})
            assert(ui.Config:Save({mode = "A"}, "before"))
            assert(ui.Config:SetMetadata({Source = "rejected"}))
            assert(ui.Config:Save({mode = "missing"}, "rejected"))
            assert(ui.Config:SetMetadata({Source = "before"}))
            assert(ui.Config:Save({mode = "A"}, "before"))
            local ok = ui:LoadConfig("rejected")
            assert(ok == false and dropdown:Get() == "A")
            assert(ui.Config.Profile == "before")
            assert(ui.Config:GetMetadata().Source == "before", "failed load replaced active metadata")
            assert(ui.Config.Values.mode == "A", "failed load replaced active Config values")
            local loaded, reason = ui:LoadConfig("missing")
            assert(not loaded and type(reason) == "string" and reason:find("not found", 1, true), "load failure returned a path instead of its cause")
        end)
    end)

    context.test("public flag notifications reconcile after profile commits", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "flags"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
            local calls = 0
            ui:OnFlagChanged("enabled", function(value) assert(value == true); calls += 1 end)
            assert(ui:ApplyConfig({enabled = true}))
            task.wait()
            assert(calls == 1, "profile application never notified the public state consumer")
        end)
    end)

    context.test("profile notifications report live reentrant flag values", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "reentrant_flags"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "First", Flag = "reentrant.first", Default = false, Callback = function(value)
                if value then assert(ui:SetFlag("reentrant.second", false)) end
            end})
            section:Toggle({Name = "Second", Flag = "reentrant.second", Default = false})
            local observed = {}
            ui:OnFlagChanged("reentrant.second", function(value) observed[#observed + 1] = value end)
            assert(ui:ApplyConfig({["reentrant.first"] = true, ["reentrant.second"] = true}))
            assert(observed[#observed] == false and observed[#observed] == ui:GetFlag("reentrant.second"), "final profile notification used a stale live value")
        end)
    end)

    context.test("reentrant profile callbacks persist extra flags and refresh dependents", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "reentrant_persistence"}):Tab({Name = "Main"}):Section({Name = "Values"})
            section:Toggle({Name = "Source", Flag = "reentrant.source", Default = false, Callback = function(value)
                if value then assert(ui:SetFlag("reentrant.derived", false)) end
            end})
            section:Toggle({Name = "Derived", Flag = "reentrant.derived", Default = true})
            local dependent = section:Input({Name = "Dependent", Default = "visible"})
            dependent:DependsOn("reentrant.derived", true)
            ui.AutoSave = true
            assert(ui:ApplyConfig({["reentrant.source"] = true}))
            assert(not dependent.Root.Visible, "reentrant flag updates did not refresh dependent controls")
            assert(ui.PendingSave ~= nil, "reentrant flag updates did not request persistence")
            ui.Runtime:Step(0.5)
            local values, saved = ui.Config:Load("default")
            assert(saved and values["reentrant.derived"] == false, "reentrant flag updates were not persisted")
        end)
    end)

    context.test("public custom widgets do not require private notification methods", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "custom"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            ui:RegisterWidget("Value", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                local handle = {Root = root, Flag = options.Flag, Name = options.Name, Value = 1}
                function handle:Get() return self.Value end
                function handle:Validate(value) if type(value) ~= "number" then return nil, "expected number" end; return value end
                function handle:Set(value) self.Value = value; return true end
                function handle:Refresh() end
                function handle:Destroy() self.Root:Destroy() end
                return handle
            end)
            local value = section:Widget("Value", {Name = "Custom value", Flag = "custom.value"})
            assert(ui:ApplyConfig({["custom.value"] = 7}))
            assert(value:Get() == 7 and #ui.Errors == 0, "a conventional custom widget needed private _Notify")
        end)
    end)

    context.test("dependency removal and hidden libraries cannot leave visible orphan state", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "dependencies"})
            local tab = window:Tab({Name = "Main"})
            local source = tab:Section({Name = "Source"}):Toggle({Name = "Enabled", Flag = "enabled", Default = true})
            local dependent = tab:Section({Name = "Dependent"}):Input({Name = "Conditional", Default = "value"})
            dependent:DependsOn("enabled")
            assert(dependent.Root.Visible)
            source:Destroy()
            task.wait()
            assert(not dependent.Root.Visible, "destroyed source left dependent controls visible")
            ui:SetVisible(false)
            local later = ui:CreateWindow({Id = "later"})
            assert(not later.Visible and not later.Root.Visible, "new window ignored hidden library state")
        end)
    end)

    context.test("custom layout failures cannot lock later section refreshes", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "layout"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            local broken = false
            ui:RegisterWidget("CustomLayout", function(factory)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                return {Root = root, NoConfig = true, Refresh = function() if broken then error("intentional reflow failure") end end, Destroy = function() root:Destroy() end}
            end)
            section:Widget("CustomLayout")
            broken = true
            local ok = pcall(section.Refresh, section)
            assert(ok and not section.Reflowing, "custom refresh failure escaped or permanently locked layout")
            broken = false
            section:Refresh()
            assert(not section.Reflowing and #ui.Errors == 1)
        end)
    end)

    context.test("metadata mutators participate in debounced persistence", function()
        withUi(function(ui)
            ui.AutoSave = true
            assert(ui:SetToggleKey(Enum.KeyCode.F8))
            assert(ui.PendingSave ~= nil, "menu binding edits did not request autosave")
            ui.Runtime:Step(0.5)
            assert(ui.Config:GetMetadata().ToggleKey == "F8")
            assert(ui.Theme:SetPreset("Slate", true))
            task.wait()
            assert(ui.PendingSave ~= nil, "theme changes did not request autosave")
            ui.Runtime:Step(0.5)
            assert(ui.Config:GetMetadata().Preset == "Slate")
        end)
    end)

    context.test("visibility binding metadata round trips non-display enum names", function()
        withUi(function(ui)
            assert(ui:SetToggleKey(Enum.KeyCode.PageUp))
            local metadata = ui:_Metadata()
            assert(ui:SetToggleKey(Enum.KeyCode.F8))
            ui:_ApplyMetadata(metadata)
            assert(ui.ToggleKey == Enum.KeyCode.PageUp, "visibility binding metadata stored an unparseable display label")
        end)
    end)

    context.test("settings menu key follows a hot configuration load", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "menu_key_load"})
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            assert(ui.Config:SetMetadata({ToggleKey = "F8"}))
            assert(ui.Config:Save({}, "menu_key_load"))
            assert(ui:SetToggleKey(Enum.KeyCode.PageUp))
            assert(ui:LoadConfig("menu_key_load"))
            assert(controls.MenuKey:GetBinding() == Enum.KeyCode.F8, "settings menu key did not follow the loaded configuration")
        end)
    end)

    context.test("reduced motion respects Roblox preferences without replacing user style choices", function()
        local service = game:GetService("GuiService")
        local previousEnabled = service.ReducedMotionEnabled
        local previousSignal = service.GetPropertyChangedSignal
        local signal = {Listeners = {}}
        function signal:Connect(callback)
            local connection = {Connected = true, Callback = callback}
            function connection:Disconnect() self.Connected = false end
            self.Listeners[#self.Listeners + 1] = connection
            return connection
        end
        function signal:Fire()
            for _, connection in ipairs(self.Listeners) do if connection.Connected then connection.Callback() end end
        end
        service.ReducedMotionEnabled = true
        service.GetPropertyChangedSignal = function(_, property)
            assert(property == "ReducedMotionEnabled")
            return signal
        end
        local ok, detail = xpcall(function()
            withUi(function(ui)
                assert(ui.Flags.DisableAnimations and ui.ManualDisableAnimations == false, "default reduced motion did not follow Roblox preference")
                local controls = ui:CreateSettings(ui:CreateWindow({Id = "reduced_motion"}):Tab({Name = "Settings"}))
                assert(controls.RespectReducedMotion and controls.ReducedMotion:Get() == false, "settings did not separate the system preference from the user override")
                controls.RespectReducedMotion:Set(false)
                assert(ui.Flags.DisableAnimations == false, "opting out did not restore the user motion preference")
                controls.ReducedMotion:Set(true)
                assert(ui.Flags.DisableAnimations == true)
                controls.ReducedMotion:Set(false)
                assert(ui.Flags.DisableAnimations == false)
                service.ReducedMotionEnabled = false
                signal:Fire()
                assert(ui.Flags.DisableAnimations == false, "system changes overrode an explicit opt-out")
                controls.RespectReducedMotion:Set(true)
                service.ReducedMotionEnabled = true
                signal:Fire()
                assert(ui.Flags.DisableAnimations == true, "system reduced motion changes were not observed")
                local style = ui:_Metadata().Style
                assert(style.DisableAnimations == false and style.RespectReducedMotion == true, "effective system state replaced persisted user style choices")
            end, {DisableAnimations = false})
        end, debug.traceback)
        service.ReducedMotionEnabled = previousEnabled
        service.GetPropertyChangedSignal = previousSignal
        assert(ok, detail)
    end)

    context.test("instant theme imports cancel active property tweens", function()
        local Theme = context.modules.Theme
        local root = Instance.new("Folder")
        local target = Instance.new("Frame")
        target.Parent = root
        local pending = {}
        local animation = {}
        function animation:Tween(instance, _, goals)
            local property, value = next(goals)
            local record = {Instance = instance, Property = property, Value = value, Cancelled = false}
            pending[#pending + 1] = record
            return record
        end
        function animation:Cancel(instance, property)
            for _, record in ipairs(pending) do
                if record.Instance == instance and record.Property == property then record.Cancelled = true end
            end
        end
        local theme = Theme.new(animation)
        theme:Bind(target, "Accent", "BackgroundColor3")
        local previous = Color3.fromRGB(40, 80, 120)
        local imported = Color3.fromRGB(180, 70, 40)
        assert(theme:Set("Accent", previous, false))
        assert(theme:Import({Accent = imported}, true))
        for _, record in ipairs(pending) do
            if not record.Cancelled then record.Instance[record.Property] = record.Value end
        end
        assert(target.BackgroundColor3 == imported, "a completed pre-import tween overwrote the instant theme value")
        theme:Destroy()
        root:Destroy()
    end)

    context.test("instant theme role updates cancel active property tweens", function()
        local Theme = context.modules.Theme
        local root = Instance.new("Folder")
        local target = Instance.new("Frame")
        target.Parent = root
        local pending = {}
        local animation = {}
        function animation:Tween(instance, _, goals)
            local property, value = next(goals)
            local record = {Instance = instance, Property = property, Value = value, Cancelled = false}
            pending[#pending + 1] = record
            return record
        end
        function animation:Cancel(instance, property)
            for _, record in ipairs(pending) do
                if record.Instance == instance and record.Property == property then record.Cancelled = true end
            end
        end
        local theme = Theme.new(animation)
        theme:Bind(target, "Accent", "BackgroundColor3")
        local previous = Color3.fromRGB(30, 70, 110)
        local selected = Color3.fromRGB(170, 60, 30)
        assert(theme:Set("Accent", previous, false))
        assert(theme:Set("Accent", selected, true))
        for _, record in ipairs(pending) do
            if not record.Cancelled then record.Instance[record.Property] = record.Value end
        end
        assert(target.BackgroundColor3 == selected, "a completed pre-update tween overwrote the instant role value")
        theme:Destroy()
        root:Destroy()
    end)

    context.test("intro progress applies motion speed exactly once", function()
        withUi(function(ui)
            local durations = {}
            ui.Flags.DisableAnimations = false
            ui.Flags.AnimationSpeed = 2
            ui.Animation._services.TweenService = {
                Create = function(_, _, info)
                    durations[#durations + 1] = info[1]
                    return {Play = function() end, Cancel = function() end}
                end,
            }
            assert(ui:PlayIntro(2))
            assert(math.abs(durations[2] - 1) < 0.001 and math.abs(durations[3] - 1) < 0.001, "intro tween duration applied motion speed more than once")
            local due
            for _, job in pairs(ui.Runtime.Jobs) do if job.Due then due = job.Due end end
            assert(due and math.abs(due - 1) < 0.001, "intro cleanup did not share the tween timeline")
        end)
    end)

    context.test("settings refuses active profile deletion without discarding queued work", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "delete_active"})
            local toggle = window:Tab({Name = "Main"}):Section({Name = "Values"}):Toggle({Name = "Enabled", Flag = "delete_active.enabled", Default = false})
            assert(ui:SaveConfig("delete_active"))
            ui.AutoSave = true
            assert(toggle:Set(true))
            assert(ui.PendingSave ~= nil)
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            controls.Profiles:Set("delete_active", true)
            assert(controls.Delete:Activate())
            task.wait()
            assert(ui.Popup.Active and ui.Popup.Active:Accept())
            assert(ui.Config:IsFile(ui.Config:Path("delete_active")), "settings deleted the active profile")
            assert(ui.Config.Profile == "delete_active" and ui.PendingSave ~= nil, "active profile deletion changed or discarded queued work")
        end)
    end)

    context.test("settings deletion preserves another profile's queued autosave", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "delete_other"})
            local toggle = window:Tab({Name = "Main"}):Section({Name = "Values"}):Toggle({Name = "Enabled", Flag = "delete_other.enabled", Default = false})
            assert(ui:SaveConfig("delete_active"))
            assert(ui.Config:Save({["delete_other.enabled"] = false}, "delete_target"))
            local _, loaded = ui.Config:Load("delete_active")
            assert(loaded)
            ui.AutoSave = true
            assert(toggle:Set(true))
            assert(ui.PendingSave ~= nil)
            local controls = ui:CreateSettings(window:Tab({Name = "Settings"}))
            controls.Profiles:Set("delete_target", true)
            assert(controls.Delete:Activate())
            task.wait()
            assert(ui.Popup.Active and ui.Popup.Active:Accept())
            assert(not ui.Config:IsFile(ui.Config:Path("delete_target")), "settings did not delete the inactive profile")
            assert(ui.Config.Profile == "delete_active" and ui.PendingSave ~= nil, "inactive deletion discarded the active profile's queued save")
            ui.Runtime:Step(0.5)
            local values, saved = ui.Config:Load("delete_active")
            assert(saved and values["delete_other.enabled"] == true, "active autosave did not survive inactive profile deletion")
        end)
    end)

    context.test("context extensions have owned removal and applicability", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "context"}):Tab({Name = "Main"}):Section({Name = "Values"})
            local toggle = section:Toggle({Name = "Toggle", Default = false})
            local text = section:Input({Name = "Text", Default = "value"})
            local token = ui:RegisterContextAction("Toggle action", function() end, {AppliesTo = function(widget) return widget.Kind == "Toggle" end})
            assert(type(token) == "table" and type(token.Destroy) == "function", "context registration has no lifetime token")
            local record = ui.Context:Open(text, Vector2.new(100, 100))
            for _, child in ipairs(record.Content:GetDescendants()) do
                assert(not (child:IsA("TextButton") and child.Text == "Toggle action"), "context action ignored its applicability")
            end
            ui.Popup:Close(true)
            record = ui.Context:Open(toggle, Vector2.new(100, 100))
            local found = false
            for _, child in ipairs(record.Content:GetDescendants()) do if child:IsA("TextButton") and child.Text == "Toggle action" then found = true end end
            assert(found)
            token:Destroy()
            token:Destroy()
            assert(ui.Context.Actions["Toggle action"] == nil and #ui.Popups == 0)
        end)
    end)

    context.test("flag facade preserves live value types for bound toggles", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "typed_flags"}):Tab({Name = "Main"}):Section({Name = "Values"})
            local toggle = section:Toggle({Name = "Bound", Flag = "bound", Default = false, Keybind = Enum.KeyCode.G})
            local observed
            ui:OnFlagChanged("bound", function(value) observed = value end)
            assert(ui:GetWidget("bound") == toggle and ui:GetFlag("bound") == false)
            assert(ui:SetFlag("bound", true))
            task.wait()
            assert(observed == true and ui:GetFlag("bound") == true, "flag subscription exposed a persistence envelope instead of its live value")
            assert(ui:SetFlag("bound", "bad") == false)
        end)
    end)

    context.test("rollback rejection is observable and never fabricates restored state", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "rollback"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            ui:RegisterWidget("RollbackValue", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                local widget = {Root = root, Name = options.Name, Flag = options.Flag, Value = 1}
                function widget:Get() return self.Value end
                function widget:Validate(value) return value end
                function widget:Set(value)
                    if options.RejectApply and value == 2 then return false, "apply rejected" end
                    if options.RejectRestore and value == 1 and self.Value == 2 then return false, "restore rejected" end
                    self.Value = value
                    return true
                end
                function widget:Refresh() end
                function widget:Destroy() root:Destroy() end
                return widget
            end)
            local first = section:Widget("RollbackValue", {Name = "First", Flag = "first", RejectRestore = true})
            section:Widget("RollbackValue", {Name = "Second", Flag = "second", RejectApply = true})
            ui.Loaded = {first = 1, second = 1}
            local ok, reason = ui:ApplyConfig({first = 2, second = 2})
            assert(not ok and reason:find("rollback", 1, true), "incomplete rollback was reported as an ordinary apply rejection")
            assert(first:Get() == 2 and ui.Loaded.first == 2, "failed rollback fabricated saved state")
            assert(#ui.Errors > 0 and ui.Errors[#ui.Errors]:find("restore rejected", 1, true))
            assert(not ui.Applying)
        end)
    end)

    context.test("window construction failure returns ownership to baseline", function()
        withUi(function(ui)
            local initial = ui:Snapshot()
            local owned = ui.Owner:Count()
            local roots = #ui.WindowLayer:GetChildren()
            local ok = pcall(ui.CreateWindow, ui, {Id = "invalid_window", MinimumSize = "not-a-vector"})
            assert(not ok, "invalid window options were accepted")
            assert(#ui.WindowLayer:GetChildren() == roots, "failed window retained its GUI root")
            assert(ui.Owner:Count() == owned and #ui.Theme.Bindings == initial.ThemeBindings, "failed window retained connections or bindings")
            assert(ui:CreateWindow({Id = "replacement"}), "failed construction prevented later windows")
        end)
    end)

    context.test("custom serialization failures cannot strand configuration transactions", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "serialization"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            local source = section:Toggle({Name = "Enabled", Flag = "enabled", Default = false})
            ui:RegisterWidget("SerializedValue", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                local widget = {Root = root, Name = options.Name, Flag = options.Flag, Value = 1, RejectAll = false}
                function widget:Get() return self.Value end
                function widget:Serialize()
                    if self.RejectAll or self.Value == 2 then error("intentional serialization failure") end
                    return self.Value
                end
                function widget:Validate(value) return value end
                function widget:Set(value) self.Value = value; return true end
                function widget:Refresh() end
                function widget:Destroy() root:Destroy() end
                return widget
            end)
            local custom = section:Widget("SerializedValue", {Name = "Serialized", Flag = "serialized"})
            assert(ui.Config:Save({serialized = 1}, "before"))
            assert(ui.Config:Save({serialized = 2}, "rejected"))
            local _, loaded = ui.Config:Load("before")
            assert(loaded)
            local completed, applied, reason = pcall(ui.LoadConfig, ui, "rejected")
            assert(completed and not applied and type(reason) == "string", "post-set serialization escaped the profile transaction")
            assert(not ui.Applying and custom:Get() == 1 and ui.Config.Profile == "before", "failed serialization stranded or partly committed the transaction")
            custom.RejectAll = true
            completed, applied, reason = pcall(ui.ApplyConfig, ui, {serialized = 2})
            assert(completed and not applied and type(reason) == "string", "preflight serialization escaped ApplyConfig")
            assert(not ui.Applying and custom:Get() == 1)
            custom.RejectAll = false
            local observed = false
            ui:OnFlagChanged("enabled", function(value) observed = value end)
            ui.AutoSave = true
            source:Set(true)
            task.wait()
            assert(observed and ui.PendingSave ~= nil, "serialization failure disabled later state notifications or autosave")
        end)
    end)

    context.test("custom serialization failures return explicit save and export errors", function()
        withUi(function(ui)
            local section = ui:CreateWindow({Id = "serialize_save"}):Tab({Name = "Main"}):Section({Name = "Custom"})
            ui:RegisterWidget("BadSerializer", function(factory, options)
                local root = Instance.new("Frame")
                root.Size = UDim2.fromOffset(100, 30)
                root.Parent = factory.Container
                return {Root = root, Flag = options.Flag, Name = options.Name, Get = function() return 1 end, Set = function() return true end, Validate = function(_, value) return value end, Serialize = function() error("intentional serializer rejection") end, Refresh = function() end, Destroy = function() root:Destroy() end}
            end)
            section:Widget("BadSerializer", {Name = "Bad serializer", Flag = "bad_serializer"})
            local path = ui.Config:Path()
            local existed = ui.Config:IsFile(path)
            local before = existed and ui.Config.APIs.readfile(path)
            for _, callback in ipairs({ui.SaveConfig, ui.CopyConfig}) do
                local completed, accepted, reason = pcall(callback, ui)
                assert(completed and accepted == false and type(reason) == "string", "serializer error escaped a public config operation")
            end
            assert(ui.Config:IsFile(path) == existed, "failed serialization created or deleted a profile")
            if existed then assert(ui.Config.APIs.readfile(path) == before, "failed serialization wrote a partial profile") end
        end)
    end)

    context.test("window navigation layout survives serialized restoration", function()
        withUi(function(ui)
            local window = ui:CreateWindow({Id = "nav", Navigation = "Sidebar", Size = UDim2.fromOffset(760, 580)})
            window:Tab({Name = "Overview"})
            local serialized = window:Serialize()
            assert(window:SetNavigation("Tabs"))
            window:Restore(serialized)
            window:Refresh()
            assert(window.Navigation == "Sidebar" and window.EffectiveNavigation == "Sidebar", "navigation was not persisted")
        end)
    end)
end
