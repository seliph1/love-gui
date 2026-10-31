-- Toast: notificação temporária no canto da tela. Uso: Toast.show(ctx, "texto" [, opts]).
-- opts: kind ("info"|"success"|"warning"|"error"), duration (s, padrão 3; 0 = fica até ser
-- dispensado), position ("top-left"|"top"|"top-right"|"bottom-left"|"bottom"|"bottom-right",
-- padrão), maxWidth (320), margin (12), gap (6). Aparece e some com fade, empilha com os outros
-- da mesma posição, pausa o tempo sob o cursor e some ao clicar. Vive como filho da raiz.
-- Emite "dismiss" ao ser removido (por tempo, clique ou :dismiss()).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Text = require(base .. ".render.text")

---Opções de `Toast.show`.
---@class GUI.ToastOptions
---@field kind? "info"|"success"|"warning"|"error"
---@field duration? number            # segundos (padrão 3; 0 = até ser dispensado)
---@field position? "top-left"|"top"|"top-right"|"bottom-left"|"bottom"|"bottom-right"
---@field maxWidth? number            # padrão 320
---@field margin? number              # padrão 12
---@field gap? number                 # padrão 6

---Notificação temporária. Emite `"dismiss"` ao ser removida.
---@class GUI.Toast : GUI.Widget
---@field new fun(props?: table): GUI.Toast
local Toast = Widget:extend()
Toast.styleName = "toast"

local FADE = 0.2
local STRIPE = 4 -- largura da faixa colorida do tipo

function Toast:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.kind = el.kind or "info"
    el.duration = el.duration or 3
    el.position = el.position or "bottom-right"
    el.maxWidth = el.maxWidth or 320
    el.margin = el.margin or 12
    el.gap = el.gap or 6
    el.opacity = 0
    el._left = el.duration -- tempo restante; só conta com duration > 0
    return el
end

function Toast:_fit()
    local pad = self:getStyle("padding", 6)
    local font = self:getFont()
    if not font then return end
    local inner = self.maxWidth - 2 * pad - STRIPE
    local tw = font:getWidth(self.text)
    local w, h
    if tw <= inner then
        w, h = tw, font:getHeight()
    else
        w, h = Text.measureWrapped(font, self.text, inner)
        w = inner
    end
    self:setSize(w + 2 * pad + STRIPE, h + 2 * pad)
end

-- Coloca o toast no canto, abaixo/acima dos anteriores da mesma posição.
function Toast:_place()
    local ctx = self:getContext()
    ---@cast ctx -nil
    local root = ctx.root
    local pos, m = self.position, self.margin
    ---@cast m number # `margin` do toast é a distância ao canto, não a margem de layout
    local offset = 0
    for _, other in ipairs(ctx._toasts) do
        if other == self then break end
        if other.position == pos and not other._closing then offset = offset + other.h + self.gap end
    end
    local top = pos:sub(1, 3) == "top"
    local x
    if pos:find("left") then x = m
    elseif pos:find("right") then x = root.w - self.w - m
    else x = (root.w - self.w) / 2 end
    local y = top and (m + offset) or (root.h - self.h - m - offset)
    self:setPosition(x, y)
end

function Toast:dismiss()
    if self._closing or self._destroyed then return end
    self._closing = true
    self:emit("dismiss")
    if not self:getContext() then return end
    self:animate({ opacity = 0 }, { duration = FADE, onComplete = function(t) t:destroy() end })
end

function Toast:onDestroy()
    local ctx = self:getContext()
    local list = ctx and ctx._toasts
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == self then table.remove(list, i) end
    end
end

---@param dt number
function Toast:updateSelf(dt)
    local ctx = self:getContext()
    if not ctx or self._closing then return end
    self:_fit()
    self:_place()
    if not self._shown then
        self._shown = true
        self:animate({ opacity = 1 }, { duration = FADE })
    end
    if self.duration > 0 and ctx.input.hovered ~= self then
        self._left = self._left - dt
        if self._left <= 0 then self:dismiss() end
    end
end

function Toast:handleEvent(ev)
    if ev.type == "click" and ev.button == 1 then self:dismiss() end
end

function Toast:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local pad = self:getStyle("padding", 6)
    local stripe = self:getStyle(self.kind) or self:getStyle("info")
    if stripe then r:rect(x, y, STRIPE, self.h, stripe) end
    r:printBox(self.text, x + STRIPE + pad, y + pad, self.w - STRIPE - 2 * pad, "left",
        self:getStyle("fg"), Style.font(self, r))
end

--- Cria e exibe um toast; retorna o Toast.
---@param ctx GUI.Context
---@param text string
---@param opts? GUI.ToastOptions
---@return GUI.Toast
function Toast.show(ctx, text, opts)
    opts = opts or {}
    local props = { text = tostring(text) }
    for k, v in pairs(opts) do props[k] = v end
    local toast = Toast.new(props)
    ctx._toasts = ctx._toasts or {}
    ctx._toasts[#ctx._toasts + 1] = toast
    ctx.root:add(toast)
    toast:bringToFront()
    toast:_fit()
    toast:_place()
    return toast
end

return Toast
