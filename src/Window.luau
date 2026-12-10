local Util = require("Util")
local Ownership = require("Ownership")
local Widgets = require("Widgets")

local Window = {}
Window.__index = Window
local Tab = {}
Tab.__index = Tab
local SubTab = {}
SubTab.__index = SubTab
local Section = {}
Section.__index = Section

local function pointer(input)
    local position = input and input.Position
    return Vector2.new(Util.Finite(position and position.X, 0), Util.Finite(position and position.Y, 0))
end

local function pressing(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function guiRect(gui, includeHidden)
    if typeof(gui) ~= "Instance" or not gui:IsA("GuiObject") or (gui.Visible == false and not includeHidden) then return nil end
    local position, size = gui.AbsolutePosition, gui.AbsoluteSize
    local width, height = Util.Finite(size and size.X, 0), Util.Finite(size and size.Y, 0)
    if width <= 0 or height <= 0 then return nil end
    return {X = Util.Finite(position and position.X, 0), Y = Util.Finite(position and position.Y, 0), Width = width, Height = height}
end

local function recordRect(record)
    if typeof(record) == "Instance" then return guiRect(record) end
    if type(record) ~= "table" or record.Visible == false then return nil end
    if record.Root then
        local root = guiRect(record.Root)
        if root then return root end
    end
    local position, size = record.Position, record.Size
    local x = Util.Finite(record.X or record.Left or (position and position.X), nil)
    local y = Util.Finite(record.Y or record.Top or (position and position.Y), nil)
    local width = Util.Finite(record.Width or (size and size.X), nil)
    local height = Util.Finite(record.Height or (size and size.Y), nil)
    if x == nil or y == nil or width == nil or height == nil or width <= 0 or height <= 0 then return nil end
    return {X = x, Y = y, Width = width, Height = height}
end

local function overlaps(left, right)
    return left.X < right.X + right.Width and right.X < left.X + left.Width and left.Y < right.Y + right.Height and right.Y < left.Y + left.Height
end

local function canInteract(library, target, point)
    if point == nil and type(library.PointerPosition) == "function" then
        local ok, current = pcall(library.PointerPosition, library)
        if ok then point = current end
    end
    local check = library.CanInteract
    return type(check) ~= "function" or check(library, target, point) ~= false
end

local function enter(library, target, property, start, finish, instant)
    library.Animation:Cancel(target, property)
    target[property] = finish
    if instant or library.Flags.DisableAnimations then return end
    target[property] = start
    library.Animation:Tween(target, 0.2, {[property] = finish}, Enum.EasingStyle.Quint)
end

local function scroll(library, parent, name)
    local frame = Util.Create("ScrollingFrame", {Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = library.Theme:Get("TextMuted"), ScrollingDirection = Enum.ScrollingDirection.Y}, parent)
    Util.Create("UIPadding", {PaddingLeft = UDim.new(0, 1), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 8)}, frame)
    Util.Create("UIListLayout", {Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
    return frame
end

local function sectionRoot(parent, name, layoutOrder)
    local root = Util.Create("Frame", {Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = layoutOrder or 0}, parent)
    Util.Create("UIListLayout", {Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder}, root)
    return root
end

function Section.new(owner, options, parent)
    options = options or {}
    local library = owner.Library
    local self = setmetatable({Library = library, Owner = owner, Scope = Ownership.new(), Name = options.Name or "Section", RequestedColumns = math.floor(Util.Clamp(Util.Finite(options.Columns, 1), 1, 3)), Widgets = {}, Columns = {}, Collapsed = false, Destroyed = false, Reflowing = false}, Section)
    self.Root = Util.Create("Frame", {Name = self.Name, BackgroundColor3 = library.Theme:Get("Surface"), Size = UDim2.new(1, -1, 0, 40), LayoutOrder = #owner.Sections + 1}, parent)
    library.Theme:Bind(self.Root, "Surface", "BackgroundColor3")
    library.Layout:Round(self.Root)
    library.Layout:Stroke(self.Root, "Stroke", 0.65)
    self.Header = library.Layout:Button(self.Root, self.Name, self.Scope, {Transparent = true, Align = Enum.TextXAlignment.Left, Role = "TextStrong", Name = "SectionHeader", TextSize = 15})
    self.Chevron = library.Layout:Text(self.Header, options.Collapsible == false and "" or "−", {Align = Enum.TextXAlignment.Right, Role = "TextMuted"})
    self.Body = Util.Create("Frame", {Name = "SectionBody", BackgroundTransparency = 1}, self.Root)
    for index = 1, self.RequestedColumns do
        self.Columns[index] = Util.Create("Frame", {Name = "Column" .. index, BackgroundTransparency = 1}, self.Body)
    end
    if options.Collapsible ~= false then
        self.Scope:Give(self.Header.Activated:Connect(function() self:SetCollapsed(not self.Collapsed) end))
    else
        self.Header.Selectable = false
    end
    self.Scope:Give(self.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if self.LastWidth ~= self.Root.AbsoluteSize.X then self:Refresh() end
    end))
    owner.Sections[#owner.Sections + 1] = self
    owner.Scope:Give(self)
    self:Refresh()
    return self
end

function Section:_Reflow(strict)
    local tokens = self.Library.Layout:Tokens()
    local scale = self.Owner.Window.Scale.Scale
    local width = self.Root.AbsoluteSize.X / math.max(scale, 0.01)
    if width <= 0 then width = 400 end
    self.LastWidth = self.Root.AbsoluteSize.X
    local inner = math.max(1, width - tokens.Padding * 2)
    local count = math.min(self.RequestedColumns, math.max(1, math.floor((inner + tokens.Gap) / (234 + tokens.Gap))))
    local columnWidth = (inner - (count - 1) * tokens.Gap) / count
    self.Header.Position = UDim2.fromOffset(6, 2)
    self.Header.Size = UDim2.new(1, -12, 0, tokens.Header)
    self.Body.Position = UDim2.fromOffset(tokens.Padding, tokens.Header + 2)
    self.Body.Size = UDim2.new(1, -tokens.Padding * 2, 0, 1)
    self.Body.Visible = not self.Collapsed
    local heights = {}
    for index, column in ipairs(self.Columns) do
        column.Visible = index <= count
        column.Position = UDim2.fromOffset((index - 1) * (columnWidth + tokens.Gap), 0)
        column.Size = UDim2.fromOffset(columnWidth, 0)
        heights[index] = 0
    end
    for index, widget in ipairs(self.Widgets) do
        local column = math.min(count, widget.Column or ((index - 1) % count + 1))
        if widget.Root and not widget.Destroyed then
            widget.Root.Parent = self.Columns[column]
            local ok, detail = pcall(widget.Refresh, widget, columnWidth)
            if not ok then
                if strict then error(detail, 0) end
                self.Library:_Error(detail)
            end
            widget.Root.Position = UDim2.fromOffset(0, heights[column])
            if widget.Root.Visible then heights[column] += widget.Root.Size.Y.Offset + tokens.Gap end
        end
    end
    local height = 0
    for index = 1, count do
        heights[index] = math.max(0, heights[index] - tokens.Gap)
        self.Columns[index].Size = UDim2.fromOffset(columnWidth, heights[index])
        height = math.max(height, heights[index])
    end
    self.Body.Size = UDim2.new(1, -tokens.Padding * 2, 0, height)
    self.Root.Size = UDim2.new(1, -1, 0, tokens.Header + (self.Collapsed and 4 or height + tokens.Padding + 4))
end

function Section:Refresh(strict)
    if self.Destroyed or self.Reflowing then return end
    self.Reflowing = true
    local ok, detail = xpcall(function() self:_Reflow(strict) end, debug.traceback)
    self.Reflowing = false
    if not ok then
        if strict then error(detail, 0) end
        self.Library:_Error(detail)
    end
end

function Section:SetCollapsed(collapsed)
    self.Collapsed = collapsed == true
    self.Chevron.Text = self.Collapsed and "+" or "−"
    self.Library.Popup:CloseOwner(self)
    self:Refresh()
end

function Section:_addCustom(constructor, options)
    local library = self.Library
    local container = self.Columns[1]
    local attempt = Ownership.new(nil, function(detail) library:_Error(detail) end)
    local loaded = Util.Copy(library.Loaded)
    local roots = {}
    for _, child in ipairs(container:GetChildren()) do roots[child] = true end
    local descendants = {}
    for _, child in ipairs(library.Layer:GetDescendants()) do descendants[child] = true end
    local nestedWidgets = {}
    local sectionContext = setmetatable({Scope = attempt}, {__index = function(_, name)
        local value = self[name]
        if type(value) == "function" then
            return function(_, ...)
                local result = value(self, ...)
                if type(result) == "table" and result.Section == self and type(result.Destroy) == "function" and not nestedWidgets[result] then
                    nestedWidgets[result] = true
                    attempt:Give(result)
                end
                return result
            end
        end
        return value
    end})
    local created
    local ok, result = xpcall(function()
        local handle = constructor({Library = library, Container = container, Section = sectionContext, Scope = attempt}, options)
        if self.Destroyed or attempt.Destroyed then error("section was destroyed during widget construction", 0) end
        created = handle
        if type(handle) == "table" and typeof(handle.Root) == "Instance" then attempt:Give(handle.Root, "root") end
        assert(type(handle) == "table", "widget factory must return a handle")
        assert(typeof(handle.Root) == "Instance" and handle.Root:IsA("GuiObject"), "widget handle requires a GUI Root")
        assert(type(handle.Refresh) == "function" and type(handle.Destroy) == "function", "widget handle requires Refresh and Destroy methods")
        handle.Section = self
        handle.Column = options.Column and math.floor(Util.Clamp(Util.Finite(options.Column, 1), 1, self.RequestedColumns))
        handle.Library = library
        local destroy, root, disposed = handle.Destroy, handle.Root, false
        local section, scope = self, attempt
        function handle:Destroy()
            if disposed then return end
            disposed = true
            section.Scope:Remove(self)
            Util.Remove(section.Widgets, self)
            library:_UnregisterWidget(self)
            library.Animation:CancelTree(root)
            library.Theme:UnbindTree(root)
            library.Layout:UnbindTree(root)
            local completed, detail = xpcall(function() destroy(self) end, debug.traceback)
            self.Destroyed = true
            library:_DisposeTree(root)
            scope:Remove(root)
            scope:Destroy()
            if not section.Destroyed then section:Refresh() end
            if not completed then library:_Error(detail) end
        end
        attempt:Give(handle, "handle")
        self.Scope:Give(handle)
        attempt:Remove(handle)
        library:_RegisterWidget(handle)
        self.Widgets[#self.Widgets + 1] = handle
        self:Refresh(true)
        for widget in pairs(nestedWidgets) do attempt:Remove(widget) end
        return handle
    end, debug.traceback)
    if not ok then
        local owned = created and self.Scope.ByItem[created] ~= nil
        if owned then self.Scope:Clean(created) end
        for widget in pairs(nestedWidgets) do
            if attempt.ByItem[widget] then attempt:Clean(widget) end
        end
        local rollbackRoots, seen = {}, {}
        local function add(root)
            if typeof(root) == "Instance" and not seen[root] then
                seen[root] = true
                rollbackRoots[#rollbackRoots + 1] = root
            end
        end
        if not owned and type(created) == "table" then add(created.Root) end
        for _, record in ipairs(attempt.Items) do add(record.Item) end
        for _, child in ipairs(container:GetChildren()) do if not roots[child] then add(child) end end
        local retained = {}
        local function retain(root)
            if typeof(root) == "Instance" then retained[root] = true end
        end
        for _, window in ipairs(library.Windows or {}) do
            retain(window.Root)
            retain(window.RestoreHandle)
        end
        for _, widget in ipairs(library.Widgets or {}) do retain(widget.Root) end
        for _, record in ipairs(library.Popup and library.Popup.Entries or {}) do
            retain(record.Root)
            retain(record.Backdrop)
        end
        for entry in pairs(library.Toast and library.Toast.AllEntries or {}) do retain(entry.Root) end
        for _, child in ipairs(library.Layer:GetDescendants()) do
            if not descendants[child] and (child.Parent == library.Layer or descendants[child.Parent]) and not retained[child] then add(child) end
        end
        for _, root in ipairs(rollbackRoots) do
            library.Animation:CancelTree(root)
            library.Theme:UnbindTree(root)
            library.Layout:UnbindTree(root)
        end
        for _, root in ipairs(rollbackRoots) do
            library:_DisposeTree(root)
            attempt:Remove(root)
        end
        attempt:Destroy()
        library.Loaded = loaded
        self.Reflowing = false
        local refreshed, detail = pcall(self.Refresh, self)
        if not refreshed then self.Reflowing = false; library:_Error(detail) end
        error(result, 0)
    end
    return result
end

function Section:_add(factory, options)
    options = Util.Copy(options or {})
    options.Name = options.Name or options.Text or factory
    local constructor = self.Library.RegisteredWidgets[factory] or Widgets[factory]
    assert(constructor, "unknown Poncho widget: " .. tostring(factory))
    if constructor ~= Widgets[factory] then return self:_addCustom(constructor, options) end
    local owned, roots, indexed = {}, {}, {}
    local loaded = Util.Copy(self.Library.Loaded)
    for _, widget in ipairs(self.Library.Widgets) do indexed[widget] = true end
    for _, record in ipairs(self.Scope.Items) do owned[record.Item] = true end
    for _, column in ipairs(self.Columns) do
        for _, child in ipairs(column:GetChildren()) do roots[child] = true end
    end
    local ok, widget = xpcall(function()
        local result = constructor({Library = self.Library, Container = self.Columns[1], Section = self}, options)
        assert(type(result) == "table", "widget factory must return a handle")
        assert(typeof(result.Root) == "Instance" and result.Root:IsA("GuiObject"), "widget handle requires a GUI Root")
        assert(type(result.Refresh) == "function" and type(result.Destroy) == "function", "widget handle requires Refresh and Destroy methods")
        result.Section = self
        result.Column = options.Column and math.floor(Util.Clamp(Util.Finite(options.Column, 1), 1, self.RequestedColumns))
        result.Library = self.Library
        self.Scope:Give(result)
        self.Library:_RegisterWidget(result)
        self.Widgets[#self.Widgets + 1] = result
        self:Refresh(true)
        return result
    end, debug.traceback)
    if not ok then
        local rollbackRoots = {}
        for _, column in ipairs(self.Columns) do
            for _, child in ipairs(column:GetChildren()) do
                if not roots[child] then rollbackRoots[#rollbackRoots + 1] = child end
            end
        end
        for _, child in ipairs(rollbackRoots) do
            self.Library.Animation:CancelTree(child)
            self.Library.Theme:UnbindTree(child)
            self.Library.Layout:UnbindTree(child)
        end
        for _, record in ipairs(table.clone(self.Scope.Items)) do
            if not owned[record.Item] then self.Scope:Clean(record.Item) end
        end
        for _, item in ipairs(table.clone(self.Library.Widgets)) do
            if not indexed[item] then
                self.Library:_UnregisterWidget(item)
                Util.Remove(self.Widgets, item)
            end
        end
        for _, child in ipairs(rollbackRoots) do self.Library:_DisposeTree(child) end
        for _, column in ipairs(self.Columns) do
            for _, child in ipairs(column:GetChildren()) do
                if not roots[child] then self.Library:_DisposeTree(child) end
            end
        end
        self.Library.Loaded = loaded
        self.Reflowing = false
        local refreshed, detail = pcall(self.Refresh, self)
        if not refreshed then self.Reflowing = false; self.Library:_Error(detail) end
        error(widget, 0)
    end
    return widget
end

for _, name in ipairs({"Toggle", "Button", "Slider", "Dropdown", "ColorPicker", "Keybind", "Input", "Label"}) do
    Section[name] = function(self, options) return self:_add(name, options) end
end

function Section:Warning(options)
    options = Util.Copy(options or {}); options.Warning = true
    return self:_add("Label", options)
end

function Section:Widget(name, options) return self:_add(name, options) end

function Section:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Owner.Scope:Remove(self)
    Util.Remove(self.Owner.Sections, self)
    for _, widget in ipairs(table.clone(self.Widgets)) do self.Library:_UnregisterWidget(widget) end
    self.Scope:Destroy()
    table.clear(self.Widgets)
    self.Library:_DisposeTree(self.Root)
end

function SubTab:Select(instant)
    if self.Destroyed then return end
    self.Library:_ClosePopups()
    local changed = self.Tab.ActiveSubTab ~= self
    for _, sibling in ipairs(self.Tab.SubTabs) do
        if sibling ~= self then
            self.Library.Animation:Cancel(sibling.MotionPadding, "PaddingTop")
            sibling.MotionPadding.PaddingTop = UDim.new(0, 0)
        end
    end
    self.Tab.ActiveSubTab = self
    self.Tab:_LayoutContent()
    self.Window:Refresh(true, true)
    enter(self.Library, self.MotionPadding, "PaddingTop", UDim.new(0, 10), UDim.new(0, 0), instant or not changed)
end

function SubTab:Section(options) return Section.new(self, options, self.SectionRoot) end

function SubTab:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Tab.Scope:Remove(self)
    Util.Remove(self.Tab.SubTabs, self)
    self.Scope:Destroy()
    self.Library:_DisposeTree(self.Page)
    self.Library:_DisposeTree(self.Button)
    if self.Tab.ActiveSubTab == self then
        self.Tab.ActiveSubTab = self.Tab.SubTabs[1]
        if self.Tab.ActiveSubTab then self.Tab.ActiveSubTab:Select() else self.Tab:_LayoutContent(); self.Window:Refresh(true, true) end
    else
        self.Tab:_LayoutContent()
        self.Window:Refresh(true, true)
    end
end

function Tab:_LayoutContent()
    local sidebar = self.Window.EffectiveNavigation == "Sidebar"
    local showSubBar = not sidebar and not self.Window.Minimized and #self.SubTabs > 0
    self.SubBar.Visible = showSubBar
    local top = showSubBar and 36 or 0
    self.Content.Position = UDim2.fromOffset(0, top)
    self.Content.Size = UDim2.new(1, 0, 1, -top)
    self.SectionRoot.Visible = true
    for index, subtab in ipairs(self.SubTabs) do
        local active = subtab == self.ActiveSubTab
        subtab.Page.Visible = active
        self.Library.Theme:Bind(subtab.Button, active and "TextStrong" or "TextMuted", "TextColor3")
        self.Library.Theme:Bind(subtab.Button, "SurfaceHover", "BackgroundColor3")
        local padding = subtab.Button:FindFirstChildOfClass("UIPadding")
        subtab.Button.TextSize = 12
        if padding then padding.PaddingLeft = UDim.new(0, sidebar and 30 or 8) end
        if sidebar then
            subtab.Button.BackgroundTransparency = 1
            self.Library.Animation:Cancel(subtab.Border, "Transparency")
            subtab.Border.Transparency = 1
            subtab.Pill.Visible = active
            subtab.Pill.Position = UDim2.fromOffset(20, 2)
            subtab.Pill.Size = UDim2.fromOffset(self.Library.Layout:Measure(subtab.Name, subtab.Button.TextSize) + 20, 24)
            subtab.PillBorder.Transparency = active and 0.42 or 1
            local shown = self.Window.ActiveTab == self and not self.Window.Minimized
            if subtab.Button.Parent ~= self.Window.TabScroller then
                subtab.Button.Parent = self.Window.TabScroller
                subtab.Button.Visible = false
                subtab.SidebarShown = false
            end
            subtab.Button.LayoutOrder = self.Button.LayoutOrder + index
            subtab.Button.Text = subtab.Name
            subtab.Button.TextXAlignment = Enum.TextXAlignment.Left
            local target = UDim2.new(1, -14, 0, 28)
            if shown and not subtab.SidebarShown then
                subtab.SidebarShown = true
                subtab.Button.Visible = true
                subtab.Button.Size = UDim2.new(1, -14, 0, 0)
                subtab.Button.TextTransparency = 1
                self.Library.Animation:Tween(subtab.Button, 0.14, {Size = target, TextTransparency = 0})
            elseif shown then
                subtab.Button.Visible = true
            else
                subtab.SidebarShown = false
                subtab.Button.Visible = false
                subtab.Button.Size = target
                subtab.Button.TextTransparency = 0
            end
        else
            subtab.Pill.Visible = false
            subtab.Button.BackgroundTransparency = active and 0 or 1
            if subtab.Button.Parent ~= self.SubBar then subtab.Button.Parent = self.SubBar end
            subtab.SidebarShown = false
            subtab.Button.LayoutOrder = index
            subtab.Button.Visible = true
            subtab.Button.Text = subtab.Name
            subtab.Button.TextXAlignment = Enum.TextXAlignment.Center
            subtab.Button.TextTransparency = 0
            subtab.Button.Size = UDim2.fromOffset(self.Library.Layout:Measure(subtab.Name, 12) + 26, 28)
            subtab.Border.Transparency = active and 0.5 or 1
        end
    end
    self:_LayoutTree()
end

function Tab:_LayoutTree()
    if not self.Tree or not self.Stem then return end
    local sidebar = self.Window.EffectiveNavigation == "Sidebar"
    local visible = sidebar and self.Window.ActiveTab == self and not self.Window.Minimized and #self.SubTabs > 0
    self.Tree.Visible = visible
    self.Stem.Visible = false
    for _, subtab in ipairs(self.SubTabs) do if subtab.Connector then subtab.Connector.Visible = false end end
    if not visible then return end
    local scale = math.max(0.01, Util.Finite(self.Window.Scale.Scale, 1))
    local parent = self.Window.Sidebar
    local tabPosition = self.Button.AbsolutePosition
    local tabSize = self.Button.AbsoluteSize
    local stemX = (tabPosition.X - parent.AbsolutePosition.X) / scale + 12
    local startY = (tabPosition.Y - parent.AbsolutePosition.Y + tabSize.Y) / scale - 1
    local endY = startY
    for _, subtab in ipairs(self.SubTabs) do
        if subtab.Button.Visible then
            local position = subtab.Button.AbsolutePosition
            local size = subtab.Button.AbsoluteSize
            local centerY = (position.Y - parent.AbsolutePosition.Y + size.Y * 0.5) / scale
            endY = math.max(endY, centerY)
        end
    end
    local stemLeft = math.floor(stemX)
    local stemTop = math.floor(startY)
    self.Stem.Position = UDim2.fromOffset(stemLeft, stemTop)
    self.Stem.Size = UDim2.fromOffset(1, math.max(0, math.floor(endY) - stemTop))
    self.Stem.Visible = self.Stem.Size.Y.Offset > 0
    for _, subtab in ipairs(self.SubTabs) do
        local connector = subtab.Connector
        if connector and subtab.Button.Visible then
            local position = subtab.Button.AbsolutePosition
            local size = subtab.Button.AbsoluteSize
            local targetX = (position.X - parent.AbsolutePosition.X) / scale + subtab.Pill.Position.X.Offset
            local centerY = (position.Y - parent.AbsolutePosition.Y + size.Y * 0.5) / scale
            local branchRight = math.floor(targetX)
            connector.Position = UDim2.fromOffset(stemLeft, math.floor(centerY))
            connector.Size = UDim2.fromOffset(math.max(0, branchRight - stemLeft), 1)
            connector.Visible = connector.Size.X.Offset > 0
        end
    end
end

function Tab:Select(instant)
    if self.Destroyed then return end
    self.Library:_ClosePopups()
    local changed = self.Window.ActiveTab ~= self
    self.Window.ActiveTab = self
    for _, sibling in ipairs(self.Window.Tabs) do
        local active = sibling == self
        sibling.Page.Visible = active
        self.Library.Theme:Bind(sibling.Button, active and "Accent" or "TextMuted", "TextColor3")
        sibling.Button.BackgroundTransparency = 1
        sibling.Border.Transparency = 1
    end
    self.Window:Refresh(nil, true)
    self.Window:_MoveIndicator(instant == true)
    enter(self.Library, self.Page, "Position", UDim2.fromOffset(0, 12), UDim2.fromOffset(0, 0), instant or not changed)
end

function Tab:Section(options)
    return Section.new(self, options, self.SectionRoot)
end

function Tab:SubTab(options)
    options = options or {}
    local library = self.Library
    local scope = Ownership.new()
    local button, border = library.Layout:Button(self.SubBar, options.Name or "Subtab", scope, {Transparent = true, TextSize = 12})
    button.Size = UDim2.fromOffset(library.Layout:Measure(options.Name or "Subtab", 12) + 26, 28)
    button.ZIndex = 2
    local pill = Util.Create("Frame", {Name = "SelectionPill", BackgroundColor3 = library.Theme:Get("SurfaceHover"), BackgroundTransparency = 0.28, Position = UDim2.fromOffset(20, 2), Size = UDim2.fromOffset(0, 24), Visible = false, ZIndex = 1}, button)
    library.Theme:Bind(pill, "SurfaceHover", "BackgroundColor3")
    library.Layout:Round(pill, 8)
    local pillBorder = library.Layout:Stroke(pill, "TextStrong", 0.5)
    local connector = Util.Create("Frame", {Name = "Branch", BackgroundColor3 = library.Theme:Get("TextMuted"), BackgroundTransparency = 0.45, Size = UDim2.fromOffset(0, 1), Visible = false, ZIndex = 0}, self.Tree)
    library.Theme:Bind(connector, "TextMuted", "BackgroundColor3")
    scope:Give(function() if connector then library:_DisposeTree(connector) end end)
    local page = sectionRoot(self.Content, "Subpage", 100 + #self.SubTabs)
    local motionPadding = Util.Create("UIPadding", {Name = "PageTransition", PaddingTop = UDim.new(0, 0)}, page)
    local subtab = setmetatable({Library = library, Tab = self, Window = self.Window, Owner = self, Scope = scope, Button = button, Border = border, Pill = pill, PillBorder = pillBorder, Connector = connector, Page = page, MotionPadding = motionPadding, SectionRoot = page, Sections = {}, Name = options.Name or "Subtab", Destroyed = false}, SubTab)
    self.Scope:Give(subtab)
    self.SubTabs[#self.SubTabs + 1] = subtab
    scope:Give(button.Activated:Connect(function() subtab:Select() end))
    scope:Give(button:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() self:_LayoutTree() end))
    if not self.ActiveSubTab or (self.Window.SavedTab == self.Name and self.Window.SavedSubTab == subtab.Name) then subtab:Select(true) else page.Visible = false end
    self.Window:Refresh(true, true)
    return subtab
end

function Tab:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Library.Popup:CloseOwner(self)
    self.Window.Scope:Remove(self)
    Util.Remove(self.Window.Tabs, self)
    self.Scope:Destroy()
    self.Library:_DisposeTree(self.Page)
    self.Library:_DisposeTree(self.Button)
    if self.Window.ActiveTab == self then
        self.Window.ActiveTab = self.Window.Tabs[1]
        if self.Window.ActiveTab then self.Window.ActiveTab:Select(true) end
    end
end

function Window.new(library, options)
    local scope = Ownership.new(nil, function(detail) library:_Error(detail) end)
    local ok, window = xpcall(function() return Window._construct(library, options, scope) end, debug.traceback)
    if not ok then scope:Destroy(); error(window, 0) end
    return window
end

function Window._construct(library, options, scope)
    local closeBehavior = options.CloseBehavior
    if closeBehavior ~= "Hide" and closeBehavior ~= "Destroy" and closeBehavior ~= "Unload" then closeBehavior = "Unload" end
    local self = setmetatable({Library = library, Owner = library, Scope = scope, Tabs = {}, ActiveTab = nil, Visible = false, Minimized = false, Expanded = false, Destroyed = false, Closing = false, ClosePending = false, ConfirmClose = options.ConfirmClose ~= false, CloseBehavior = closeBehavior, OnClose = options.OnClose, Transition = 0, PersistenceKey = options.Id or options.Name or options.Title or "Window", MinimumSize = options.MinimumSize or Vector2.new(320, 240), BackgroundTransparency = Util.Clamp(Util.Finite(options.BackgroundTransparency, Util.Finite(library.Style.BackgroundTransparency, 0)), 0, 1), BackgroundTransparencyExplicit = options.BackgroundTransparency ~= nil}, Window)
    self.AutoPosition = options.Position == nil and not (library.LoadedWindows and library.LoadedWindows[self.PersistenceKey])
    self.AvoidGui = options.AvoidGui
    self.AvoidPadding = Util.Clamp(Util.Finite(options.AvoidPadding, 12), 0, 64)
    scope:Give(function() if self.Root then library:_DisposeTree(self.Root) end end)
    self.Navigation = options.Navigation == "Sidebar" and "Sidebar" or "Tabs"
    self.SidebarWidth = Util.Clamp(Util.Finite(options.SidebarWidth, 172), 140, 220)
    local viewport = library.Layer.AbsoluteSize
    local size = options.Size or UDim2.fromOffset(440, 660)
    self.NormalSize = Vector2.new(size.X.Offset + size.X.Scale * viewport.X, size.Y.Offset + size.Y.Scale * viewport.Y)
    self.LogicalSize = self.NormalSize
    local position = options.Position or UDim2.fromScale(0.5, 0.5)
    local topLeft = Vector2.new(position.X.Scale * viewport.X + position.X.Offset - self.NormalSize.X / 2, position.Y.Scale * viewport.Y + position.Y.Offset - self.NormalSize.Y / 2)
    self.Root = Util.Create("Frame", {Name = options.Name or "Window", BackgroundColor3 = library.Theme:Get("Black"), BackgroundTransparency = 1, Position = UDim2.fromOffset(topLeft.X, topLeft.Y), Size = UDim2.fromOffset(self.NormalSize.X, self.NormalSize.Y), Visible = false, Active = true, ClipsDescendants = true}, library.WindowLayer)
    library.Theme:Bind(self.Root, "Black", "BackgroundColor3")
    library.Layout:Round(self.Root, 12)
    self.Outline = library.Layout:Stroke(self.Root, "StrokeStrong", 0.02)
    self.Presentation = Util.Create("Frame", {Name = "Presentation", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ClipsDescendants = true}, self.Root)
    self.Backdrop = Util.Create("Frame", {Name = "Backdrop", BackgroundColor3 = library.Theme:Get("Black"), BackgroundTransparency = math.min(1, self.BackgroundTransparency + 0.08), Size = UDim2.fromScale(1, 1)}, self.Presentation)
    library.Theme:Bind(self.Backdrop, "Black", "BackgroundColor3")
    self.Surface = Util.Create("Frame", {Name = "Surface", BackgroundColor3 = library.Theme:Get("Window"), BackgroundTransparency = self.BackgroundTransparency, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2)}, self.Presentation)
    library.Theme:Bind(self.Surface, "Window", "BackgroundColor3")
    self.Scale = Util.Create("UIScale", {Scale = library.Style.Scale}, self.Root)
    self.Titlebar = Util.Create("Frame", {Name = "Titlebar", Active = true, BackgroundColor3 = library.Theme:Get("SurfaceRaised"), BackgroundTransparency = self.BackgroundTransparency, Size = UDim2.new(1, 0, 0, 40), ZIndex = 3}, self.Surface)
    library.Theme:Bind(self.Titlebar, "SurfaceRaised", "BackgroundColor3")
    library.Layout:Round(self.Titlebar, 12)
    self.TitlebarBottom = Util.Create("Frame", {Name = "TitlebarBottom", BackgroundColor3 = library.Theme:Get("SurfaceRaised"), BackgroundTransparency = self.BackgroundTransparency, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 20)}, self.Titlebar)
    library.Theme:Bind(self.TitlebarBottom, "SurfaceRaised", "BackgroundColor3")
    local showExpand = options.ShowExpand == true or options.Maximize == true or options.Expand == true
    local controlWidth = showExpand and 72 or 48
    self.ControlWidth = controlWidth
    self.Title = library.Layout:Text(self.Titlebar, options.Title or "Poncho", {Weight = Enum.FontWeight.SemiBold, Size = 14, Role = "TextStrong", ZIndex = 2})
    self.RestoreHandle = Util.Create("TextButton", {Name = "RestoreHandle", BackgroundColor3 = library.Theme:Get("SurfaceRaised"), BackgroundTransparency = 0.08, Position = self.Root.Position, Size = UDim2.fromOffset(math.min(180, math.max(88, library.Layout:Measure("Restore " .. tostring(options.Title or "Poncho"), 12) + 24)), 28), Text = "Restore " .. tostring(options.Title or "Poncho"), TextSize = 12, TextColor3 = library.Theme:Get("TextStrong"), TextTruncate = Enum.TextTruncate.AtEnd, Visible = false, ZIndex = 50}, library.WindowLayer)
    library.Theme:Bind(self.RestoreHandle, "SurfaceRaised", "BackgroundColor3")
    library.Theme:Bind(self.RestoreHandle, "TextStrong", "TextColor3")
    library.Layout:Round(self.RestoreHandle, 8)
    library.Layout:Stroke(self.RestoreHandle, "StrokeStrong", 0.2)
    scope:Give(function() if self.RestoreHandle then library:_DisposeTree(self.RestoreHandle) end end)
    scope:Give(self.RestoreHandle.Activated:Connect(function()
        if canInteract(library, self.RestoreHandle) then self:RestoreMinimized() end
    end))
    self.Title.Position = UDim2.fromOffset(16, 0); self.Title.Size = UDim2.new(1, -controlWidth - 64, 1, 0)
    self.Controls = Util.Create("Frame", {Name = "WindowControls", BackgroundTransparency = 1, Position = UDim2.new(1, -controlWidth - 16, 0, 8), Size = UDim2.fromOffset(controlWidth, 24), ZIndex = 3}, self.Titlebar)
    Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder}, self.Controls)
    local function dot(name, color, callback)
        local button = Util.Create("TextButton", {Name = name, BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 24), Text = "", Selectable = true}, self.Controls)
        button.LayoutOrder = options.WindowControls == "TrafficLights" and (name == "Close" and 1 or name == "Minimize" and 2 or 3) or (name == "Minimize" and 1 or name == "Expand" and 2 or 3)
        if options.WindowControls == "TrafficLights" then
            local mark = Util.Create("Frame", {BackgroundColor3 = color, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(12, 12)}, button)
            Util.Create("UICorner", {CornerRadius = UDim.new(1, 0)}, mark)
        else
            button.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
            button.Text = name == "Close" and "×" or name == "Minimize" and "−" or "+"
            button.TextSize = 17
            library.Theme:Bind(button, "TextMuted", "TextColor3")
        end
        scope:Give(button.Activated:Connect(function()
            if canInteract(library, button) then callback() end
        end))
        return button
    end
    self.SearchButton = Util.Create("TextButton", {Name = "CommandPalette", BackgroundTransparency = 1, Position = UDim2.new(1, -controlWidth - 48, 0, 8), Size = UDim2.fromOffset(24, 24), Text = "", Selectable = true, ZIndex = 3}, self.Titlebar)
    self.SearchGlyph = Util.Create("Frame", {Name = "SearchGlyph", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 4}, self.SearchButton)
    self.SearchField = Util.Create("Frame", {Name = "InlineSearch", BackgroundColor3 = library.Theme:Get("Window"), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -controlWidth - 56, 0, 20), Size = UDim2.fromOffset(0, 28), ClipsDescendants = true, Visible = false, ZIndex = 4}, self.Titlebar)
    library.Theme:Bind(self.SearchField, "Window", "BackgroundColor3")
    library.Layout:Round(self.SearchField)
    local lens = Util.Create("Frame", {Name = "Lens", BackgroundTransparency = 1, Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(10, 10), ZIndex = 4}, self.SearchGlyph)
    library.Layout:Round(lens, 8)
    library.Layout:Stroke(lens, "TextMuted", 0)
    local handle = Util.Create("Frame", {Name = "Handle", BackgroundColor3 = library.Theme:Get("TextMuted"), Position = UDim2.fromOffset(11, 11), Rotation = -45, Size = UDim2.fromOffset(2, 6), ZIndex = 4}, self.SearchGlyph)
    library.Theme:Bind(handle, "TextMuted", "BackgroundColor3")
    scope:Give(self.SearchButton.Activated:Connect(function()
        if canInteract(library, self.SearchButton) then self:OpenSearch() end
    end))
    self.CloseButton = dot("Close", Color3.fromRGB(255, 95, 99), function() self:RequestClose() end)
    self.MinimizeButton = dot("Minimize", Color3.fromRGB(255, 205, 86), function() self:SetMinimized(not self.Minimized) end)
    if showExpand then self.ExpandButton = dot("Expand", Color3.fromRGB(100, 210, 140), function() self:SetExpanded(not self.Expanded) end) end
    self.Tabbar = Util.Create("Frame", {Name = "Navigation", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 38), ZIndex = 2}, self.Surface)
    self.TabScroller = Util.Create("ScrollingFrame", {Name = "TabScroller", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -4), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 0}, self.Tabbar)
    self.TabLayout = Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, self.TabScroller)
    self.Sidebar = Util.Create("Frame", {Name = "Sidebar", BackgroundColor3 = library.Theme:Get("Surface"), BackgroundTransparency = self.BackgroundTransparency, Position = UDim2.fromOffset(12, 52), Size = UDim2.new(0, self.SidebarWidth, 1, -86), Visible = false, ClipsDescendants = true}, self.Surface)
    library.Theme:Bind(self.Sidebar, "Surface", "BackgroundColor3")
    library.Layout:Round(self.Sidebar, 8)
    library.Layout:Stroke(self.Sidebar, "Stroke", 0.7)
    self.SidebarLabel = library.Layout:Text(self.Sidebar, "WORKSPACE", {Role = "TextMuted", Size = 10, Name = "NavigationLabel"})
    self.SidebarLabel.Position = UDim2.fromOffset(12, 8)
    self.SidebarLabel.Size = UDim2.new(1, -24, 0, 20)
    self.Indicator = Util.Create("Frame", {Name = "ActiveTabIndicator", BackgroundColor3 = library.Theme:Get("SurfaceHover"), BackgroundTransparency = 0.12, Position = UDim2.fromOffset(8, 35), Size = UDim2.fromOffset(0, 2), ZIndex = 0}, self.Tabbar)
    library.Theme:Bind(self.Indicator, "SurfaceHover", "BackgroundColor3")
    library.Layout:Round(self.Indicator, 10)
    local glow = Util.Create("UIStroke", {Name = "Glow", Color = library.Theme:Get("TextStrong"), Thickness = 1, Transparency = 0.45}, self.Indicator)
    library.Theme:Bind(glow, "TextStrong", "Color")
    self.Body = Util.Create("Frame", {Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 94), Size = UDim2.new(1, -24, 1, -124), ClipsDescendants = true}, self.Surface)
    self.Footer = library.Layout:Text(self.Surface, library.Input:Label(library.ToggleKey) .. "  toggle   •   Ctrl+P  search", {Name = "WindowHint", Role = "TextMuted", Size = 12})
    self.Footer.Position = UDim2.new(0, 14, 1, -24)
    self.Footer.Size = UDim2.new(1, -54, 0, 16)
    self.ResizeHandle = Util.Create("TextButton", {Name = "ResizeHandle", Text = "", BackgroundTransparency = 1, Position = UDim2.new(1, -26, 1, -26), Size = UDim2.fromOffset(24, 24), ZIndex = 4}, self.Surface)
    local grip = Util.Create("Frame", {Name = "TriangleGrip", BackgroundTransparency = 1, Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(6, 6)}, self.ResizeHandle)
    for row = 1, 10 do
        local line = Util.Create("Frame", {BackgroundColor3 = library.Theme:Get("TextMuted"), BackgroundTransparency = 0.15, Position = UDim2.fromOffset(10 - row, row - 1), Size = UDim2.fromOffset(row, 1)}, grip)
        library.Theme:Bind(line, "TextMuted", "BackgroundColor3")
    end
    scope:Give(self.Titlebar.InputBegan:Connect(function(input)
        if pressing(input) and canInteract(library, self.Titlebar, input.Position) and not Util.Contains(self.Controls, input.Position) and not Util.Contains(self.SearchButton, input.Position) and not Util.Contains(self.SearchField, input.Position) then self:BeginDrag(input) end
    end))
    scope:Give(self.ResizeHandle.InputBegan:Connect(function(input)
        if pressing(input) and canInteract(library, self.ResizeHandle, input.Position) and not self.Minimized then self:BeginResize(input) end
    end))
    scope:Give(self.Root.InputBegan:Connect(function(input)
        if pressing(input) and canInteract(library, self.Root, input.Position) then self:Focus() end
    end))
    scope:Give(self.TabScroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function() self:_MoveIndicator(true) end))
    scope:Give(library.Theme.Changed:Connect(function()
        for _, tab in ipairs(self.Tabs) do
            library.Theme:Bind(tab.Button, tab == self.ActiveTab and "Accent" or "TextMuted", "TextColor3")
        end
    end))
    scope:Give(library.StyleChanged:Connect(function(style)
        if not self.BackgroundTransparencyExplicit then self:SetBackgroundTransparency(style.BackgroundTransparency) end
    end))
    if options.ToggleKey then scope:Give(library.Input:Bind(options.ToggleKey, function()
        if self.Minimized then self:RestoreMinimized() else self:SetVisible(not self.Visible) end
    end)) end
    self:Restore(library.LoadedWindows[self.PersistenceKey])
    self:Refresh()
    self:_AvoidOverlap()
    if options.Visible == true or (options.Visible == nil and library.Visible ~= false) then self:SetVisible(true, true) end
    return self
