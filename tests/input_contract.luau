return function(Input, context)
    local function makeSignal()
        local listeners = {}
        local signal = {}
        function signal:Connect(callback)
            local record = {Callback = callback, Connected = true}
            table.insert(listeners, record)
            local connection = {}
            function connection:Disconnect()
                if not record.Connected then
                    return
                end
                record.Connected = false
                for index = #listeners, 1, -1 do
                    if listeners[index] == record then
                        table.remove(listeners, index)
                        break
                    end
                end
            end
            connection.Destroy = connection.Disconnect
            return connection
        end
        function signal:Fire(...)
            local args = table.pack(...)
            local snapshot = {}
            for _, record in ipairs(listeners) do
                table.insert(snapshot, record)
            end
            for _, record in ipairs(snapshot) do
                if record.Connected then
                    record.Callback(table.unpack(args, 1, args.n))
                end
            end
        end
        return signal
    end

    local function makeRuntime()
        local service = {
            InputBegan = makeSignal(),
            InputEnded = makeSignal(),
            InputChanged = makeSignal(),
            WindowFocusReleased = makeSignal(),
            TextBoxFocused = makeSignal(),
            TextBoxFocusReleased = makeSignal(),
            FocusedTextBox = nil,
        }
        function service:GetFocusedTextBox()
            return self.FocusedTextBox
        end
        local runtime = {
            UserInputService = service,
            Deferred = {},
            Timers = {},
            EveryCallbacks = {},
        }
        local function tokenFor(record)
            local token = {}
            function token:Cancel()
                record.Active = false
            end
            token.Disconnect = token.Cancel
            token.Destroy = token.Cancel
            return token
        end
        function runtime:Defer(callback, owner)
            local record = {Callback = callback, Owner = owner, Active = true}
            table.insert(self.Deferred, record)
            return tokenFor(record)
        end
        function runtime:Delay(seconds, callback, owner)
            local record = {Seconds = seconds, Callback = callback, Owner = owner, Active = true}
            table.insert(self.Timers, record)
            return tokenFor(record)
        end
        function runtime:Every(callback, owner)
            local record = {Callback = callback, Owner = owner, Active = true}
            table.insert(self.EveryCallbacks, record)
            return tokenFor(record)
        end
        function runtime:Flush()
            while #self.Deferred > 0 do
                local record = table.remove(self.Deferred, 1)
                if record.Active then
                    record.Callback()
                end
            end
        end
        function runtime:RunTimers()
            local timers = self.Timers
            self.Timers = {}
            for _, record in ipairs(timers) do
                if record.Active then
                    record.Callback()
                end
            end
        end
        return runtime, service
    end

    local function keyboard(key, position)
        return {
            UserInputType = Enum.UserInputType.Keyboard,
            KeyCode = key,
            Position = position,
        }
    end

    local function pointer(inputType, position)
        local input = {
            UserInputType = inputType,
            KeyCode = nil,
            Position = position,
        }
        return input, function(nextPosition) input.Position = nextPosition end
    end

    local function contains(values, target)
        for _, value in ipairs(values) do
            if value == target then
                return true
            end
        end
        return false
    end

    context.test("parse accepts valid bindings and rejects unrelated input types", function()
        local chord = Input.Parse("Ctrl+K")
        assert(chord ~= nil, "Ctrl+K must parse")
        assert(chord.Key == Enum.KeyCode.K, "chord key must be K")
        assert(#chord.Modifiers == 1 and chord.Modifiers[1] == Enum.KeyCode.LeftControl, "chord modifier must be LeftControl")
        assert(Input.Parse("M1") == Enum.UserInputType.MouseButton1, "M1 must parse")
        assert(Input.Parse("Enum.KeyCode.RightShift") == Enum.KeyCode.RightShift, "enum-name strings must parse")
        local serialized = Input.Parse({Key = "K", Modifiers = {"LeftControl", "RightShift"}})
        assert(serialized ~= nil and serialized.Key == Enum.KeyCode.K, "serialized chord key must parse")
        assert(#serialized.Modifiers == 2, "serialized chord modifiers must parse")
        assert(Input.Parse(Enum.UserInputType.MouseMovement) == nil, "mouse movement is not bindable")
        assert(Input.Parse("Keyboard") == nil, "keyboard input type is not a binding")
    end)

    context.test("dispatcher normalizes chords, labels bindings, and removes disconnected records", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        assert(dispatcher.UserInputService == service, "runtime input service must be used")
        dispatcher:Start()
        assert(dispatcher:Normalize(keyboard(Enum.KeyCode.K)) == Enum.KeyCode.K, "keyboard input must normalize to KeyCode")
        assert(dispatcher:Normalize(pointer(Enum.UserInputType.MouseButton1)) == Enum.UserInputType.MouseButton1, "pointer input must normalize to UserInputType")
        assert(dispatcher:Label("Ctrl+K") == "Ctrl + K", "chord label must be human-readable")
        assert(dispatcher:Label("M2") == "M2", "mouse label must be compact")
        local calls = {}
        local handle = dispatcher:Bind("Ctrl+K", function(input, processed, metadata, phase, state)
            table.insert(calls, {Input = input, Processed = processed, Metadata = metadata, Phase = phase, State = state})
        end)
        assert(handle.Record.Mode == "Press", "default mode must be Press")
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(#calls == 1, "chord press must fire once")
        assert(calls[1].Phase == "Began" and calls[1].State == true, "press callback arguments must include began and true")
        assert(calls[1].Metadata == handle.Record.Metadata, "callback metadata must be record metadata")
        assert(contains(dispatcher:Conflicts("Ctrl+K"), handle.Record), "conflicts must return equivalent active records")
        assert(#dispatcher:Conflicts("Ctrl+K", handle.Record) == 0, "conflicts must exclude the requested record")
        assert(handle:SetBinding("M1") == Enum.UserInputType.MouseButton1, "SetBinding must parse binding values")
        service.InputBegan:Fire(pointer(Enum.UserInputType.MouseButton1), false)
        runtime:Flush()
        assert(#calls == 2, "rebound pointer input must fire")
        handle:Disconnect()
        assert(#dispatcher.Binds == 0, "Disconnect must physically remove the record")
        assert(handle.Record.Callback == nil, "Disconnect must clear callback references")
        dispatcher:Destroy()
    end)

    context.test("modes suppress invalid begins and release active holds", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local holdCalls = {}
        local function holdCallback(_, _, _, phase, state)
            table.insert(holdCalls, {Phase = phase, State = state})
        end
        local hold = dispatcher:Bind("H", holdCallback, {Mode = "Hold", OnEnded = holdCallback})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.H), false)
        runtime:Flush()
        assert(hold:GetState() == true, "hold state must become true on began")
        service.FocusedTextBox = {}
        service.InputEnded:Fire(keyboard(Enum.KeyCode.H), true)
        runtime:Flush()
        assert(hold:GetState() == false, "hold state must become false on processed focused release")
        assert(#holdCalls == 2, "same OnEnded function must not double-call hold release")
        assert(holdCalls[1].Phase == "Began" and holdCalls[1].State == true, "hold begin state must be true")
        assert(holdCalls[2].Phase == "Ended" and holdCalls[2].State == false, "hold end state must be false")
        service.FocusedTextBox = nil
        local legacyEnded = 0
        local separateHold = dispatcher:Bind("J", function() end, {
            Mode = "Hold",
            OnEnded = function(_, _, _, phase, state)
                legacyEnded += 1
                assert(phase == "Ended" and state == false, "legacy OnEnded must receive end state")
            end,
        })
        service.InputBegan:Fire(keyboard(Enum.KeyCode.J), false)
        service.InputEnded:Fire(keyboard(Enum.KeyCode.J), false)
        runtime:Flush()
        assert(legacyEnded == 1, "distinct OnEnded callback must run once")
        local toggleStates = {}
        local toggle = dispatcher:Bind("T", function(_, _, _, _, state)
            table.insert(toggleStates, state)
        end, {Mode = "Toggle"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        service.InputEnded:Fire(keyboard(Enum.KeyCode.T), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        runtime:Flush()
        assert(#toggleStates == 2 and toggleStates[1] == true and toggleStates[2] == false, "toggle must ignore duplicate began events")
        assert(toggle:GetState() == false, "toggle state must report current state")
        local initial = {}
        local always = dispatcher:Bind("A", function(_, _, _, phase, state)
            table.insert(initial, {Phase = phase, State = state})
        end, {Mode = "Always"})
        assert(always:GetState() == true, "Always state must become true immediately")
        runtime:Flush()
        assert(#initial == 1 and initial[1].Phase == "Initial" and initial[1].State == true, "Always must publish one initial true state")
        local disabledCalls = 0
        local disabled = dispatcher:Bind("D", function()
            disabledCalls += 1
        end, {Mode = "Disabled"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.D), false)
        runtime:Flush()
        assert(disabled:GetState() == false and disabledCalls == 0, "Disabled bindings must stay inactive")
        local suppressed = 0
        local allowed = 0
        dispatcher:Bind("P", function()
            suppressed += 1
        end)
        dispatcher:Bind("O", function()
            allowed += 1
        end, {AllowProcessed = true})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.P), true)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.O), true)
        service.FocusedTextBox = {}
        service.InputBegan:Fire(keyboard(Enum.KeyCode.P), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.O), false)
        runtime:Flush()
        assert(suppressed == 0 and allowed == 2, "processed and focused begins must require AllowProcessed")
        dispatcher:Destroy()
        assert(separateHold:GetState() == false, "destroyed dispatcher handles must report false state")
    end)

    context.test("hold chords release when a required modifier rises", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local states = {}
        local hold = dispatcher:Bind("Ctrl+K", function(_, _, _, phase, state)
            table.insert(states, {Phase = phase, State = state})
        end, {Mode = "Hold"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(hold:GetState() == true, "chord hold did not activate")
        service.InputEnded:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        runtime:Flush()
        assert(hold:GetState() == false, "releasing a required modifier left the hold active")
        assert(#states == 2 and states[2].Phase == "Ended" and states[2].State == false, "modifier release did not publish one hold end")
        service.InputEnded:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(#states == 2, "primary release double-published a completed chord hold")
        dispatcher:Destroy()
    end)

    context.test("hold chords rearm when all components are held again", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local states = {}
        local hold = dispatcher:Bind("Ctrl+K", function(_, _, _, _, state)
            states[#states + 1] = state
        end, {Mode = "Hold"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        service.InputEnded:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        runtime:Flush()
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        runtime:Flush()
        assert(hold:GetState() == true and #states == 3 and states[3] == true, "re-pressing a required modifier did not rearm the chord hold")
        dispatcher:Destroy()
    end)

    context.test("gamepad key codes bind and capture through actual gamepad input", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local gamepad = {
            UserInputType = Enum.UserInputType.Gamepad1,
            KeyCode = Enum.KeyCode.ButtonA,
        }
        assert(Input.Parse("ButtonA") == Enum.KeyCode.ButtonA, "gamepad button did not parse")
        assert(dispatcher:Normalize(gamepad) == Enum.KeyCode.ButtonA, "gamepad input did not normalize to its key code")
        local activated = 0
        dispatcher:Bind("ButtonA", function()
            activated += 1
        end)
        service.InputBegan:Fire(gamepad, false)
        runtime:Flush()
        assert(activated == 1, "gamepad binding did not receive its matching input")
        local captured
        dispatcher:Capture(function(binding)
            captured = binding
        end)
        service.InputBegan:Fire(gamepad, false)
        assert(captured == Enum.KeyCode.ButtonA, "gamepad input did not complete capture")
        dispatcher:Destroy()
    end)

    context.test("capture replacement leaves a callback-created capture current", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local nested
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                assert(reason == "Replaced", "unexpected original capture cancellation")
                nested = dispatcher:Capture(function() end)
            end,
        })
        local replacement = dispatcher:Capture(function() end)
        assert(nested ~= nil and nested:Cancel() == true, "capture created during replacement was orphaned")
        assert(replacement:Cancel() == false, "superseded replacement token remained current")
        dispatcher:Destroy()
        assert(dispatcher.Capturing == nil and dispatcher.Destroyed, "capture dispatcher did not finish teardown")
    end)

    context.test("destroy rejects capture and drag created by cancellation callbacks", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local replacementCapture
        local replacementDrag
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                assert(reason == "Destroyed", "destroy used the wrong capture cancellation reason")
                replacementCapture = dispatcher:Capture(function() end)
            end,
        })
        dispatcher:Drag("original", pointer(Enum.UserInputType.MouseButton1, {X = 1, Y = 1}), function() end, function(_, _, cancelled)
            assert(cancelled, "destroy did not cancel the original drag")
            replacementDrag = dispatcher:Drag("replacement", pointer(Enum.UserInputType.MouseButton1, {X = 2, Y = 2}), function() end)
        end)
        dispatcher:Destroy()
        assert(dispatcher.Capturing == nil and dispatcher.Dragging == nil, "destroy retained a callback-created input owner")
        assert(replacementCapture and not replacementCapture.Capture.Active, "destroy admitted a callback-created capture")
        assert(replacementDrag and not replacementDrag.Drag.Active, "destroy admitted a callback-created drag")
        assert(replacementCapture:Cancel() == false and replacementDrag:Cancel() == false, "destroyed tokens remained cancellable")
        assert(#dispatcher.Connections == 0, "destroy did not release input listeners")
    end)

    context.test("capture completion preserves a fresh capture opened by its callback", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local replacement
        dispatcher:Capture(function()
            replacement = dispatcher:Capture(function() end)
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        assert(replacement ~= nil and dispatcher.Capturing == replacement.Capture, "completion wiped the fresh capture")
        assert(replacement:Cancel() == true and dispatcher.Capturing == nil, "fresh capture did not own its normal cancellation")
        dispatcher:Destroy()
    end)

    context.test("deferred callbacks cannot survive disconnect or destruction", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local disconnectedCalls = 0
        local handle = dispatcher:Bind("Q", function()
            disconnectedCalls += 1
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.Q), false)
        handle:Disconnect()
        runtime:Flush()
        assert(disconnectedCalls == 0, "queued callback must be suppressed after Disconnect")
        local destroyedCalls = 0
        dispatcher:Bind("W", function()
            destroyedCalls += 1
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.W), false)
        dispatcher:Destroy()
        runtime:Flush()
        assert(destroyedCalls == 0, "queued callback must be suppressed after Destroy")
    end)

    context.test("capture consumes all ordinary binds and returns chords clear cancel and timeout", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local ordinary = 0
        dispatcher:Bind("J", function()
            ordinary += 1
        end)
        dispatcher:Bind("K", function()
            ordinary += 1
        end)
        local captured = nil
        local cancelled = {}
        local token = dispatcher:Capture(function(binding)
            captured = binding
        end, {[Enum.KeyCode.J] = true}, {
            Previous = "K",
            OnCancel = function(previous, reason)
                table.insert(cancelled, {Previous = previous, Reason = reason})
            end,
        })
        service.InputBegan:Fire(keyboard(Enum.KeyCode.J), false)
        runtime:Flush()
        assert(ordinary == 0 and captured == nil, "blacklisted capture input must suppress ordinary binds without completing capture")
        service.InputBegan:Fire(keyboard(Enum.KeyCode.LeftControl), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.K), false)
        runtime:Flush()
        assert(ordinary == 0, "accepted capture input must suppress ordinary binds")
        assert(captured ~= nil and captured.Key == Enum.KeyCode.K, "capture must return the pressed key")
        assert(#captured.Modifiers == 1 and captured.Modifiers[1] == Enum.KeyCode.LeftControl, "capture must include held modifiers")
        assert(token:Cancel() == false, "completed capture token must be inert")
        local clearCalls = 0
        local clearValue = false
        dispatcher:Capture(function(binding)
            clearCalls += 1
            clearValue = binding
        end)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.Backspace), false)
        assert(clearCalls == 1 and clearValue == nil, "Backspace capture must clear with nil")
        dispatcher:Capture(function() end, nil, {
            Previous = "Saved",
            OnCancel = function(previous, reason)
                table.insert(cancelled, {Previous = previous, Reason = reason})
            end,
        })
        service.InputBegan:Fire(keyboard(Enum.KeyCode.Escape), false)
        assert(#cancelled == 1 and cancelled[1].Previous == "Saved" and cancelled[1].Reason == "Escape", "Escape must call OnCancel with previous presentation")
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                table.insert(cancelled, {Reason = reason})
            end,
        })
        runtime:RunTimers()
        assert(#cancelled == 2 and cancelled[2].Reason == "Timeout", "capture timeout must cancel through runtime Delay")
        dispatcher:Destroy()
    end)

    context.test("central drag and focus signals track global pointers and cleanup", function()
        local runtime, service = makeRuntime()
        local dispatcher = Input.new(runtime)
        dispatcher:Start()
        local signals = {Began = 0, Ended = 0, Moved = 0, Blurred = 0}
        dispatcher.Began:Connect(function()
            signals.Began += 1
        end)
        dispatcher.Ended:Connect(function()
            signals.Ended += 1
        end)
        dispatcher.Moved:Connect(function()
            signals.Moved += 1
        end)
        dispatcher.Blurred:Connect(function()
            signals.Blurred += 1
        end)
        local mouseMoves = {}
        local mouseEnds = {}
        local mouseStart = pointer(Enum.UserInputType.MouseButton1, {X = 0, Y = 0})
        local mouseToken = dispatcher:Drag("mouse", mouseStart, function(position, input, processed)
            table.insert(mouseMoves, {Position = position, Input = input, Processed = processed})
        end, function(position, input, cancelled)
            table.insert(mouseEnds, {Position = position, Input = input, Cancelled = cancelled})
        end)
        service.InputChanged:Fire(pointer(Enum.UserInputType.MouseMovement, {X = 8, Y = 4}), false)
        service.InputEnded:Fire(pointer(Enum.UserInputType.MouseButton1, {X = 12, Y = 9}), false)
        assert(#mouseMoves == 1 and mouseMoves[1].Position.X == 8 and mouseMoves[1].Position.Y == 4, "mouse drag must receive global movement position")
        assert(#mouseEnds == 1 and mouseEnds[1].Position.X == 12 and mouseEnds[1].Cancelled == false, "mouse drag must finish on global release")
        assert(mouseToken:Cancel() == false, "completed drag token must be inert")
        local touchMoves = 0
        local touchEnds = {}
        local touchStart, moveTouch = pointer(Enum.UserInputType.Touch, {X = 1, Y = 1})
        local touchToken = dispatcher:Drag("touch", touchStart, function(position)
            touchMoves += 1
            assert(position.X == 3, "touch move must use matching touch position")
        end, function(position, _, cancelled)
            table.insert(touchEnds, {Position = position, Cancelled = cancelled})
        end)
        local otherTouch = pointer(Enum.UserInputType.Touch, {X = 2, Y = 2})
        service.InputChanged:Fire(otherTouch, false)
        service.InputEnded:Fire(otherTouch, false)
        moveTouch({X = 3, Y = 3})
        service.InputChanged:Fire(touchStart, false)
        assert(touchMoves == 1 and #touchEnds == 0, "touch drag must ignore other touch identities")
        moveTouch({X = 4, Y = 4})
        service.InputEnded:Fire(touchStart, false)
        assert(#touchEnds == 1 and touchEnds[1].Position.X == 4 and touchEnds[1].Cancelled == false, "touch release must end the drag that received the start")
        assert(touchToken:Disconnect() == false, "completed touch token must be inert")
        local hold = dispatcher:Bind("H", function() end, {Mode = "Hold"})
        local toggle = dispatcher:Bind("T", function() end, {Mode = "Toggle"})
        service.InputBegan:Fire(keyboard(Enum.KeyCode.H), false)
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        runtime:Flush()
        assert(hold:GetState() == true and toggle:GetState() == true, "hold and toggle must be active before blur")
        local cancelledCapture = 0
        dispatcher:Capture(function() end, nil, {
            OnCancel = function(_, reason)
                if reason == "Blurred" then
                    cancelledCapture += 1
                end
            end,
        })
        local cancelledDrag = 0
        dispatcher:Drag("blur", pointer(Enum.UserInputType.MouseButton1, {X = 4, Y = 4}), function() end, function(_, _, cancelled)
            if cancelled then
                cancelledDrag += 1
            end
        end)
        service.WindowFocusReleased:Fire()
        runtime:Flush()
        assert(hold:GetState() == false and cancelledCapture == 1 and cancelledDrag == 1, "focus loss must release holds and cancel capture and drag")
        service.InputBegan:Fire(keyboard(Enum.KeyCode.T), false)
        runtime:Flush()
        assert(toggle:GetState() == false, "focus loss must clear toggle transition state")
        assert(signals.Began > 0 and signals.Ended > 0 and signals.Moved > 0 and signals.Blurred == 1, "dispatcher signals must mirror central service events")
        dispatcher:Destroy()
    end)
end
