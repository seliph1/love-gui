local GUI = require("love-gui")
local Showcase = require("love-gui.examples.showcase")
local Example = require("love-gui.examples.example")

local gui, app

function love.load(args)
    love.keyboard.setKeyRepeat(true) -- necessário para repetir Backspace/setas nos campos de texto
    -- `love . --test` executa a suíte de testes e encerra.
    for _, a in ipairs(args or {}) do
        if a == "--test" then
            local ok = require("love-gui.testing.test_runner").run(require("love-gui.testing"))
            love.event.quit(ok and 0 or 1)
            return
        elseif a == "--bench" then
            -- `love . --bench [filtro]` mede layout/update/hit-test/draw (ver docs/performance.md).
            local filter
            for i, v in ipairs(args) do if v == "--bench" then filter = args[i + 1] end end
            require("love-gui.testing.benchmark").run({ filter = filter })
            love.event.quit(0)
            return
        end
    end

    -- `love . editor` / `love . picker` abrem os aplicativos de exemplo (examples/apps/);
    -- sem argumento, a galeria de widgets (love-gui/examples/showcase.lua).
    gui = GUI.new({ theme = "dark" })
    local which = (args or {})[1]
    if which == "editor" then
        app = require("love-gui.examples.apps.text_editor").build(gui)
    elseif which == "picker" then
        app = require("love-gui.examples.apps.color_picker").build(gui)
    else
        --Example.build(gui)
        app = Showcase.build(gui)
    end
end

function love.update(dt) if gui then gui:update(dt) end end
function love.draw()
    if not gui then return end
    love.graphics.clear(gui.theme:color("window"))
    gui:draw()
end

local themeKeys = { f1 = "classic", f2 = "dark", f3 = "light", f4 = "win98", f5 = "flat", f6 = "cs2d", f7 = "win98css" }
function love.resize(w, h)
    if gui then gui:resize(w, h) end
    if app then app:resize(w, h) end
end

function love.mousemoved(...) if gui then gui:mousemoved(...) end end
function love.mousepressed(...) if gui then gui:mousepressed(...) end end
function love.mousereleased(...) if gui then gui:mousereleased(...) end end
function love.wheelmoved(...) if gui then gui:wheelmoved(...) end end
function love.keypressed(key, ...)
    if gui then
        if app and themeKeys[key] then app:setTheme(themeKeys[key]) end
        if key == "f12" then gui:setDebug(not gui:isDebug()) end -- modo de depuração
        gui:keypressed(key, ...)
    end
end
function love.keyreleased(...) if gui then gui:keyreleased(...) end end
function love.textinput(...) if gui then gui:textinput(...) end end
