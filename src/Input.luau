local Signal = require("Signal")

local Input = {}
Input.__index = Input

local USER_INPUT_TYPES = {
    MouseButton1 = true,
    MouseButton2 = true,
    MouseButton3 = true,
    Touch = true,
}

local MODIFIER_ALIASES = {
    ctrl = "LeftControl",
    control = "LeftControl",
    lctrl = "LeftControl",
    rctrl = "RightControl",
    shift = "LeftShift",
    lshift = "LeftShift",
    rshift = "RightShift",
    alt = "LeftAlt",
    lalt = "LeftAlt",
    ralt = "RightAlt",
    ["right ctrl"] = "RightControl",
    ["right shift"] = "RightShift",
    ["right alt"] = "RightAlt",
}

local MODIFIER_NAMES = {
    LeftControl = true,
    RightControl = true,
    LeftShift = true,
    RightShift = true,
    LeftAlt = true,
    RightAlt = true,
}

local MODIFIER_DISPLAY = {
    LeftControl = "Ctrl",
    RightControl = "Right Ctrl",
    LeftShift = "Shift",
    RightShift = "Right Shift",
    LeftAlt = "Alt",
    RightAlt = "Right Alt",
}

local MODIFIER_RANK = {
    LeftControl = 1,
    RightControl = 2,
    LeftShift = 3,
    RightShift = 4,
    LeftAlt = 5,
    RightAlt = 6,
}

local MODES = {
    press = "Press",
    toggle = "Toggle",
    hold = "Hold",
    always = "Always",
    disabled = "Disabled",
}

local function enumDetails(value)
    if value == nil then
        return nil, nil
    end
    if typeof(value) == "EnumItem" or type(value) == "table" then
        local name = value.Name
        local enumType = value.EnumType
        if type(name) ~= "string" or enumType == nil then
            return nil, nil
        end
        local typeName = tostring(enumType):match("^Enum%.(.+)$") or tostring(enumType)
        return typeName, name
    end
    return nil, nil
end

local function enumItem(category, name)
    if type(name) ~= "string" then
        return nil
    end
    local group = Enum and Enum[category]
    if group == nil then
        return nil
    end
    local ok, value = pcall(function()
        return group[name]
    end)
    if ok then
        return value
    end
    return nil
end

local function isModifier(value)
    local category, name = enumDetails(value)
    return category == "KeyCode" and MODIFIER_NAMES[name] == true
end

local function isBindable(value)
    local category, name = enumDetails(value)
    if category == "KeyCode" then
        return name ~= "Unknown" and value.Value ~= 0
    end
    return category == "UserInputType" and USER_INPUT_TYPES[name] == true
end

local function modifierRank(value)
    local _, name = enumDetails(value)
    return MODIFIER_RANK[name] or math.huge
end

local function sortModifiers(modifiers)
    table.sort(modifiers, function(left, right)
        return modifierRank(left) < modifierRank(right)
    end)
end

local function parseSingle(value)
    local category = enumDetails(value)
    if category ~= nil then
        return isBindable(value) and value or nil
    end
    if type(value) ~= "string" then
        return nil
    end
    local text = value:match("^%s*(.-)%s*$")
    if text == "" then
        return nil
    end
    local lower = string.lower(text)
    local alias = MODIFIER_ALIASES[lower]
    if alias then
        return enumItem("KeyCode", alias)
    end
    if lower == "m1" then
        return enumItem("UserInputType", "MouseButton1")
    end
    if lower == "m2" then
        return enumItem("UserInputType", "MouseButton2")
    end
    if lower == "m3" then
        return enumItem("UserInputType", "MouseButton3")
    end
    local keyName = text:gsub("^Enum%.KeyCode%.", ""):gsub("^KeyCode%.", "")
    local key = enumItem("KeyCode", keyName)
    if key and isBindable(key) then
        return key
    end
    local inputTypeName = text:gsub("^Enum%.UserInputType%.", ""):gsub("^UserInputType%.", "")
    local inputType = enumItem("UserInputType", inputTypeName)
    if inputType and isBindable(inputType) then
        return inputType
    end
    return nil
