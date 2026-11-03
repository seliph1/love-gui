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

T["gamepad: D-Pad ajusta Slider horizontal e navega verticalmente para outro elemento"] = function()
    local ctx = newCtx()
    local slider = GUI.Slider.new({ x = 10, y = 10, w = 100, h = 20, min = 0, max = 100, value = 50, step = 5 })
    local btn = GUI.Button.new({ x = 10, y = 50, w = 100, h = 30, text = "Abaixo" })
    ctx:add(slider); ctx:add(btn)
    ctx:update(0)

    ctx.focus:set(slider)
    A.eq(slider.value, 50)

    -- Right adjusts slider value
    ctx:gamepadpressed(nil, "dpright")
    A.eq(slider.value, 55, "dpright aumenta o valor do slider horizontal")
    A.eq(ctx.focus.focused, slider)

    -- Left adjusts slider value
    ctx:gamepadpressed(nil, "dpleft")
    A.eq(slider.value, 50, "dpleft diminui o valor do slider horizontal")
    A.eq(ctx.focus.focused, slider)

    -- Down escapes slider to the button below
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, btn, "dpdown escapa do slider para o botão abaixo")
end

T["gamepad: D-Pad navega linhas de List e botão A ativa linha"] = function()
    local ctx = newCtx()
    local list = GUI.List.new({ x = 10, y = 10, w = 150, h = 100, items = { "Um", "Dois", "Três" } })
    ctx:add(list)
    ctx:update(0)

    local activated = nil
    list:on("activate", function(ev) activated = ev.index end)

    ctx.focus:set(list)
    A.eq(list:getSelectedIndex(), nil)

    -- Down selects first row
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(list:getSelectedIndex(), 1, "dpdown seleciona primeira linha")

    -- Down selects second row
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(list:getSelectedIndex(), 2, "dpdown seleciona segunda linha")

    -- Button A activates current row
    ctx:gamepadpressed(nil, "a")
    A.eq(activated, 2, "botão A ativa a linha selecionada da List")
end

T["gamepad: D-Pad escapa de List no limite superior e inferior"] = function()
    local ctx = newCtx()
    local topBtn = GUI.Button.new({ x = 10, y = 0, w = 100, h = 20, text = "Top" })
    local list = GUI.List.new({ x = 10, y = 30, w = 100, h = 80, items = { "A", "B" } })
    local botBtn = GUI.Button.new({ x = 10, y = 120, w = 100, h = 20, text = "Bottom" })
    ctx:add(topBtn); ctx:add(list); ctx:add(botBtn)
    ctx:update(0)

    ctx.focus:set(list)
    ctx:gamepadpressed(nil, "dpdown") -- row 1
    A.eq(list:getSelectedIndex(), 1)

    -- Up on row 1 escapes to topBtn
    ctx:gamepadpressed(nil, "dpup")
    A.eq(ctx.focus.focused, topBtn, "dpup na primeira linha escapa para o botão superior")

    -- Down to list again
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, list)

    -- Down to row 2
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(list:getSelectedIndex(), 2)

    -- Down on row 2 escapes to botBtn
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, botBtn, "dpdown na última linha escapa para o botão inferior")
end

T["gamepad: D-Pad navega abas de Tabs"] = function()
    local ctx = newCtx()
    local tabs = GUI.Tabs.new({ x = 10, y = 10, w = 200, h = 100 })
    tabs:addTab("Tab 1")
    tabs:addTab("Tab 2")
    tabs:addTab("Tab 3")
    ctx:add(tabs)
    ctx:update(0)

    ctx.focus:set(tabs)
    A.eq(tabs.selected, 1)

    ctx:gamepadpressed(nil, "dpright")
    A.eq(tabs.selected, 2, "dpright seleciona próxima aba")

    ctx:gamepadpressed(nil, "dpright")
    A.eq(tabs.selected, 3, "dpright seleciona terceira aba")

    ctx:gamepadpressed(nil, "dpleft")
    A.eq(tabs.selected, 2, "dpleft volta para a segunda aba")
end

T["gamepad: botão A abre Dropdown e botão B fecha menu sem fechar a janela"] = function()
    local ctx = newCtx()
    local wm = ctx:getWindowManager()
    local win = wm:createWindow({ title = "Janela", x = 10, y = 10, w = 250, h = 200, closable = true })
    local dd = win.content:add(GUI.Dropdown.new({ x = 10, y = 10, w = 120, h = 25, options = { "Op1", "Op2", "Op3" } }))
    ctx:update(0)

    ctx.focus:set(dd)
    A.falsy(dd:isOpen())

    -- Button A opens Dropdown
    ctx:gamepadpressed(nil, "a")
    A.truthy(dd:isOpen(), "botão A abre o Dropdown")
    A.truthy(ctx.focus.focused.styleName == "menu", "Menu do Dropdown recebe foco")

    -- Button B closes Menu without closing the window
    ctx:gamepadpressed(nil, "b")
    A.falsy(dd:isOpen(), "botão B fecha o menu do Dropdown")
    A.truthy(win:isShown(), "janela continua aberta após fechar o menu com botão B")
    A.eq(ctx.focus.focused, dd, "foco volta para o Dropdown")
