-- Label: texto estático. Transparente ao mouse (cliques passam ao elemento de baixo).
-- Props: text, align ("left"|"center"|"right"), wrap (quebra na largura do label).
-- Tamanho automático: layoutProps = { width = "auto", height = "auto" }.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Text = require(base .. ".render.text")

local Label = Widget:extend()
Label.styleName = "label"

function Label:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    if props == nil or props.hittable == nil then el.hittable = false end
    return el
end

function Label:setText(text)
    text = tostring(text)
    self:_set("text", text)
end

function Label:measureSelf()
    if self.wrap and self.w > 0 then
        local font = self:getFont()
        if not font then return 0, 0 end
        return Text.measureWrapped(font, self.text, self.w)
    end
    return self:measureText(self.text)
end

function Label:drawSelf(r, x, y)
    if Style.resolve(self, "bg") then Style.drawBackground(self, r, x, y) end
    local font, fg = Style.font(self, r), Style.resolve(self, "fg")
    if self.wrap then
        r:printBox(self.text, x, y, self.w, self.align, fg, font)
    else
        r:printIn(self.text, x, y, self.w, self.h, self.align, fg, font)
    end
end

return Label
