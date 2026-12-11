return function(Ownership, context)
    context.test("ownership deduplicates resources", function()
        local scope = Ownership.new()
        local count = 0
        local item = {Destroy = function()
            count += 1
        end}
        scope:Give(item)
        scope:Give(item)
        scope:Destroy()
        scope:Destroy()
        assert(count == 1, "same resource released more than once")
    end)
    context.test("auto-adopted resources can acquire a cleanup key without duplicate ownership", function()
        local scope = Ownership.new()
        local released = 0
        local item = {Destroy = function() released += 1 end}
        scope:Give(item)
        scope:Give(item, "timer")
        assert(scope:Count() == 1)
        scope:Clean("timer")
        assert(scope:Count() == 0 and released == 1, "auto-adoption swallowed the named cleanup key")
        scope:Destroy()
        assert(released == 1)
    end)
    context.test("rekeying an owned resource replaces the old slot exactly once", function()
        local scope = Ownership.new()
        local firstReleased, secondReleased = 0, 0
        local first = {Destroy = function() firstReleased += 1 end}
        local second = {Destroy = function() secondReleased += 1 end}
        scope:Give(first, "first")
        scope:Give(second, "second")
        scope:Give(second, "first")
        assert(firstReleased == 1 and secondReleased == 0 and scope:Count() == 1)
        assert(scope.ByKey.second == nil and scope.ByKey.first.Item == second)
        scope:Destroy()
        assert(firstReleased == 1 and secondReleased == 1)
    end)
    context.test("keyed replacement rejects reentrant competing ownership", function()
        local scope = Ownership.new()
        local released = 0
        local nested = {Destroy = function() released += 1 end}
        scope:Give({Destroy = function() scope:Give(nested, "slot") end}, "slot")
        local replacement = {Destroy = function() end}
        scope:Give(replacement, "slot")
        assert(scope:Count() == 1 and scope.ByKey.slot.Item == replacement, "reentrant destructor created two owners for one key")
        assert(released == 1, "rejected reentrant resource was leaked")
        scope:Destroy()
    end)
    context.test("keyed replacement survives destruction of its scope during cleanup", function()
        local scope = Ownership.new()
        local released = 0
        scope:Give({Destroy = function() scope:Destroy() end}, "slot")
        scope:Give({Destroy = function() released += 1 end}, "slot")
        assert(scope.Destroyed and scope:Count() == 0 and released == 1, "replacement was registered after its scope died")
    end)
    context.test("ownership tolerates child removal during cleanup", function()
        local parent = Ownership.new()
        local first = {Destroy = function() end}
        local second
        second = {Destroy = function()
            parent:Remove(second)
        end}
        parent:Give(first)
        parent:Give(second)
        parent:Destroy()
        assert(#parent.Items == 0)
    end)
end