end

T["gamepad: navega e seleciona item em Menu aberto com botões A e D-Pad"] = function()
    local ctx = newCtx()
    local dd = ctx:add(GUI.Dropdown.new({ x = 10, y = 10, w = 120, h = 25, options = { "Primeiro", "Segundo", "Terceiro" } }))
    ctx:update(0)

    ctx.focus:set(dd)
    ctx:gamepadpressed(nil, "a") -- open
    A.truthy(dd:isOpen())

    -- Down to highlight second option
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(dd.menu.highlight, 1)
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(dd.menu.highlight, 2)

    -- Button A chooses second option
    ctx:gamepadpressed(nil, "a")
    A.falsy(dd:isOpen())
    A.eq(dd:getSelected(), 2, "botão A selecionou o item destacado no menu")
end

T["gamepad: botão A abre ComboBox"] = function()
    local ctx = newCtx()
    local cb = ctx:add(GUI.ComboBox.new({ x = 10, y = 10, w = 120, h = 25, options = { "A", "B" } }))
    ctx:update(0)

    ctx.focus:set(cb)
    A.falsy(cb:isOpen())

    ctx:gamepadpressed(nil, "a")
    A.truthy(cb:isOpen(), "botão A abre o ComboBox")
end

T["gamepad: botão A ativa seção do Accordion"] = function()
    local ctx = newCtx()
    local acc = ctx:add(GUI.Accordion.new({ x = 10, y = 10, w = 200, h = 150 }))
    acc:addSection("Sec 1", GUI.Label.new({ text = "C1" }))
    acc:addSection("Sec 2", GUI.Label.new({ text = "C2" }))
    ctx:update(0)

    ctx.focus:set(acc)
    A.falsy(acc:isOpen(1))

    ctx:gamepadpressed(nil, "a")
    A.truthy(acc:isOpen(1), "botão A abre a seção atual do Accordion")
end

T["teclado: kpenter ativa Button"] = function()
    local ctx = newCtx()
    local clicked = false
    local btn = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "Test" }))
    btn:on("action", function() clicked = true end)
    ctx:update(0)

    ctx.focus:set(btn)
    ctx:keypressed("kpenter", "kpenter", false)
    A.truthy(clicked, "kpenter aciona o botão")
end

T["gamepad: bumpers LB e RB alternam abas de Tabs mesmo com elemento filho focado"] = function()
    local ctx = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ x = 10, y = 10, w = 200, h = 100 }))
    local b1 = GUI.Button.new({ x = 0, y = 0, w = 50, h = 20, text = "b1" })
    local b2 = GUI.Button.new({ x = 0, y = 0, w = 50, h = 20, text = "b2" })
    tabs:addTab("Tab 1", b1)
    tabs:addTab("Tab 2", b2)
    ctx:update(0)

    -- Focus button b1 inside Tab 1
    ctx.focus:set(b1)
    A.eq(tabs.selected, 1)

    -- RB switches to Tab 2
    ctx:gamepadpressed(nil, "rightshoulder")
    A.eq(tabs.selected, 2, "RB alterna para Tab 2")

    -- LB switches back to Tab 1
    ctx:gamepadpressed(nil, "leftshoulder")
    A.eq(tabs.selected, 1, "LB alterna de volta para Tab 1")
end

T["gamepad: bumpers LB e RB ciclam foco sequencialmente quando fora de Tabs"] = function()
    local ctx = newCtx()
    local b1 = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 50, h = 20, text = "1" }))
    local b2 = ctx:add(GUI.Button.new({ x = 70, y = 10, w = 50, h = 20, text = "2" }))
    local b3 = ctx:add(GUI.Button.new({ x = 130, y = 10, w = 50, h = 20, text = "3" }))
    ctx:update(0)

    ctx.focus:set(b1)

    -- RB moves to b2
    ctx:gamepadpressed(nil, "rightshoulder")
    A.eq(ctx.focus.focused, b2, "RB avança foco para b2")

    -- RB moves to b3
    ctx:gamepadpressed(nil, "rightshoulder")
    A.eq(ctx.focus.focused, b3, "RB avança foco para b3")

    -- LB moves back to b2
    ctx:gamepadpressed(nil, "leftshoulder")
    A.eq(ctx.focus.focused, b2, "LB retrocede foco para b2")
end

