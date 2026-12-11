local Mock = require("./mock_ui")

local passed, failed = 0, 0
local function test(name, callback)
    local ok, detail = xpcall(callback, function(value) return debug.traceback(tostring(value), 2) end)
    if ok then passed += 1 else failed += 1 end
    print(ok and "MOCK_REVIEW_PASS" or "MOCK_REVIEW_FAIL", name, ok and "" or detail)
end

test("parenting fires DescendantAdded on the parent and new ancestors", function()
    local parent = Mock.instance("Folder")
    local child = Mock.instance("Folder")
    local grandchild = Mock.instance("Folder")
    local parentSeen, childSeen = {}, {}
    parent.DescendantAdded:Connect(function(instance) parentSeen[instance] = true end)
    child.DescendantAdded:Connect(function(instance) childSeen[instance] = true end)
    grandchild.Parent = child
    child.Parent = parent
    assert(childSeen[grandchild], "new parent did not receive its descendant event")
    assert(parentSeen[child] and parentSeen[grandchild], "ancestor did not receive every added descendant")
    parent:Destroy()
    child = nil
    grandchild = nil
    parent = nil
end)

test("destroyed mock hierarchies release native mappings and remain inspectable", function()
    local before = Mock.registryCounts()
    local root = Mock.instance("Folder")
    local child = Mock.instance("Frame")
    child.Parent = root
    root:Destroy()
    local after = Mock.registryCounts()
    assert(after.Native == before.Native, "destroyed native instances remain indexed")
    assert(root.Parent == nil and child.Parent == nil, "destroyed wrappers stopped reporting their parent")
end)

print("PONCHO_MOCK_REVIEW_RESULT", passed, failed)
assert(failed == 0, "mock UI regressions failed")
