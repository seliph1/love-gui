---@diagnostic disable
-- Executor mínimo. Cada módulo de teste retorna { ["nome do teste"] = function() ... end }.
local runner = {}

function runner.run(modules)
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
    print(("%d passaram, %d falharam"):format(passed, failed))
    return failed == 0
end

return runner
