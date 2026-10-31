---@diagnostic disable
-- Executor mínimo. Cada módulo de teste retorna { ["nome do teste"] = function() ... end }.
local runner = {}

-- Os widgets consultam love.keyboard.isDown (Shift/Ctrl/Alt); sem isto, uma tecla
-- segurada durante a suíte muda o resultado dos testes. Testes que precisam de
-- modificadores os simulam por conta própria.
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
