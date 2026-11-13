-- Label: static text. Transparent to the mouse (clicks pass to the element below).
-- Props: text, align ("left"|"center"|"right"), wrap (wraps at the label's width),
-- markup (true: interprets [color=#f80]..[/color] in the text; see render/markup.lua).
-- icon (name in render/icons.lua) comes before the text; ignored with wrap or markup.
-- Automatic size: layoutProps = { width = "auto", height = "auto" }.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Text = require(base .. ".render.text")
local Markup = require(base .. ".render.markup")
local Icons = require(base .. ".render.icons")

---Properties of `GUI.Label.new`.
---@class GUI.LabelProps : GUI.ElementProps
---@field text? string
---@field align? GUI.Align           # default "left"
---@field wrap? boolean              # line wrapping at the label's width
---@field markup? boolean            # interpreta `[color=#f80]..[/color]`
---@field icon? string               # icon before the text (ignored with `wrap`/`markup`)
---@field iconSize? number

---Static text. Transparent to the mouse.
---Short form: `Label("text")` or `Label("text", { wrap = true })`.
---@class GUI.Label : GUI.Widget
---@overload fun(props?: GUI.LabelProps): GUI.Label
---@overload fun(text: string, props?: GUI.LabelProps): GUI.Label
---@field new fun(props?: GUI.LabelProps): GUI.Label
---@field text string
---@field align GUI.Align|nil
---@field wrap boolean|nil
---@field markup boolean|nil
---@field icon string|nil
---@field iconSize number|nil
---@field _dynamicText? boolean
local Label = Widget:extend()
Label.styleName = "label"
Label.positional = { "text" }

function Label:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    if props == nil or props.hittable == nil then el.hittable = false end
    return el
end

---@param text any  # converted with `tostring`
---@param relayout? boolean  # false prevents layout invalidation; true forces it; nil auto-detects
function Label:setText(text, relayout)
    text = tostring(text)
    if self.text == text then return end
    local oldText = self.text
    self.text = text
    self._dynamicText = true

    if relayout == false then return end
    if relayout == true then
        self:invalidateLayout()
        return
    end

    -- Auto: if dimensions are fixed or controlled by parent flex, layout is unaffected
    local lp = self.layoutProps
    if lp then
        local fixedW = lp.width and lp.width ~= "auto"
        local fixedH = lp.height and lp.height ~= "auto"
        if fixedW and fixedH and not self.wrap then
            return
        end
        if not self.wrap and not self._autoW and (lp.grow or fixedW) then
            return
        end
    end

    -- Check if measured size changed
    local font = self:getFont()
    if font then
        self.text = oldText
        local ow, oh = self:measureSelf()
        self.text = text
        local nw, nh = self:measureSelf()
        if ow == nw and oh == nh then
            return
        end
    end

    self:invalidateLayout()
end

---@param icon string|nil
function Label:setIcon(icon)
    self:_set("icon", icon)
end

-- Icon side in use (0 without an icon, or with wrap/markup).
function Label:_iconSize()
    if self.wrap or self.markup then return 0 end
    local n = Icons.size(self.icon)
    return n > 0 and (self.iconSize or n) or 0
end

---@param on boolean
function Label:setMarkup(on)
    self:_set("markup", on and true or false)
end

-- With `markup`, returns the plain text (without tags) and caches the spans per text.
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
        -- Colors come from the table; the current color stays white so only the opacity is applied.
        local h = self.wrap and 0 or (self.h - font:getHeight()) / 2
        return r:printBox(self._colored, x, y + h, self.w, self.align, WHITE, font)
    end
    local owner = self._dynamicText and self or nil
    if self.wrap then
        r:printBox(self.text, x, y, self.w, self.align, fg, font, owner)
    else
        r:iconText(self:_iconSize() > 0 and self.icon or nil, self.text, x, y, self.w, self.h, self.align,
            fg, font, self.iconSize, self:getStyle("iconGap", 4), nil, owner)
    end
end

return Label
