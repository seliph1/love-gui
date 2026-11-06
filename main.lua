local GUI = require("love-gui")
local Showcase = require("love-gui.examples.showcase")

local gui, app

function love.load(args)
    love.keyboard.setKeyRepeat(true) -- required so Backspace/arrows repeat in text fields
    -- `love . --test` runs the test suite and exits.
    for _, a in ipairs(args or {}) do
        if a == "--render-new" then dofile("test_render_new.lua") return
        elseif a == "--test" then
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

    -- `love . editor` / `love . picker` / `love . shader` / `love . builder` open the example apps (examples/apps/);
    -- `love . tutorial <name>` opens a tutorial example (examples/tutorial/); with no argument, the gallery
    -- of widgets (love-gui/examples/showcase.lua).
    gui = GUI.new({ theme = "dark" })
    -- Hooks update/draw/resize and the input callbacks into love.*; F12 toggles the debug overlay.
    gui:attach({ debugKey = "f12", emulateTouch = true, emulateTouchKey = "f11", clear = true, onResize = function(w, h) if app then app:resize(w, h) end end })
    local which = (args or {})[1]
    if which == "editor" then
        app = require("love-gui.examples.apps.text_editor").build(gui)
    elseif which == "picker" then
        app = require("love-gui.examples.apps.color_picker").build(gui)
    elseif which == "shader" then
        app = require("love-gui.examples.apps.shader_editor").build(gui)
    elseif which == "builder" or which == "ui-builder" then
        app = require("love-gui.examples.apps.ui_builder").build(gui)
    elseif which == "tutorial" then
        local Tutorial = require("love-gui.examples.tutorial")
        local name = (args or {})[2]
        if name then
            Tutorial.load(name)(gui)
        else
            print("Tutorial examples: love . tutorial <name>\n  " .. table.concat(Tutorial.names, "\n  "))
            love.event.quit(0)
        end
    else
        app = Showcase.build(gui)
    end
end