end

function Window:_MoveIndicator(instant)
    if not self.ActiveTab or self.Destroyed or self.Minimized then
        self.Indicator.Visible = false
        return
    end
    local sidebar = self.EffectiveNavigation == "Sidebar"
    local parent = sidebar and self.Sidebar or self.Tabbar
    if self.Indicator.Parent ~= parent then
        self.Indicator.Parent = parent
        self.IndicatorGoal = nil
    end
    self.Indicator.Visible = true
    local button = self.ActiveTab.Button
    local scale = math.max(0.01, Util.Finite(self.Scale.Scale, 1))
    local goals
    if sidebar then
        local y = (button.AbsolutePosition.Y - parent.AbsolutePosition.Y) / scale + 1
        local x = (button.AbsolutePosition.X - parent.AbsolutePosition.X) / scale + 2
        local width = math.min(math.max(24, button.AbsoluteSize.X / scale - 4), self.Library.Layout:Measure(self.ActiveTab.Name, button.TextSize) + 28)
        local height = math.max(24, button.AbsoluteSize.Y / scale - 4)
        goals = {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height)}
    else
        local x = (button.AbsolutePosition.X - parent.AbsolutePosition.X) / scale - 2
        local y = (button.AbsolutePosition.Y - parent.AbsolutePosition.Y) / scale - 2
        goals = {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(button.AbsoluteSize.X / scale + 4, button.AbsoluteSize.Y / scale + 4)}
    end
    if self.IndicatorGoal and self.IndicatorGoal.Position == goals.Position and self.IndicatorGoal.Size == goals.Size then return end
    self.IndicatorGoal = goals
    if instant then
        self.Library.Animation:Cancel(self.Indicator)
        self.Indicator.Position = goals.Position
        self.Indicator.Size = goals.Size
    else self.Library.Animation:Tween(self.Indicator, 0.18, goals, Enum.EasingStyle.Quint) end
