local Poncho = loadstring(readfile("Poncho.luau"))()
local results = {}
local ui = Poncho.new({Name = "Poncho Regression", ConfigFolder = "PonchoRegression", ConfigNamespace = "isolated", AutoLoad = false, SessionKey = false, Intro = false})
local window = ui:CreateWindow({Title = "Regression", Visible = false})
local tab = window:Tab({Name = "Main"})
local section = tab:Section({Name = "Tests"})
local function test(name, callback)
    local ok, detail = xpcall(callback, debug.traceback)
    results[#results + 1] = {Name = name, Passed = ok, Detail = ok and "" or tostring(detail)}
    print(ok and "PONCHO_CASE_PASS" or "PONCHO_CASE_FAIL", name, ok and "" or detail)
end
test("keybind really activates and releases", function()
    local active = false
    local bind = section:Keybind({Name = "Hold", Default = Enum.KeyCode.G, Mode = "Hold", Callback = function(value)
        active = value
    end})
    local input = {UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.G}
    ui.Input:_Handle(input, false, true)
    task.wait()
    assert(active == true, "hold press did not activate callback")
    ui.Input:_Handle(input, true, false)
    task.wait()
    assert(active == false, "processed release must release an active hold")
    bind:Destroy()
end)
local ok, detail = xpcall(function()
    ui:Unload()
end, debug.traceback)
results[#results + 1] = {Name = "regression cleanup", Passed = ok, Detail = ok and "" or tostring(detail)}
local passed = true
for _, result in ipairs(results) do
    passed = passed and result.Passed
end
writefile("PonchoRegressionResult.json", game:GetService("HttpService"):JSONEncode({Passed = passed, Results = results, Run = getgenv().__PONCHO_TEST_RUN}))
print(passed and "PONCHO_REGRESSION_PASS" or "PONCHO_REGRESSION_FAIL")
