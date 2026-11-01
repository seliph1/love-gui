---@diagnostic disable
-- Tests for Gamepad / Joystick navigation, action and back/close modals.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local newCtx = H.newCtx

local function setupGrid(ctx)
    --  [top]
    -- [left] [center] [right]
    -- [bottom]
    local top = GUI.Button.new({ x = 100, y = 10, w = 80, h = 30, text = "top" })
    local left = GUI.Button.new({ x = 10, y = 60, w = 80, h = 30, text = "left" })
    local center = GUI.Button.new({ x = 100, y = 60, w = 80, h = 30, text = "center" })
    local right = GUI.Button.new({ x = 190, y = 60, w = 80, h = 30, text = "right" })
    local bottom = GUI.Button.new({ x = 100, y = 110, w = 80, h = 30, text = "bottom" })

    for _, el in ipairs({ top, left, center, right, bottom }) do
        ctx:add(el)
    end
    ctx:update(0)
    return top, left, center, right, bottom
end

T["gamepad: D-Pad navega espacialmente entre elementos"] = function()
    local ctx = newCtx()
    local top, left, center, right, bottom = setupGrid(ctx)

    ctx.focus:set(center)
    A.eq(ctx.focus.focused, center)

    -- Move UP
    ctx:gamepadpressed(nil, "dpup")
    A.eq(ctx.focus.focused, top, "dpup foca o elemento acima")

    -- Move DOWN (back to center)
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, center, "dpdown foca de volta o centro")

    -- Move DOWN again (to bottom)
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, bottom, "dpdown foca o elemento abaixo")

    -- Move UP (back to center)
    ctx:gamepadpressed(nil, "dpup")
    A.eq(ctx.focus.focused, center)

    -- Move LEFT
    ctx:gamepadpressed(nil, "dpleft")
    A.eq(ctx.focus.focused, left, "dpleft foca o elemento à esquerda")

    -- Move RIGHT (back to center)
    ctx:gamepadpressed(nil, "dpright")
    A.eq(ctx.focus.focused, center)

    -- Move RIGHT again
    ctx:gamepadpressed(nil, "dpright")
    A.eq(ctx.focus.focused, right, "dpright foca o elemento à direita")
end

T["gamepad: analógico esquerdo com deadzone navega espacialmente"] = function()
    local ctx = newCtx()
    local top, left, center, right, bottom = setupGrid(ctx)

    ctx.focus:set(center)

    -- Within deadzone (0.2 < 0.4): should not move
    ctx:gamepadaxis(nil, "leftx", 0.2)
    A.eq(ctx.focus.focused, center, "movimento abaixo da deadzone é ignorado")

    -- Exceeding deadzone right: moves right
    ctx:gamepadaxis(nil, "leftx", 0.8)
    A.eq(ctx.focus.focused, right, "movimento para a direita foca o elemento à direita")

    -- Release stick
    ctx:gamepadaxis(nil, "leftx", 0)

    -- Exceeding deadzone left
    ctx:gamepadaxis(nil, "leftx", -0.8)
    A.eq(ctx.focus.focused, center, "movimento para a esquerda volta ao centro")
end

T["gamepad: botão A ativa botões e alterna checkboxes"] = function()
    local ctx = newCtx()
    local btnAction = false
    local btn = GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "OK" })
    btn:on("action", function() btnAction = true end)

    local chk = GUI.Checkbox.new({ x = 10, y = 50, w = 100, h = 30, text = "Opção" })

    ctx:add(btn)
    ctx:add(chk)
    ctx:update(0)

    -- Focus button and press A
    ctx.focus:set(btn)
    ctx:gamepadpressed(nil, "a")
    A.truthy(btnAction, "botão A aciona o Button")

    -- Focus checkbox and press A
    ctx.focus:set(chk)
    A.falsy(chk.checked)
    ctx:gamepadpressed(nil, "a")
    A.truthy(chk.checked, "botão A marca o Checkbox")
    ctx:gamepadpressed(nil, "a")
    A.falsy(chk.checked, "botão A desmarca o Checkbox")
end

