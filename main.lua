local GUI = require("love-gui")
local Showcase = require("love-gui.examples.showcase")
local Example = require("love-gui.examples.example")

local gui, app

function love.load(args)
    love.keyboard.setKeyRepeat(true) -- required so Backspace/arrows repeat in text fields
    -- `love . --test` runs the test suite and exits.
    for _, a in ipairs(args or {}) do
        if a == "--test" then
            local ok = require("love-gui.testing.test_runner").run(require("love-gui.testing"))
            love.event.quit(ok and 0 or 1)
            return
        elseif a == "--bench" then
            -- `love . --bench [filter]` measures layout/update/hit-test/draw (see docs/performance.md).
            local filter
            for i, v in ipairs(args) do if v == "--bench" then filter = args[i + 1] end end
            require("love-gui.testing.benchmark").run({ filter = filter })
            love.event.quit(0)
            return
        end
    end

    -- `love . editor` / `love . picker` / `love . shader` open the example apps (examples/apps/);
    -- `love . tutorial <name>` opens a tutorial example (examples/tutorial/); with no argument, the gallery
    -- of widgets (love-gui/examples/showcase.lua).
    gui = GUI.new({ theme = "dark" })
    local which = (args or {})[1]
    if which == "editor" then
        app = require("love-gui.examples.apps.text_editor").build(gui)
    elseif which == "picker" then
        app = require("love-gui.examples.apps.color_picker").build(gui)
    elseif which == "shader" then
        app = require("love-gui.examples.apps.shader_editor").build(gui)
    elseif which == "tutorial" then
        local Tutorial = require("love-gui.examples.tutorial")
        local name = (args or {})[2]
        if name then
            Tutorial.load(name)(gui)
        else
            print("Exemplos do tutorial: love . tutorial <nome>\n  " .. table.concat(Tutorial.names, "\n  "))
            love.event.quit(0)
        end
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
        if key == "f12" then gui:setDebug(not gui:isDebug()) end -- debug mode
        gui:keypressed(key, ...)
    end
end
function love.keyreleased(...) if gui then gui:keyreleased(...) end end
function love.textinput(...) if gui then gui:textinput(...) end end
