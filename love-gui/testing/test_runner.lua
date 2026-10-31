---@diagnostic disable
-- Minimal runner. Each test module returns { ["test name"] = function() ... end }.
local runner = {}

-- Widgets query love.keyboard.isDown (Shift/Ctrl/Alt); without this, a key
-- held down during the suite changes the tests' result. Tests that need
-- modifiers simulate them themselves.
local function isolateKeyboard()
    local kb = love and love.keyboard
    if not kb then return function() end end
    local orig = kb.isDown
    kb.isDown = function() return false end
    return function() kb.isDown = orig end
end

function runner.run(modules)
    local restoreKeyboard = isolateKeyboard()
    local passed, failed = 0, 0
    for _, modname in ipairs(modules) do
        local suite = require(modname)
        local names = {}
        for name in pairs(suite) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            local ok, err = pcall(suite[name])
            if ok then
                passed = passed + 1
            else
                failed = failed + 1
                print(("FALHOU  %s :: %s\n        %s"):format(modname, name, tostring(err)))
            end
        end
    end
    restoreKeyboard()
    print(("%d passaram, %d falharam"):format(passed, failed))
    return failed == 0
end

return runner
