local Ownership = require("../../src/Ownership")
local suite = require("../lifecycle_contract")
local passed, failed = 0, 0
local function test(name, callback)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok then passed += 1 else failed += 1 end
    print(ok and "OWNERSHIP_PASS" or "OWNERSHIP_FAIL", name, ok and "" or detail)
end
suite(Ownership, {test = test})
test("rekeying resists reentrant adoption of the moving resource", function()
    local scope = Ownership.new()
    local released = {}
    local item = {Destroy = function()
        released[#released + 1] = "item"
    end}
    local displaced = {Destroy = function()
        released[#released + 1] = "displaced"
        scope:Give(item, "original")
    end}
    scope:Give(item, "original")
    scope:Give(displaced, "replacement")
    scope:Give(item, "replacement")
    assert(scope:Count() == 1, "reentrant adoption duplicated the moving resource")
    assert(scope.ByKey.original == nil and scope.ByKey.replacement.Item == item, "rekey left a stale ownership slot")
    scope:Destroy()
    assert(table.concat(released, ",") == "displaced,item", "rekey changed cleanup order or released the item twice")
end)
print("PONCHO_OWNERSHIP_RESULT", passed, failed)
assert(failed == 0, "ownership regressions failed")
