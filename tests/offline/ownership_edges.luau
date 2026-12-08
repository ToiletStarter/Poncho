local Ownership = require("../../src/Ownership")
local suite = require("../lifecycle_contract")
local passed, failed = 0, 0
suite(Ownership, {test = function(name, callback)
    local ok, detail = xpcall(callback, function(detail) return debug.traceback(tostring(detail), 2) end)
    if ok then passed += 1 else failed += 1 end
    print(ok and "OWNERSHIP_PASS" or "OWNERSHIP_FAIL", name, ok and "" or detail)
end})
print("PONCHO_OWNERSHIP_RESULT", passed, failed)
assert(failed == 0, "ownership regressions failed")
