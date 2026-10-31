---@diagnostic disable
-- MenuBar.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

local function setup()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local log = {}
    local bar = GUI.MenuBar.new({ w = 800, h = 24, menus = {
        { text = "Arquivo", items = { { text = "Novo", action = function() log[#log + 1] = "novo" end },
            { text = "Sair", action = function() log[#log + 1] = "sair" end } } },
        { text = "Editar", items = function() log[#log + 1] = "calc"; return { { text = "Copiar" } } end },
        { text = "Off", enabled = false, items = { { text = "x" } } },
    } })
    ctx:add(bar)
    ctx:update(0)
    return ctx, bar, log
end

-- Global center of title `i`.
local function titleXY(bar, i)
    bar:_fit()
    local gx, gy = bar:getGlobalPosition()
    return gx + bar._xs[i] + bar._ws[i] / 2, gy + bar.h / 2
end

T["menubar: clique abre, clique de novo fecha, escolhe com teclado"] = function()
    local ctx, bar, log = setup()
    H.click(ctx, titleXY(bar, 1)); ctx:update(0)
    A.eq(bar.openIndex, 1)
    A.truthy(bar._menu.isOpen)
    ctx:keypressed("down"); ctx:keypressed("down"); ctx:keypressed("return")
    A.eq(log[1], "sair")
    A.eq(bar.openIndex, nil)
    H.click(ctx, titleXY(bar, 1)); ctx:update(0)
    H.click(ctx, titleXY(bar, 1)); ctx:update(0) -- fecha
    A.eq(bar.openIndex, nil)
end

T["menubar: mouse troca de menu, setas laterais circulam, itens dinâmicos"] = function()
    local ctx, bar, log = setup()
    H.click(ctx, titleXY(bar, 1)); ctx:update(0)
    local x, y = titleXY(bar, 2)
    ctx:mousemoved(x, y, 0, 0); ctx:update(0)
    A.eq(bar.openIndex, 2)
    A.eq(log[1], "calc")
    ctx:keypressed("right") -- "Off" is disabled: goes back to 1
    A.eq(bar.openIndex, 1)
    ctx:keypressed("left")
    A.eq(bar.openIndex, 2)
    x, y = titleXY(bar, 3)
    ctx:mousemoved(x, y, 0, 0)
    A.eq(bar.openIndex, 2) -- disabled does not open
end

T["menubar: clicar fora fecha e devolve o foco; destruir fecha"] = function()
    local ctx, bar = setup()
    local btn = GUI.Button.new({ x = 300, y = 300, w = 60, h = 20 })
    ctx:add(btn); btn:focus()
    H.click(ctx, titleXY(bar, 1)); ctx:update(0)
    H.click(ctx, 700, 500); ctx:update(0)
    A.eq(bar.openIndex, nil)
    A.eq(ctx.focus.focused, btn)
    H.click(ctx, titleXY(bar, 2)); ctx:update(0)
    bar:destroy()
    ctx:update(0)
    A.eq(ctx.focus.focused, btn)
end

T["menubar: mnemônico"] = function()
    local _, bar = setup()
    bar.menus[2].mnemonic = "e"
    A.truthy(bar:openByMnemonic("E"))
    A.eq(bar.openIndex, 2)
    A.eq(bar:openByMnemonic("z"), false)
end

return T
