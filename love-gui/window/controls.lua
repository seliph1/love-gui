-- Botões da barra de título (fechar, minimizar, maximizar/restaurar) e alças de redimensionamento.
-- Os botões são Buttons comuns (evento "action") desenhados com glifos simples; a janela os liga
-- às suas operações. As alças são elementos invisíveis sobre as bordas e cantos da janela, o que
-- faz o hit-testing e a captura do mouse funcionarem sem tratamento especial no núcleo.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Button = require(base .. ".widgets.button")
local Style = require(base .. ".render.style")

local Controls = {}

---------------------------------------------------------------------------
-- Botões
---------------------------------------------------------------------------

-- kind: "close" | "minimize" | "maximize" | "restore"
local ControlButton = Button:extend()
ControlButton.defaultW, ControlButton.defaultH = 16, 14 -- a barra de título os posiciona e dimensiona
ControlButton.styleName = "titlebarButton"

function ControlButton:create(props)
    local el = Button.create(self, props)
    el.focusable = false -- operado só pelo mouse (teclado: Fase 11)
    return el
end

function ControlButton:drawSelf(r, x, y)
    -- `closeSkin` (opcional): o botão fechar inteiro é uma imagem (normal/hover) no tamanho original
    if self.kind == "close" and Style.drawIcon(self, r, "closeSkin", x, y, self.w, self.h) then return end
    Style.drawBackground(self, r, x, y)
    local fg = self:getStyle("fg")
    local w, h = self.w, self.h
    -- `glyphPaint` (opcional, do tema): ícone do botão (kind = fechar/minimizar/maximizar/restaurar)
    if Style.paint(self, r, "glyphPaint", x, y, w, h) then return end
    local g = math.max(4, math.floor(math.min(w, h) * 0.45))
    local gx, gy = x + math.floor((w - g) / 2), y + math.floor((h - g) / 2)
    local kind = self.kind
    if kind == "close" then
        r:printIn("x", x, y, w, h, "center", fg, Style.font(self, r))
    elseif kind == "minimize" then
        r:rect(gx, y + math.floor(h * 0.65), g, 2, fg)
    elseif kind == "maximize" then
        r:border(gx, gy, g, g, fg, 1)
        r:rect(gx, gy, g, 2, fg)
    elseif kind == "restore" then
        local s = g - 2
        r:border(gx + 2, gy - 1, s, s, fg, 1)
        r:border(gx, gy + 2, s, s, fg, 1)
        r:rect(gx, gy + 2, s, 2, fg)
    end
end

Controls.Button = ControlButton

---------------------------------------------------------------------------
-- Alças de redimensionamento
---------------------------------------------------------------------------

local CURSORS = {
    n = "sizens", s = "sizens", e = "sizewe", w = "sizewe",
    ne = "sizenesw", sw = "sizenesw", nw = "sizenwse", se = "sizenwse",
}

local function setCursor(name)
    if not (love and love.mouse and love.mouse.setCursor) then return end
    pcall(function()
        love.mouse.setCursor(name and love.mouse.getSystemCursor(name) or nil)
    end)
end

-- edge: "n", "s", "e", "w", "ne", "nw", "se" ou "sw".
local Grip = Widget:extend()

function Grip:handleEvent(ev)
    local t, win = ev.type, self.window
    if not win then return end
    if t == "mousedown" and ev.button == 1 then
        self.resizing = true
        self:captureMouse()
        win:_beginResize(ev.x, ev.y)
        ev:stopPropagation() -- a janela é ativada por Window:_beginResize
    elseif t == "mousemove" and self.resizing then
        win:_resize(self.edge, ev.x, ev.y)
    elseif t == "mouseup" and ev.button == 1 and self.resizing then
        self.resizing = false
        self:releaseMouse()
        if not self:containsGlobalPoint(ev.x, ev.y) then setCursor(nil) end
    elseif t == "mouseenter" then
        setCursor(CURSORS[self.edge])
    elseif t == "mouseleave" and not self.resizing then
        setCursor(nil)
    end
end

function Grip:onDestroy()
    if self.resizing then setCursor(nil) end
end

Controls.Grip = Grip
Controls.EDGES = { "nw", "n", "ne", "w", "e", "sw", "s", "se" }

return Controls
