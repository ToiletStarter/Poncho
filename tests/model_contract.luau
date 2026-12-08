local model = getgenv().__PONCHO_MODEL
assert(model and model.UI and not model.UI.Unloading, "component model is not loaded")
task.wait(0.3)
local result = model:Snapshot()
assert(result.Roots == 1, "model must own exactly one ScreenGui")
assert(result.OverlapCount == 0, "model has overlapping base-layout rows")
assert(result.ContainmentCount == 0, "model has controls outside section bounds")
for _, kind in ipairs({"Toggle", "Button", "Slider", "Dropdown", "ColorPicker", "Keybind", "Input", "Label", "Warning", "Custom", "Palette", "Motion", "Viewport", "Notifications", "SubTab", "Settings"}) do
    assert(result.Coverage[kind], "missing catalogue asset: " .. kind)
end
assert(result.Windows == 1 and result.Samples >= 30)
assert(#result.Errors == 0, "model contains library errors")
local run = tostring(getgenv().__PONCHO_MODEL_RUN or "local")
result.Run = run
writefile("PonchoModel-" .. run .. ".json", game:GetService("HttpService"):JSONEncode(result))
print("PONCHO_MODEL_CONTRACT_PASS", run, result.Samples, result.OverlapCount, result.ContainmentCount)