end

function Window:Tab(options)
    options = options or {}
    local library = self.Library
    local scope = Ownership.new()
    local button, border = library.Layout:Button(self.TabScroller, options.Name or "Tab", scope, {Transparent = true, TextSize = 13})
    button.LayoutOrder = (#self.Tabs + 1) * 1000
    button.Size = UDim2.fromOffset(math.max(60, library.Layout:Measure(options.Name or "Tab", 13) + 28), 30)
    local tree = Util.Create("Frame", {Name = "TreeConnector", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 0}, self.Sidebar)
    local stem = Util.Create("Frame", {Name = "Stem", BackgroundColor3 = library.Theme:Get("TextMuted"), BackgroundTransparency = 0.45, Size = UDim2.fromOffset(1, 0), Visible = false, ZIndex = 0}, tree)
    library.Theme:Bind(stem, "TextMuted", "BackgroundColor3")
    scope:Give(function() if tree then library:_DisposeTree(tree) end end)
    local page = Util.Create("Frame", {Name = "Page_" .. tostring(#self.Tabs + 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false}, self.Body)
    local subbar = Util.Create("Frame", {Name = "SubTabBar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Visible = false, ZIndex = 2}, page)
    Util.Create("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, subbar)
    local content = scroll(library, page, "ContentRoot")
    local tab = setmetatable({Window = self, Owner = self, Library = library, Scope = scope, Name = options.Name or "Tab", Button = button, Border = border, Tree = tree, Stem = stem, Page = page, SubBar = subbar, Content = content, SectionRoot = sectionRoot(content, "SectionRoot", 0), Sections = {}, SubTabs = {}, Destroyed = false}, Tab)
    self.Scope:Give(tab); self.Tabs[#self.Tabs + 1] = tab
    scope:Give(button.Activated:Connect(function() tab:Select() end))
    scope:Give(button:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
        if self.ActiveTab == tab then
            self:_MoveIndicator(true)
            tab:_LayoutTree()
        end
    end))
    if not self.ActiveTab or self.SavedTab == tab.Name then tab:Select(true) end
    return tab
end

function Window:SetBackgroundTransparency(value)
    local transparency = Util.Clamp(Util.Finite(value, self.BackgroundTransparency or 0), 0, 1)
    self.BackgroundTransparency = transparency
    if self.Backdrop then self.Backdrop.BackgroundTransparency = math.min(1, transparency + 0.08) end
    if self.Surface then self.Surface.BackgroundTransparency = transparency end
    if self.Titlebar then self.Titlebar.BackgroundTransparency = transparency end
    if self.TitlebarBottom then self.TitlebarBottom.BackgroundTransparency = transparency end
    if self.Sidebar then self.Sidebar.BackgroundTransparency = transparency end
    return transparency
end

function Window:_AvoidRects()
    local rects = {}
    local roots = self.AvoidGui
    if typeof(roots) == "Instance" then
        local rect = guiRect(roots)
        if rect then rects[#rects + 1] = rect end
    elseif type(roots) == "table" then
        for _, root in pairs(roots) do
            local rect = guiRect(root)
            if rect then rects[#rects + 1] = rect end
        end
    end
    if type(getgenv) == "function" then
        local ok, shared = pcall(getgenv)
        local registry = ok and type(shared) == "table" and shared.__PONCHO_WINDOW_RECTS
        if type(registry) == "table" then
            for _, record in pairs(registry) do
                if not (type(record) == "table" and record.Root == self.Root) then
                    local rect = recordRect(record)
                    if rect then rects[#rects + 1] = rect end
                end
            end
        end
    end
    return rects
end

function Window:_AvoidOverlap()
    if self.Destroyed or not self.AutoPosition or self.UserPlaced then return false end
    self.AutoPosition = false
    local current = guiRect(self.Root, true)
    if not current then return false end
    local rects = self:_AvoidRects()
    local colliding = {}
    for _, rect in ipairs(rects) do
        if overlaps(current, rect) then colliding[#colliding + 1] = rect end
    end
    if #colliding == 0 then return false end
    local parent = self.Root.Parent
    local parentPosition = parent and parent.AbsolutePosition or Vector2.new()
    local viewport = self.Library.Layer.AbsoluteSize
    local padding = self.AvoidPadding
    local function place(x, y)
        x = Util.Clamp(x, parentPosition.X + 8, parentPosition.X + math.max(8, viewport.X - current.Width - 8))
        y = Util.Clamp(y, parentPosition.Y + 8, parentPosition.Y + math.max(8, viewport.Y - current.Height - 8))
        local offsetX = math.floor(x - parentPosition.X)
        local offsetY = math.floor(y - parentPosition.Y)
        local candidate = {X = parentPosition.X + offsetX, Y = parentPosition.Y + offsetY, Width = current.Width, Height = current.Height}
        for _, rect in ipairs(rects) do if overlaps(candidate, rect) then return false end end
        self.Root.Position = UDim2.fromOffset(offsetX, offsetY)
        return true
    end
    for _, rect in ipairs(colliding) do
        if place(rect.X + rect.Width + padding, current.Y) or place(rect.X - current.Width - padding, current.Y) or place(current.X, rect.Y + rect.Height + padding) or place(current.X, rect.Y - current.Height - padding) then return true end
    end
    return false
end

function Window:Fit()
    if self.Destroyed then return end
    local viewport = self.Library.Layer.AbsoluteSize
    local effective = math.min(self.Library.Style.Scale, math.max(0.1, (viewport.X - 16) / self.MinimumSize.X), math.max(0.1, (viewport.Y - 16) / self.MinimumSize.Y))
    self.Scale.Scale = effective
    local maximum = Vector2.new(math.max(self.MinimumSize.X, (viewport.X - 16) / effective), math.max(self.MinimumSize.Y, (viewport.Y - 16) / effective))
    local height = Util.Clamp(self.LogicalSize.Y, self.MinimumSize.Y, maximum.Y)
    local width = Util.Clamp(self.LogicalSize.X, self.MinimumSize.X, maximum.X)
    self.Root.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
    self.LogicalSize = Vector2.new(width, height)
    self.Root.Position = UDim2.fromOffset(math.floor(Util.Clamp(self.Root.Position.X.Offset, 8, math.max(8, viewport.X - width * effective - 8))), math.floor(Util.Clamp(self.Root.Position.Y.Offset, 8, math.max(8, viewport.Y - height * effective - 8))))
end

function Window:SetNavigation(mode)
    if mode ~= "Tabs" and mode ~= "Sidebar" then return false, "navigation must be Tabs or Sidebar" end
    if self.Destroyed then return false, "window is destroyed" end
    self.Navigation = mode
    self.Library:_ClosePopups()
    self:Refresh()
    self.Library:_QueueSave()
    return true
end

function Window:_LayoutNavigation()
    local sidebar = self.Navigation == "Sidebar" and self.LogicalSize.X >= self.SidebarWidth + 340
    self.EffectiveNavigation = sidebar and "Sidebar" or "Tabs"
    self.Sidebar.Visible = sidebar and not self.Minimized
    self.Tabbar.Visible = not sidebar and not self.Minimized
    if sidebar then
        self.TabScroller.Parent = self.Sidebar
        self.TabScroller.Position = UDim2.fromOffset(8, 32)
        self.TabScroller.Size = UDim2.new(1, -16, 1, -42)
        self.TabScroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
        self.TabScroller.ScrollingDirection = Enum.ScrollingDirection.Y
        self.TabLayout.FillDirection = Enum.FillDirection.Vertical
        self.TabLayout.Padding = UDim.new(0, 5)
        self.BodyOrigin = UDim2.fromOffset(self.SidebarWidth + 24, 56)
        self.Body.Size = UDim2.new(1, -self.SidebarWidth - 36, 1, -86)
    else
        self.TabScroller.Parent = self.Tabbar
        self.TabScroller.Position = UDim2.fromOffset(0, 0)
        self.TabScroller.Size = UDim2.new(1, 0, 1, -4)
        self.TabScroller.AutomaticCanvasSize = Enum.AutomaticSize.X
        self.TabScroller.ScrollingDirection = Enum.ScrollingDirection.X
        self.TabLayout.FillDirection = Enum.FillDirection.Horizontal
        self.TabLayout.Padding = UDim.new(0, 6)
        self.BodyOrigin = UDim2.fromOffset(12, 94)
        self.Body.Size = UDim2.new(1, -24, 1, -124)
    end
    self.Body.Position = self.BodyOrigin
    for index, tab in ipairs(self.Tabs) do
        tab.Button.LayoutOrder = index * 1000
        tab.Button.Text = tab.Name
        tab.Button.TextSize = sidebar and 12 or 13
        tab.Button.TextXAlignment = sidebar and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
        tab.Button.Size = sidebar and UDim2.new(1, -2, 0, 34) or UDim2.fromOffset(math.max(60, self.Library.Layout:Measure(tab.Name, 13) + 28), 30)
        tab:_LayoutContent()
    end
end

function Window:Refresh(instant, skipIndicator)
    self:Fit()
    if self.SearchOpen then self:_LayoutSearch(instant == true or self.Resizing) end
    self:_LayoutNavigation()
    for _, tab in ipairs(self.Tabs) do
        for _, section in ipairs(tab.Sections) do section:Refresh() end
        for _, subtab in ipairs(tab.SubTabs) do for _, section in ipairs(subtab.Sections) do section:Refresh() end end
    end
    if not skipIndicator then self:_MoveIndicator(instant ~= false) end
end

function Window:_CancelDragMotion()
    self.DragGeneration = (self.DragGeneration or 0) + 1
    self.Dragging = false
    self.DragTarget = nil
    self.DragMotion = nil
    self.Scope:Clean("drag-motion")
end

function Window:BeginDrag(input)
    if self.Destroyed or self.Minimized then return end
    self.UserPlaced = true
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag(self)
    self.Library.Animation:Cancel(self.Root, "Position")
    self:Focus(); self.Library:_ClosePopups()
    local start = pointer(input)
    local origin = UDim2.fromOffset(Util.Finite(self.Root.Position.X.Offset, 0), Util.Finite(self.Root.Position.Y.Offset, 0))
    local generation = self.DragGeneration
    local token = self.Library.Input:Drag(self, input, function(point)
        if self.DragGeneration ~= generation then return end
        local current = Vector2.new(Util.Finite(point and point.X, start.X), Util.Finite(point and point.Y, start.Y))
        local delta = current - start
        local viewport = self.Library.Layer.AbsoluteSize
        self.DragTarget = UDim2.fromOffset(Util.Clamp(origin.X.Offset + delta.X, 8, math.max(8, Util.Finite(viewport.X, 0) - self.Root.AbsoluteSize.X - 8)), Util.Clamp(origin.Y.Offset + delta.Y, 8, math.max(8, Util.Finite(viewport.Y, 0) - self.Root.AbsoluteSize.Y - 8)))
    end, function(_, _, cancelled)
        if self.DragGeneration ~= generation then return end
        self.Dragging = false
        if not cancelled then self.Library:_QueueSave() end
    end)
    if not token.Drag.Active then return end
    self.Dragging = true
    self.DragTarget = origin
    local motion
    motion = self.Library.Runtime:Every(function(delta)
        if self.Destroyed or self.DragGeneration ~= generation or self.DragMotion ~= motion then
            motion:Disconnect()
            return
        end
        local target = self.DragTarget
        if not target then
            motion:Disconnect()
            return
        end
        self.Root.Position = self.Root.Position:Lerp(target, math.min(1, 32 * Util.Clamp(Util.Finite(delta, 0), 0, 1)))
        if not self.Dragging and (Vector2.new(self.Root.Position.X.Offset, self.Root.Position.Y.Offset) - Vector2.new(target.X.Offset, target.Y.Offset)).Magnitude < 0.5 then
            self.Root.Position = target
            self.DragMotion = nil
            self.Scope:Clean("drag-motion")
        end
    end)
    self.DragMotion = motion
    self.Scope:Give(motion, "drag-motion")
end

function Window:BeginResize(input)
    if self.Destroyed or self.Minimized then return end
    self.UserPlaced = true
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag()
    self.Library.Animation:Cancel(self.Root)
    self:Focus(); self.Library:_ClosePopups()
    self.Resizing = true
    self.ResizeStart = {Pointer = pointer(input), Size = Vector2.new(self.Root.Size.X.Offset, self.Root.Size.Y.Offset), Position = self.Root.Position, Scale = math.max(0.01, Util.Finite(self.Scale.Scale, 1))}
    self.Library.Input:Drag(self, input, function(point) self:ResizeTo(Vector2.new(Util.Finite(point and point.X, 0), Util.Finite(point and point.Y, 0))) end, function(_, _, cancelled)
        self.Resizing = false
        if not cancelled then self.Library:_QueueSave() end
    end)
end

function Window:ResizeTo(position)
    if not self.ResizeStart then return end
    local state = self.ResizeStart
    position = Vector2.new(Util.Finite(position and position.X, state.Pointer.X), Util.Finite(position and position.Y, state.Pointer.Y))
    local delta = (position - state.Pointer) / math.max(0.01, Util.Finite(state.Scale, 1))
    local viewport = self.Library.Layer.AbsoluteSize
    local maximum = Vector2.new(math.max(self.MinimumSize.X, (viewport.X - state.Position.X.Offset - 8) / state.Scale), math.max(self.MinimumSize.Y, (viewport.Y - state.Position.Y.Offset - 8) / state.Scale))
    self.LogicalSize = Vector2.new(Util.Clamp(state.Size.X + delta.X, self.MinimumSize.X, maximum.X), Util.Clamp(state.Size.Y + delta.Y, self.MinimumSize.Y, maximum.Y))
    self.Root.Position = state.Position
    self:Refresh()
    self.NormalSize = self.LogicalSize
    self.Expanded = false
end

function Window:_ApplyClose()
    if self.Destroyed or self.ApplyingClose then return false end
    self.ApplyingClose = true
    self.ClosePending = false
    self.CloseConfirmation = nil
    self.Library.Popup:CloseOwner(self)
    if type(self.OnClose) == "function" then
        local ok, detail = xpcall(function() self.OnClose(self, self.CloseBehavior) end, debug.traceback)
        if not ok then self.Library:_Error(detail) end
    end
    if self.CloseBehavior == "Hide" then
        self:SetVisible(false)
    elseif self.CloseBehavior == "Destroy" then
        self:Destroy()
    else
        self.Library:Unload()
    end
    self.ApplyingClose = false
    return true
end

function Window:RequestClose(force)
    if self.Destroyed then return false end
    if force == true then return self:_ApplyClose() end
    if self.ClosePending then return self.CloseConfirmation end
    if self.ConfirmClose and force ~= true then
        self.ClosePending = true
        local title, text, confirmText, warning
        if self.CloseBehavior == "Hide" then
            title = "Hide " .. tostring(self.Title.Text) .. "?"
            text = "This will hide the window. You can reopen it later."
            confirmText = "Hide window"
            warning = false
        elseif self.CloseBehavior == "Destroy" then
            title = "Destroy " .. tostring(self.Title.Text) .. "?"
            text = "This will destroy the window and release its controls."
            confirmText = "Destroy window"
            warning = true
        else
            title = "Close " .. tostring(self.Title.Text) .. "?"
            text = "This will unload the interface and run its teardown handlers."
            confirmText = "Close script"
            warning = true
        end
        local record = self.Library:Confirm({Owner = self, Title = title, Text = text, ConfirmText = confirmText, CancelText = "Keep open", Warning = warning, Destructive = warning, OnConfirm = function() self:_ApplyClose() end, OnCancel = function()
            self.ClosePending = false
            self.CloseConfirmation = nil
        end})
        self.CloseConfirmation = record
        if not record then self.ClosePending = false end
        return record
    end
    return self:_ApplyClose()
end

function Window:OpenSearch()
    if self.Destroyed then return nil end
    if not self.Library.Visible then self.Library:SetVisible(true) end
    if not self.Visible then self:SetVisible(true, true) end
    self:_SetSearchVisible(true)
    local record = self.Library:OpenCommandPalette({Anchor = self.SearchButton, Icon = self.SearchGlyph, Owner = self, InputParent = self.SearchField, Width = self.SearchWidth, OnClosing = function() self:_SetSearchVisible(false) end})
    if not record then self:_SetSearchVisible(false) end
    return record
end

function Window:_LayoutSearch(instant)
    if not self.SearchField then return end
    local width = self.SearchOpen and math.max(80, math.min(320, self.LogicalSize.X - self.ControlWidth - 160)) or 0
    self.SearchWidth = width
    local target = UDim2.fromOffset(width, 28)
    local titleWidth = self.SearchOpen and math.max(48, self.LogicalSize.X - self.ControlWidth - 56 - width - 28) or nil
    self.Title.Size = titleWidth and UDim2.new(0, titleWidth, 1, 0) or UDim2.new(1, -self.ControlWidth - 64, 1, 0)
    if instant or self.Library.Flags.DisableAnimations then
        self.Library.Animation:Cancel(self.SearchField, "Size")
        self.SearchField.Size = target
    else self.Library.Animation:Tween(self.SearchField, 0.18, {Size = target}, Enum.EasingStyle.Quint) end
end

function Window:_SetSearchVisible(visible)
    if self.Destroyed or self.SearchOpen == visible then return end
    self.Scope:Clean("search-collapse")
    self.SearchOpen = visible == true
    self.SearchField.Visible = true
    self:_LayoutSearch(false)
    if not self.SearchOpen then
        if self.Library.Flags.DisableAnimations then self.SearchField.Visible = false
        else self.Scope:Give(self.Library.Runtime:Delay(0.2 / self.Library.Flags.AnimationSpeed, function() if not self.SearchOpen then self.SearchField.Visible = false end end), "search-collapse") end
    end
end

function Window:SetVisible(visible, instant)
    if self.Destroyed then return end
    self.Transition += 1
    local serial = self.Transition
    self.Scope:Clean("visibility-transition")
    self.Library.Animation:Cancel(self.Body, "Position")
    self.Library.Animation:Cancel(self.Presentation, "Size")
    if visible == true and self.Minimized then
        self.Visible = false
        self.Closing = true
        self.Presentation.Size = UDim2.fromScale(0, 0)
        self.Outline.Enabled = false
        self.Root.Visible = false
        self.RestoreHandle.Visible = self.Library.Visible ~= false
        return false
    end
    self.Visible = visible == true
    self.Closing = not self.Visible
    self.RestoreHandle.Visible = false
    if instant or self.Library.Flags.DisableAnimations then
        self.Presentation.Size = self.Visible and UDim2.fromScale(1, 1) or UDim2.fromScale(0, 0)
        self.Outline.Enabled = self.Visible
        self.Root.Visible = self.Visible
        if self.Visible then
            self.Body.Position = self.BodyOrigin or UDim2.fromOffset(12, 94)
            if self.ActiveTab then self.ActiveTab:Select(true) end
        else
            self.Library.Popup:CloseOwner(self)
            self.Library:_HideTooltip()
            self:_CancelDragMotion()
            self.Library.Input:CancelDrag(self)
            self.RestoreHandle.Visible = self.Minimized and self.Library.Visible ~= false
        end
        return
    end
    if self.Visible then
        self.Root.Visible = true
        self.Outline.Enabled = false
        self.Body.Position = self.BodyOrigin or UDim2.fromOffset(12, 94)
        if self.ActiveTab then self.ActiveTab:Select(true) end
        self.Presentation.Size = UDim2.fromScale(0, 0)
        self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(1, 0)}, Enum.EasingStyle.Quint)
        self.Scope:Give(self.Library.Runtime:Delay(0.11 / self.Library.Flags.AnimationSpeed, function()
            if self.Transition == serial and self.Visible then
                self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(1, 1)}, Enum.EasingStyle.Quint)
                self.Outline.Enabled = true
            end
        end), "visibility-transition")
    else
        self.Library.Popup:CloseOwner(self)
        self.Library:_HideTooltip()
        self:_CancelDragMotion()
        self.Library.Input:CancelDrag(self)
        self.Outline.Enabled = false
        self.Presentation.Size = UDim2.fromScale(1, 1)
        self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(1, 0)}, Enum.EasingStyle.Quint)
        self.Scope:Give(self.Library.Runtime:Delay(0.11 / self.Library.Flags.AnimationSpeed, function()
            if self.Transition ~= serial or self.Visible then return end
            self.Library.Animation:Tween(self.Presentation, 0.1, {Size = UDim2.fromScale(0, 0)}, Enum.EasingStyle.Quint)
            self.Scope:Give(self.Library.Runtime:Delay(0.11 / self.Library.Flags.AnimationSpeed, function()
                if self.Transition == serial and not self.Visible then
                    self.Root.Visible = false
                    self.RestoreHandle.Visible = self.Minimized and self.Library.Visible ~= false
                end
            end), "visibility-transition")
        end), "visibility-transition")
    end
end

function Window:SetMinimized(minimized, instant)
    minimized = minimized == true
    if minimized == self.Minimized or self.Destroyed then return false end
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag(self)
    self.Library:_ClosePopups()
    self.Minimized = minimized
    self.Scope:Clean("minimize-transition")
    if minimized then
        self.RestoreHandle.Position = self.Root.Position
        self:_LayoutNavigation()
        self:_MoveIndicator(true)
        self:SetVisible(false, true)
    else
        self.RestoreHandle.Visible = false
        self:Refresh(true)
        self:SetVisible(true, instant)
    end
    if not self.Restoring then self.Library:_QueueSave() end
    return true
end

function Window:RestoreMinimized(instant)
    if self.Destroyed or not self.Minimized then return false end
    return self:SetMinimized(false, instant)
end

function Window:SetExpanded(expanded)
    expanded = expanded == true
    if expanded == self.Expanded or self.Destroyed then return end
    self:SetMinimized(false, true)
    self.Expanded = expanded
    if expanded then
        local viewport = self.Library.Layer.AbsoluteSize
        self.LogicalSize = Vector2.new(math.min(640, (viewport.X - 24) / self.Scale.Scale), math.min(780, (viewport.Y - 24) / self.Scale.Scale))
    else self.LogicalSize = self.NormalSize end
    self:Refresh(); if not self.Restoring then self.Library:_QueueSave() end
end

function Window:Serialize()
    return {X = self.Root.Position.X.Offset, Y = self.Root.Position.Y.Offset, Width = self.NormalSize.X, Height = self.NormalSize.Y, Minimized = self.Minimized, Expanded = self.Expanded, Navigation = self.Navigation, SidebarWidth = self.SidebarWidth, Tab = self.ActiveTab and self.ActiveTab.Name, SubTab = self.ActiveTab and self.ActiveTab.ActiveSubTab and self.ActiveTab.ActiveSubTab.Name}
end

function Window:Restore(values)
    if type(values) ~= "table" then return end
    self.Restoring = true
    if values.Navigation == "Sidebar" or values.Navigation == "Tabs" then self.Navigation = values.Navigation end
    self.SidebarWidth = Util.Clamp(Util.Finite(values.SidebarWidth, self.SidebarWidth), 140, 220)
    self.Sidebar.Size = UDim2.new(0, self.SidebarWidth, 1, -86)
    self.NormalSize = Vector2.new(math.max(self.MinimumSize.X, Util.Finite(values.Width, self.NormalSize.X)), math.max(self.MinimumSize.Y, Util.Finite(values.Height, self.NormalSize.Y)))
    self.LogicalSize = self.NormalSize
    self.Root.Position = UDim2.fromOffset(Util.Finite(values.X, self.Root.Position.X.Offset), Util.Finite(values.Y, self.Root.Position.Y.Offset))
    self:Fit()
    self.SavedTab = values.Tab
    self.SavedSubTab = values.SubTab
    for _, tab in ipairs(self.Tabs) do
        if tab.Name == self.SavedTab then
            tab:Select(true)
            for _, subtab in ipairs(tab.SubTabs) do if subtab.Name == self.SavedSubTab then subtab:Select() end end
        end
    end
    self.Expanded = false
    if values.Expanded == true then self:SetExpanded(true) end
    self:SetMinimized(values.Minimized == true, true)
    self.Restoring = false
end

function Window:Focus() self.Library:_FocusWindow(self) end
function Window:CreateSubWindow(options) return self.Library:CreateWindow(options) end

function Window:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self:_CancelDragMotion()
    self.Library.Input:CancelDrag(self)
    self.Library.Popup:CloseOwner(self)
    self.Library:_UnregisterWindow(self)
    self.Scope:Destroy()
end

return Window