T["gamepad: botão B fecha janelas modais"] = function()
    local ctx = newCtx()
    local wm = ctx:getWindowManager()
    local win = wm:createWindow({ title = "Dialog", modal = true, x = 20, y = 20, w = 200, h = 150 })
    ctx:update(0)

    A.eq(wm:getModal(), win, "modal está ativo")

    -- Press button B
    ctx:gamepadpressed(nil, "b")
    ctx:update(0)

    A.eq(wm:getModal(), nil, "botão B fecha o modal")
    A.falsy(win:isShown(), "janela modal foi fechada")
end

T["gamepad: bind customizado permite mapear atalhos"] = function()
    local ctx = newCtx()
    local customPressed = false
    ctx.gamepad:bind("y", function()
        customPressed = true
    end)

    ctx:gamepadpressed(nil, "y")
    A.truthy(customPressed, "atalho customizado do gamepad disparou")
end

T["gamepad: repetição de direção após repeatDelay"] = function()
    local ctx = newCtx()
    local b1 = GUI.Button.new({ x = 10, y = 10, w = 50, h = 30 })
    local b2 = GUI.Button.new({ x = 10, y = 50, w = 50, h = 30 })
    local b3 = GUI.Button.new({ x = 10, y = 90, w = 50, h = 30 })
    ctx:add(b1); ctx:add(b2); ctx:add(b3)
    ctx:update(0)

    ctx.focus:set(b1)
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, b2)

    -- Update with less than repeatDelay (0.35s): stays at b2
    ctx:update(0.1)
    A.eq(ctx.focus.focused, b2)

    -- Update past repeatDelay: repeats and moves to b3
    ctx:update(0.3)
    A.eq(ctx.focus.focused, b3, "direção repete após segurar")
end

T["gamepad: navegação espacial sem foco inicial seleciona o primeiro elemento"] = function()
    local ctx = newCtx()
    local b1 = GUI.Button.new({ x = 10, y = 10, w = 50, h = 30 })
    local b2 = GUI.Button.new({ x = 10, y = 50, w = 50, h = 30 })
    ctx:add(b1); ctx:add(b2)
    ctx:update(0)

    A.eq(ctx.focus.focused, nil)
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, b1, "primeira navegação seleciona o primeiro focável")
end

T["gamepad: navegação espacial faz scrollIntoView automático em Containers"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 100, overflow = "auto" })
    local b1 = GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "1" })
    local b2 = GUI.Button.new({ x = 10, y = 150, w = 80, h = 30, text = "2" })
    c:add(b1); c:add(b2)
    ctx:add(c)
    ctx:update(0)

    ctx.focus:set(b1)
    A.eq(c.scrollY or 0, 0)

    -- Move down to b2 (located outside the visible 100px area at y=150)
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, b2)
    A.truthy((c.scrollY or 0) > 0, "Container rolou automaticamente para exibir o elemento focado")
end

T["gamepad: botão A ativa Toggle e Radio"] = function()
    local ctx = newCtx()
    local tog = GUI.Toggle.new({ x = 10, y = 10, w = 60, h = 30 })
    local r1 = GUI.Radio.new({ x = 10, y = 50, w = 60, h = 30, group = "grp" })
    ctx:add(tog); ctx:add(r1)
    ctx:update(0)

    ctx.focus:set(tog)
    A.falsy(tog.checked)
    ctx:gamepadpressed(nil, "a")
    A.truthy(tog.checked, "Toggle alternado para true com botão A")
    ctx:gamepadpressed(nil, "a")
    A.falsy(tog.checked, "Toggle alternado para false com botão A")

    ctx.focus:set(r1)
    A.falsy(r1.checked)
    ctx:gamepadpressed(nil, "a")
    A.truthy(r1.checked, "Radio ativado com botão A")
end

T["gamepad: botão B fecha janela ativa comum"] = function()
    local ctx = newCtx()
    local wm = ctx:getWindowManager()
    local win = wm:createWindow({ title = "Normal", x = 10, y = 10, w = 150, h = 100, closable = true })
    ctx:update(0)

    A.eq(wm.active, win)
    A.truthy(win:isShown())

    ctx:gamepadpressed(nil, "b")
    ctx:update(0)

    A.falsy(win:isShown(), "janela ativa foi fechada com botão B")
end

return T