end

local function parseModifiers(value)
    if value == nil then
        return {}
    end
    if type(value) ~= "table" then
        return nil
    end
    local modifiers = {}
    local seen = {}
    local count = 0
    for index, modifier in ipairs(value) do
        count = index
        local parsed = parseSingle(modifier)
        if not parsed or not isModifier(parsed) then
            return nil
        end
        if not seen[parsed] then
            seen[parsed] = true
            table.insert(modifiers, parsed)
        end
    end
    for index in pairs(value) do
        if type(index) ~= "number" or index < 1 or index ~= math.floor(index) or index > count then
            return nil
        end
    end
    sortModifiers(modifiers)
    return modifiers
end

local function parseBinding(value)
    if type(value) == "table" and enumDetails(value) == nil then
        local key = parseSingle(value.Key)
        if not key then
            return nil
        end
        local modifiers = parseModifiers(value.Modifiers)
        if modifiers == nil then
            return nil
        end
        if #modifiers == 0 then
            return key
        end
        return {Key = key, Modifiers = modifiers}
    end
    if type(value) ~= "string" then
        return parseSingle(value)
    end
    local parts = {}
    local start = 1
    while start <= #value + 1 do
        local divider = string.find(value, "+", start, true)
        local finish = divider and divider - 1 or #value
        local part = value:sub(start, finish):match("^%s*(.-)%s*$")
        if part == "" then
            return nil
        end
        table.insert(parts, part)
        if not divider then
            break
        end
        start = divider + 1
    end
    if #parts == 1 then
        return parseSingle(parts[1])
    end
    local modifiers = parseModifiers(table.move(parts, 1, #parts - 1, 1, {}))
    if modifiers == nil then
        return nil
    end
    local key = parseSingle(parts[#parts])
    if not key then
        return nil
    end
    return {Key = key, Modifiers = modifiers}
end

local function bindingParts(binding)
    local parsed = parseBinding(binding)
    if type(parsed) == "table" and enumDetails(parsed) == nil then
        return parsed.Key, parsed.Modifiers
    end
    return parsed, {}
end

local function sameBinding(left, right)
    local leftKey, leftModifiers = bindingParts(left)
    local rightKey, rightModifiers = bindingParts(right)
    if leftKey == nil or leftKey ~= rightKey or #leftModifiers ~= #rightModifiers then
        return false
    end
    for index, modifier in ipairs(leftModifiers) do
        if modifier ~= rightModifiers[index] then
            return false
        end
    end
    return true
end

local function normalizeMode(mode)
    if type(mode) ~= "string" then
        return "Press"
    end
    return MODES[string.lower(mode)] or "Press"
end

local function isDispatcher(value)
    return type(value) == "table" and getmetatable(value) == Input
end

local function traceError(err)
    if debug and type(debug.traceback) == "function" then
        return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
end

local function reportError(err)
    if type(warn) == "function" then
        warn(err)
    else
        print(err)
    end
end

local function invoke(callback, ...)
    if type(callback) ~= "function" then
        return
    end
    local args = table.pack(...)
    local ok, err = xpcall(function()
        callback(table.unpack(args, 1, args.n))
    end, traceError)
    if not ok then
        reportError(err)
    end
end

local function release(handle)
    if handle == nil then
        return
    end
    if typeof(handle) == "RBXScriptConnection" then
        handle:Disconnect()
        return
    end
    if type(handle) == "thread" then
        pcall(task.cancel, handle)
        return
    end
    if type(handle) == "function" then
        pcall(handle)
        return
    end
    if type(handle) == "table" then
        if type(handle.Cancel) == "function" then
            pcall(function()
                handle:Cancel()
            end)
        elseif type(handle.Disconnect) == "function" then
            pcall(function()
                handle:Disconnect()
            end)
        elseif type(handle.Destroy) == "function" then
            pcall(function()
                handle:Destroy()
            end)
        end
    end
end

local function getUserInputService(runtime)
    if runtime ~= nil then
        if runtime.UserInputService ~= nil then
            return runtime.UserInputService
        end
        if type(runtime.GetService) == "function" then
            local ok, service = pcall(function()
                return runtime:GetService("UserInputService")
            end)
            if ok and service ~= nil then
                return service
            end
        end
    end
    return game:GetService("UserInputService")
end

local function inputPosition(input)
    if input == nil then
        return nil
    end
    return input.Position
end

function Input.new(runtime)
    local moved = Signal.new()
    return setmetatable({
        Runtime = runtime,
        UserInputService = getUserInputService(runtime),
        Binds = {},
        Connections = {},
        Capturing = nil,
        Dragging = nil,
        Held = {},
        Started = false,
        Destroyed = false,
        TextFocused = false,
        Began = Signal.new(),
        Ended = Signal.new(),
        Moved = moved,
        Blurred = Signal.new(),
        Changed = moved,
    }, Input)
end

function Input.Parse(self, value)
    if value == nil and self ~= Input and not isDispatcher(self) then
        value = self
    end
    return parseBinding(value)
end

function Input.Normalize(self, value)
    if value == nil and self ~= Input and not isDispatcher(self) then
        value = self
    end
    if value == nil then
        return nil
    end
    if enumDetails(value) ~= nil then
        return value
    end
    local userInputType = value.UserInputType
    local category = enumDetails(userInputType)
    if category == "UserInputType" then
        local keyCode = value.KeyCode
        if isBindable(keyCode) then
            return keyCode
        end
        return userInputType
    end
    if enumDetails(value.KeyCode) ~= nil then
        return value.KeyCode
    end
    return nil
end

function Input.Label(self, value)
    if value == nil and self ~= Input and not isDispatcher(self) then
        value = self
    end
    local parsed = parseBinding(value)
    if parsed == nil then
        return "None"
    end
    local function labelItem(item)
        local category, name = enumDetails(item)
        if category == "UserInputType" then
            if name == "MouseButton1" then
                return "M1"
            end
            if name == "MouseButton2" then
                return "M2"
            end
            if name == "MouseButton3" then
                return "M3"
            end
            return name:gsub("([a-z0-9])([A-Z])", "%1 %2")
        end
        return MODIFIER_DISPLAY[name] or name:gsub("([a-z0-9])([A-Z])", "%1 %2")
    end
    if type(parsed) == "table" and enumDetails(parsed) == nil then
        local labels = {}
        for _, modifier in ipairs(parsed.Modifiers) do
            table.insert(labels, labelItem(modifier))
        end
        table.insert(labels, labelItem(parsed.Key))
        return table.concat(labels, " + ")
    end
    return labelItem(parsed)
end

function Input:_defer(callback, owner)
    local runtime = self.Runtime
    if runtime and type(runtime.Defer) == "function" then
        local ok, handle = pcall(function()
            return runtime:Defer(callback, owner)
        end)
        if ok then
            return handle
        end
    end
    if task and type(task.spawn) == "function" then
        task.spawn(callback)
        return nil
    end
    callback()
    return nil
end

function Input:_delay(seconds, callback, owner)
    local runtime = self.Runtime
    if runtime and type(runtime.Delay) == "function" then
        local ok, handle = pcall(function()
            return runtime:Delay(seconds, callback, owner)
        end)
        if ok then
            return handle
        end
    end
    if task and type(task.delay) == "function" then
        return task.delay(seconds, callback)
    end
    return nil
end

function Input:_connect(signal, callback)
    if signal == nil or type(signal.Connect) ~= "function" then
        return nil
    end
    local connection = signal:Connect(callback)
    if connection ~= nil then
        table.insert(self.Connections, connection)
    end
    return connection
end

function Input:_queue(record, slot, input, processed, phase, state)
    if self.Destroyed or not record.Active then
        return
    end
    local generation = record.Generation
    self:_defer(function()
        if self.Destroyed or not record.Active or record.Generation ~= generation then
            return
        end
        local callback = record[slot]
        if slot == "OnEnded" and callback == record.Callback then
            return
        end
        invoke(callback, input, processed, record.Metadata, phase, state)
    end, record)
end

function Input:_setHeld(input, held)
    local normalized = self:Normalize(input)
    if normalized == nil then
        return
    end
    if held then
        self.Held[normalized] = true
    else
        self.Held[normalized] = nil
    end
end

function Input:_isHeld(key)
    if self.Held[key] then
        return true
    end
    local service = self.UserInputService
    if service and type(service.IsKeyDown) == "function" then
        local ok, held = pcall(function()
            return service:IsKeyDown(key)
        end)
        if ok and held then
            return true
        end
    end
    return false
end

function Input:_isTextFocused()
    if self.TextFocused then
        return true
    end
    local service = self.UserInputService
    if service and type(service.GetFocusedTextBox) == "function" then
        local ok, focused = pcall(function()
            return service:GetFocusedTextBox()
        end)
        return ok and focused ~= nil
    end
    return false
end

function Input:Matches(input, binding)
    if input == nil or binding == nil then
        return false
    end
    local key, modifiers = bindingParts(binding)
    if key == nil or self:Normalize(input) ~= key then
        return false
    end
    for _, modifier in ipairs(modifiers) do
        if not self:_isHeld(modifier) then
            return false
        end
    end
    return true
end

function Input:_bindingHeld(binding)
    local key, modifiers = bindingParts(binding)
    if key == nil or not self:_isHeld(key) then
        return false
    end
    for _, modifier in ipairs(modifiers) do
        if not self:_isHeld(modifier) then
            return false
        end
    end
    return true
end

function Input:_bindingIncludes(input, binding)
    local key, modifiers = bindingParts(binding)
    local normalized = self:Normalize(input)
    if key == nil or normalized == nil then
        return false
    end
    if normalized == key then
        return true
    end
    for _, modifier in ipairs(modifiers) do
        if normalized == modifier then
            return true
        end
    end
    return false
end

function Input:_primaryMatches(input, binding)
    local key = bindingParts(binding)
    return key ~= nil and self:Normalize(input) == key
end

function Input:_stopHold(record, input, processed)
    if not record.ActiveState and not record.Down then
        return
    end
    record.ActiveState = false
    record.Down = false
    record.LastInput = nil
    record.LastProcessed = nil
    self:_queue(record, "Callback", input, processed, "Ended", false)
    if record.OnEnded ~= nil and record.OnEnded ~= record.Callback then
        self:_queue(record, "OnEnded", input, processed, "Ended", false)
    end
end

function Input:_releaseHolds(input, processed)
    local records = {}
    for _, record in ipairs(self.Binds) do
        table.insert(records, record)
    end
    for _, record in ipairs(records) do
        if record.Active and record.Mode == "Hold" and record.ActiveState then
            self:_stopHold(record, input or record.LastInput, processed)
        end
    end
end

function Input:_disconnectRecord(record)
    if not record.Active then
        return false
    end
    record.Active = false
    record.Generation += 1
    record.ActiveState = false
    record.Down = false
    record.Binding = nil
    record.Callback = nil
    record.OnEnded = nil
    record.Metadata = nil
    record.LastInput = nil
    record.LastProcessed = nil
    for index = #self.Binds, 1, -1 do
        if self.Binds[index] == record then
            table.remove(self.Binds, index)
            break
        end
    end
    return true
end

function Input:_setRecordBinding(record, value)
    if self.Destroyed or not record.Active then
        return nil
    end
    if record.Mode == "Hold" and record.ActiveState then
        self:_stopHold(record, record.LastInput, record.LastProcessed)
    end
    record.Generation += 1
    record.Binding = parseBinding(value)
    return record.Binding
end

function Input:_setRecordMode(record, mode)
    if self.Destroyed or not record.Active then
        return false
    end
    local normalized = normalizeMode(mode)
    if record.Mode == "Hold" and record.ActiveState and normalized ~= "Hold" then
        self:_stopHold(record, record.LastInput, record.LastProcessed)
    end
    record.Generation += 1
    record.Mode = normalized
    record.Metadata.Mode = normalized
    record.Down = false
    if normalized == "Always" then
        record.ActiveState = true
        self:_queue(record, "Callback", nil, false, "Initial", true)
    else
        record.ActiveState = false
    end
    return normalized
end

function Input:Bind(binding, callback, metadata)
    metadata = metadata or {}
    local mode = normalizeMode(metadata.Mode)
    metadata.Mode = mode
    local record = {
        Binding = parseBinding(binding),
        Callback = callback,
        OnEnded = metadata.OnEnded,
        Metadata = metadata,
        Mode = mode,
        Active = true,
        ActiveState = mode == "Always",
        Down = false,
        Generation = 0,
    }
    table.insert(self.Binds, record)
    local selfDispatcher = self
    local handle = {Record = record}
    function handle:Disconnect()
        return selfDispatcher:_disconnectRecord(record)
    end
    function handle:Destroy()
        return self:Disconnect()
    end
    function handle:GetState()
        return not selfDispatcher.Destroyed and record.Active and record.ActiveState == true
    end
    function handle:SetBinding(value)
        return selfDispatcher:_setRecordBinding(record, value)
    end
    function handle:SetMode(value)
        return selfDispatcher:_setRecordMode(record, value)
    end
    if mode == "Always" then
        self:_queue(record, "Callback", nil, false, "Initial", true)
    end
    return handle
end

function Input:Conflicts(binding, exceptRecord)
    local target = parseBinding(binding)
    if target == nil then
        return {}
    end
    if type(exceptRecord) == "table" and exceptRecord.Record ~= nil then
        exceptRecord = exceptRecord.Record
    end
    local conflicts = {}
    for _, record in ipairs(self.Binds) do
        if record.Active and record ~= exceptRecord and sameBinding(record.Binding, target) then
            table.insert(conflicts, record)
        end
    end
    return conflicts
end

function Input:_blacklisted(blacklist, binding)
    if type(blacklist) ~= "table" then
        return false
    end
    if blacklist[binding] == true then
        return true
    end
    for key, value in pairs(blacklist) do
        local candidate = value
        if type(key) ~= "number" then
            candidate = key
        end
        if sameBinding(candidate, binding) then
            return true
        end
    end
    return false
end

function Input:_finishCapture(capture, cancelled, binding, input, reason)
    if capture == nil or not capture.Active then
        return false
    end
    if self.Capturing == capture then
        self.Capturing = nil
    end
    capture.Active = false
    release(capture.Timeout)
    capture.Timeout = nil
    local callback = capture.Callback
    local onCancel = capture.OnCancel
    local previous = capture.Previous
    capture.Callback = nil
    capture.OnCancel = nil
    capture.Blacklist = nil
    if cancelled then
        invoke(onCancel, previous, reason)
    else
        invoke(callback, binding, input)
    end
    return true
end

function Input:Capture(callback, blacklist, options)
    options = options or {}
    local capture = {
        Callback = callback,
        Blacklist = blacklist or {},
        OnCancel = options.OnCancel,
        Previous = options.Previous,
        Active = not self.Destroyed,
    }
    local previous = self.Capturing
    if capture.Active then
        self.Capturing = capture
        local timeout = tonumber(options.Timeout) or 8
        if timeout > 0 then
            capture.Timeout = self:_delay(timeout, function()
                self:_finishCapture(capture, true, nil, nil, "Timeout")
            end, capture)
        end
        if previous ~= nil then
            self:_finishCapture(previous, true, nil, nil, "Replaced")
        end
    end
    local selfDispatcher = self
    local token = {Capture = capture}
    function token:Cancel()
        if selfDispatcher.Capturing == capture then
            return selfDispatcher:CancelCapture("Cancelled")
        end
        return false
    end
    function token:Destroy()
        return self:Cancel()
    end
    return token
end

function Input:CancelCapture(reason)
    return self:_finishCapture(self.Capturing, true, nil, nil, reason or "Cancelled")
end

function Input:_heldModifiers()
    local modifiers = {}
    for name in pairs(MODIFIER_NAMES) do
        local modifier = enumItem("KeyCode", name)
        if modifier and self:_isHeld(modifier) then
            table.insert(modifiers, modifier)
        end
    end
    sortModifiers(modifiers)
    return modifiers
end

function Input:_handleCaptureBegan(input)
    local capture = self.Capturing
    if capture == nil or not capture.Active then
        return false
    end
    local binding = self:Normalize(input)
    if binding == enumItem("KeyCode", "Escape") then
        self:CancelCapture("Escape")
        return true
    end
    if binding == enumItem("KeyCode", "Backspace") or binding == enumItem("KeyCode", "Delete") then
        self:_finishCapture(capture, false, nil, input, "Cleared")
        return true
    end
    if binding == nil or not isBindable(binding) or self:_blacklisted(capture.Blacklist, binding) then
        return true
    end
    if isModifier(binding) then
        return true
    end
    local modifiers = self:_heldModifiers()
    if #modifiers > 0 then
        binding = {Key = binding, Modifiers = modifiers}
    end
    self:_finishCapture(capture, false, binding, input, "Captured")
    return true
end

function Input:_sameTouch(drag, input)
    return input == drag.Input
end

function Input:_matchesDragMove(drag, input)
    local category, name = enumDetails(input and input.UserInputType)
    if category ~= "UserInputType" then
        return false
    end
    if drag.IsTouch then
        return name == "Touch" and self:_sameTouch(drag, input)
    end
    return name == "MouseMovement" or input.UserInputType == drag.InputType
end

function Input:_matchesDragEnd(drag, input)
    if drag.IsTouch then
        local _, name = enumDetails(input and input.UserInputType)
        return name == "Touch" and self:_sameTouch(drag, input)
    end
    return input and input.UserInputType == drag.InputType
end

function Input:_finishDrag(drag, input, cancelled)
    if drag == nil or not drag.Active then
        return false
    end
    if self.Dragging == drag then
        self.Dragging = nil
    end
    drag.Active = false
    if inputPosition(input) ~= nil then
        drag.LastPosition = inputPosition(input)
    end
    local onEnd = drag.OnEnd
    drag.OnMove = nil
    drag.OnEnd = nil
    drag.Input = nil
    drag.Owner = nil
    invoke(onEnd, drag.LastPosition, input, cancelled == true)
    return true
end

function Input:Drag(owner, initialInput, onMove, onEnd)
    self:CancelDrag()
    local _, name = enumDetails(initialInput and initialInput.UserInputType)
    local drag = {
        Owner = owner,
        Input = initialInput,
        InputType = initialInput and initialInput.UserInputType,
        IsTouch = name == "Touch",
        OnMove = onMove,
        OnEnd = onEnd,
        LastPosition = inputPosition(initialInput),
        Active = not self.Destroyed,
    }
    if drag.Active then
        self.Dragging = drag
    end
    local selfDispatcher = self
    local token = {Drag = drag}
    function token:Cancel()
        if selfDispatcher.Dragging == drag then
            return selfDispatcher:CancelDrag()
        end
        return false
    end
    function token:Disconnect()
        return self:Cancel()
    end
    function token:Destroy()
        return self:Cancel()
    end
    return token
end

function Input:CancelDrag(owner)
    local drag = self.Dragging
    if drag == nil or (owner ~= nil and drag.Owner ~= owner) then
        return false
    end
    return self:_finishDrag(drag, nil, true)
end

function Input:_handleBegan(input, processed)
    if self.Destroyed then
        return
    end
    self:_setHeld(input, true)
    self.Began:Fire(input, processed)
    if self.Capturing then
        self:_handleCaptureBegan(input)
        return
    end
    local suppressed = processed == true or self:_isTextFocused()
    local records = {}
    for _, record in ipairs(self.Binds) do
        table.insert(records, record)
    end
    for _, record in ipairs(records) do
        if record.Active and record.Binding ~= nil and (not suppressed or record.Metadata.AllowProcessed == true) then
            if record.Mode == "Hold" then
                if not record.Down and self:_bindingIncludes(input, record.Binding) and self:_bindingHeld(record.Binding) then
                    record.Down = true
                    record.ActiveState = true
                    record.LastInput = input
                    record.LastProcessed = processed
                    self:_queue(record, "Callback", input, processed, "Began", true)
                end
            elseif self:Matches(input, record.Binding) then
                if record.Mode == "Press" then
                    self:_queue(record, "Callback", input, processed, "Began", true)
                elseif record.Mode == "Toggle" and not record.Down then
                    record.Down = true
                    record.ActiveState = not record.ActiveState
                    self:_queue(record, "Callback", input, processed, "Began", record.ActiveState)
                end
            end
        end
    end
end

function Input:_handleEnded(input, processed)
    if self.Destroyed then
        return
    end
    self.Ended:Fire(input, processed)
    local records = {}
    for _, record in ipairs(self.Binds) do
        table.insert(records, record)
    end
    for _, record in ipairs(records) do
        if record.Active and record.Mode == "Hold" and record.ActiveState then
            local shouldRelease = self:_primaryMatches(input, record.Binding)
            if not shouldRelease then
                local _, modifiers = bindingParts(record.Binding)
                local released = self:Normalize(input)
                for _, modifier in ipairs(modifiers) do
                    if modifier == released then
                        shouldRelease = true
                        break
                    end
                end
            end
            if shouldRelease then
                self:_stopHold(record, input, processed)
            end
        elseif record.Active and record.Mode == "Toggle" and self:_primaryMatches(input, record.Binding) then
            record.Down = false
        end
    end
    self:_setHeld(input, false)
    local drag = self.Dragging
    if drag and self:_matchesDragEnd(drag, input) then
        self:_finishDrag(drag, input, false)
    end
end

function Input:_handleMoved(input, processed)
    if self.Destroyed then
        return
    end
    self.Moved:Fire(input, processed)
    local drag = self.Dragging
    if drag and drag.Active and self:_matchesDragMove(drag, input) then
        if inputPosition(input) ~= nil then
            drag.LastPosition = inputPosition(input)
        end
        invoke(drag.OnMove, drag.LastPosition, input, processed)
    end
end

function Input:_handleBlurred(...)
    if self.Destroyed then
        return
    end
    self.TextFocused = false
    self.Blurred:Fire(...)
    self:_releaseHolds(nil, true)
    for _, record in ipairs(self.Binds) do
        record.Down = false
    end
    self:CancelCapture("Blurred")
    self:CancelDrag()
    table.clear(self.Held)
end

function Input:_Handle(input, processed, began)
    if began then
        self:_handleBegan(input, processed)
    else
        self:_handleEnded(input, processed)
    end
end

function Input:Start()
    if self.Destroyed or self.Started then
        return self
    end
    self.Started = true
    local service = self.UserInputService
    self:_connect(service.InputBegan, function(input, processed)
        self:_handleBegan(input, processed)
    end)
    self:_connect(service.InputEnded, function(input, processed)
        self:_handleEnded(input, processed)
    end)
    self:_connect(service.InputChanged, function(input, processed)
        self:_handleMoved(input, processed)
    end)
    self:_connect(service.WindowFocusReleased, function(...)
        self:_handleBlurred(...)
    end)
    self:_connect(service.TextBoxFocused, function()
        self.TextFocused = true
    end)
    self:_connect(service.TextBoxFocusReleased, function()
        self.TextFocused = false
    end)
    return self
end

function Input:UnbindAll()
    self:CancelCapture("Unbound")
    self:CancelDrag()
    while #self.Binds > 0 do
        self:_disconnectRecord(self.Binds[#self.Binds])
    end
end

function Input:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    self:_releaseHolds(nil, true)
    self:CancelCapture("Destroyed")
    self:CancelDrag()
    for _, connection in ipairs(self.Connections) do
        release(connection)
    end
    table.clear(self.Connections)
    self.Started = false
    while #self.Binds > 0 do
        self:_disconnectRecord(self.Binds[#self.Binds])
    end
    table.clear(self.Held)
    self.Began:Destroy()
    self.Ended:Destroy()
    self.Moved:Destroy()
    self.Blurred:Destroy()
end

return Input
