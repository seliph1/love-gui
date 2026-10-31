-- Label: texto estático. Transparente ao mouse (cliques passam ao elemento de baixo).
-- Props: text, align ("left"|"center"|"right"), wrap (quebra na largura do label),
-- markup (true: interpreta [color=#f80]..[/color] no texto; ver render/markup.lua).
-- icon (nome em render/icons.lua) vem antes do texto; ignorado com wrap ou markup.
-- Tamanho automático: layoutProps = { width = "auto", height = "auto" }.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Text = require(base .. ".render.text")
local Markup = require(base .. ".render.markup")
local Icons = require(base .. ".render.icons")

---Propriedades de `GUI.Label.new`.
---@class GUI.LabelProps : GUI.ElementProps
---@field text? string
---@field align? GUI.Align           # padrão "left"
---@field wrap? boolean              # quebra de linha na largura do label
---@field markup? boolean            # interpreta `[color=#f80]..[/color]`
---@field icon? string               # ícone antes do texto (ignorado com `wrap`/`markup`)
---@field iconSize? number

---Texto estático. Transparente ao mouse.
---@class GUI.Label : GUI.Widget
---@field new fun(props?: GUI.LabelProps): GUI.Label
---@field text string
---@field align GUI.Align|nil
---@field wrap boolean|nil
---@field markup boolean|nil
---@field icon string|nil
---@field iconSize number|nil
local Label = Widget:extend()
Label.styleName = "label"

function Label:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    if props == nil or props.hittable == nil then el.hittable = false end
    return el
end

---@param text any  # convertido com `tostring`
function Label:setText(text)
    text = tostring(text)
    self:_set("text", text)
end

---@param icon string|nil
function Label:setIcon(icon)
    self:_set("icon", icon)
end

-- Lado do ícone em uso (0 sem ícone, ou com wrap/markup).
function Label:_iconSize()
    if self.wrap or self.markup then return 0 end
    local n = Icons.size(self.icon)
    return n > 0 and (self.iconSize or n) or 0
end

---@param on boolean
function Label:setMarkup(on)
    self:_set("markup", on and true or false)
end

-- Com `markup`, devolve o texto puro (sem tags) e guarda os trechos em cache por texto.
function Label:_plainText()
    if not self.markup then return self.text end
    if self._markupSrc ~= self.text then
        self._segs, self._plain = Markup.parse(self.text)
        self._markupSrc, self._colored = self.text, nil
    end
    return self._plain
end

---@return number w
---@return number h
function Label:measureSelf()
    local text = self:_plainText()
    if self.wrap and self.w > 0 then
        local font = self:getFont()
        if not font then return 0, 0 end
        return Text.measureWrapped(font, text, self.w)
    end
    local w, h = self:measureText(text)
    local is = self:_iconSize()
    if is > 0 then
        w = w + is + (w > 0 and self:getStyle("iconGap", 4) or 0)
        h = math.max(h, is)
    end
    return w, h
end

local WHITE = { 1, 1, 1, 1 }

function Label:drawSelf(r, x, y)
    if Style.resolve(self, "bg") then Style.drawBackground(self, r, x, y) end
    local font, fg = Style.font(self, r), Style.resolve(self, "fg")
    if self.markup then
        self:_plainText()
        if self._coloredFg ~= fg or not self._colored then
            self._colored, self._coloredFg = Markup.toColored(self._segs, fg or WHITE), fg
        end
        -- Cores vêm da tabela; a cor corrente fica branca para só aplicar a opacidade.
        local h = self.wrap and 0 or (self.h - font:getHeight()) / 2
        return r:printBox(self._colored, x, y + h, self.w, self.align, WHITE, font)
    end
    if self.wrap then
        r:printBox(self.text, x, y, self.w, self.align, fg, font)
    else
        r:iconText(self:_iconSize() > 0 and self.icon or nil, self.text, x, y, self.w, self.h, self.align,
            fg, font, self.iconSize, self:getStyle("iconGap", 4))
    end
end

return Label