T["gamepad: analógico direito rola Container com overflow"] = function()
    local ctx = newCtx()
    local c = ctx:add(GUI.Container.new({ x = 0, y = 0, w = 200, h = 100, overflow = "auto" }))
    local content = c:add(GUI.Element.new({ x = 0, y = 0, w = 180, h = 500 }))
    local btn = content:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 20, text = "btn" }))
    ctx:update(0)

    ctx.focus:set(btn)
    A.eq(c.scrollY or 0, 0)

    -- Move right stick downwards (righty = 0.8 > deadzone 0.4)
    ctx:gamepadaxis(nil, "righty", 0.8)
    ctx:update(0.1)
    A.truthy((c.scrollY or 0) > 20, "analógico direito rola para baixo")

    -- Stop right stick
    ctx:gamepadaxis(nil, "righty", 0)
    local curY = c.scrollY

    -- Move right stick upwards (righty = -0.8)
    ctx:gamepadaxis(nil, "righty", -0.8)
    ctx:update(0.1)
    A.truthy((c.scrollY or 0) < curY, "analógico direito rola para cima")
end

T["gamepad: gatilhos LT e RT rolam Container"] = function()
    local ctx = newCtx()
    local c = ctx:add(GUI.Container.new({ x = 0, y = 0, w = 200, h = 100, overflow = "auto" }))
    local content = c:add(GUI.Element.new({ x = 0, y = 0, w = 180, h = 500 }))
    local btn = content:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 20, text = "btn" }))
    ctx:update(0)

    ctx.focus:set(btn)
    A.eq(c.scrollY or 0, 0)

    -- RT pressed (triggerright = 1.0)
    ctx:gamepadaxis(nil, "triggerright", 1.0)
    ctx:update(0.1)
    A.truthy((c.scrollY or 0) > 20, "RT rola para baixo")

    ctx:gamepadaxis(nil, "triggerright", 0)
    local curY = c.scrollY

    -- LT pressed (triggerleft = 1.0)
    ctx:gamepadaxis(nil, "triggerleft", 1.0)
    ctx:update(0.1)
    A.truthy((c.scrollY or 0) < curY, "LT rola para cima")
end

T["gamepad: cone angular impede salto para elemento perpendicular levemente deslocado"] = function()
    local ctx = newCtx()
    -- btnA at (100, 100), size (80, 30) -> center (140, 115)
    local btnA = ctx:add(GUI.Button.new({ x = 100, y = 100, w = 80, h = 30, text = "A" }))
    -- btnB at (101, 300), size (80, 30) -> center (141, 315). It's 200px below, but midX is 1px to the right.
    local btnB = ctx:add(GUI.Button.new({ x = 101, y = 300, w = 80, h = 30, text = "B" }))
    ctx:update(0)

    ctx.focus:set(btnA)

    -- Moving right: btnB is outside the cone and has no vertical overlap, so right should NOT jump to B!
    ctx:gamepadpressed(nil, "dpright")
    A.eq(ctx.focus.focused, btnA, "dpright não salta para elemento predominantemente perpendicular")

    -- Moving down: btnB is directly below, so dpdown SHOULD focus B!
    ctx:gamepadpressed(nil, "dpdown")
    A.eq(ctx.focus.focused, btnB, "dpdown foca o elemento abaixo corretamente")
end

T["gamepad: navegação espacial alcança elementos com tabStop = false"] = function()
    local ctx = newCtx()
    local b1 = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "1" }))
    local b2 = ctx:add(GUI.Button.new({ x = 100, y = 10, w = 80, h = 30, text = "2", tabStop = false }))
    ctx:update(0)

    ctx.focus:set(b1)
    ctx:gamepadpressed(nil, "dpright")
    A.eq(ctx.focus.focused, b2, "navegação espacial foca elemento mesmo com tabStop = false")
end

T["gamepad: foco fica estritamente preso dentro de janela modal"] = function()
    local ctx = newCtx()
    local outside = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "Fora" }))
    local wm = ctx:getWindowManager()
    local win = wm:createWindow({ title = "Modal", modal = true, x = 100, y = 50, w = 200, h = 150 })
    local mBtn1 = win.content:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "M1" }))
    local mBtn2 = win.content:add(GUI.Button.new({ x = 10, y = 50, w = 80, h = 30, text = "M2" }))
    ctx:update(0)

    ctx.focus:set(mBtn1)
    A.eq(ctx.focus.focused, mBtn1)

    -- Move up: outside button is at (10, 10), but focus must stay inside modal
    ctx:gamepadpressed(nil, "dpup")
    A.truthy(ctx.focus.focused == mBtn1 or ctx.focus.focused == mBtn2, "foco não escapa para fora do modal")
    A.truthy(ctx.focus.focused ~= outside, "botão fora do modal não recebe foco")
end

return T
