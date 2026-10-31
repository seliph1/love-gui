-- ComboBox: campo de texto editável com botão de seta que abre um Menu de sugestões (um TextInput).
-- Diferente do Dropdown, o valor é o texto: dá para digitar algo fora da lista.
-- Props: as do TextInput mais options (strings ou `{ text = "...", value = ..., enabled = false }`)
--        e maxHeight (altura do menu; rola se passar).
-- Eventos: "change" (`ev.text`, como no TextInput; também ao escolher uma opção), "submit" (Enter) e
-- "select" (`ev.index`, `ev.item`, `ev.value`) só quando uma opção é escolhida na lista.
-- Teclado (focado): Baixo/Alt+Baixo abrem a lista; dentro dela valem as teclas do Menu (Enter escolhe,
-- Esc fecha e devolve o foco ao campo). Enquanto a lista está aberta o Menu captura o teclado, então
-- não se digita nela: fechar para continuar editando.
-- API: setOptions, getSelected() (índice da opção igual ao texto, ou nil), getValue(), open(), close(),
-- isOpen(); getText/setText/selectAll vêm do TextInput.
-- Estilo (`combobox`, herda de `input`): arrowWidth (largura do botão, 20), button/buttonActive/arrow/
-- borderColor (sem skin), `arrowPaint` (do tema) ou `arrowSkin` (imagem) para o botão, ou só o símbolo
-- `arrowText`/`arrowTextOpen` (como no Dropdown).
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")
local Menu = require(prefix .. ".menu")
local Scrollbar = require(prefix .. ".scrollbar")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.ComboBox.new`.
---@class GUI.ComboBoxProps : GUI.TextInputProps
---@field options? (string|{ text?: string, value?: any, enabled?: boolean, icon?: string })[]
---@field maxHeight? number

---Campo editável com lista de opções. Eventos `"change"` (`ev.text`) e `"select"` (`ev.index`, `ev.item`, `ev.value`).
---@class GUI.ComboBox : GUI.TextInput
---@field new fun(props?: GUI.ComboBoxProps): GUI.ComboBox
---@field options (string|table)[]
---@field maxHeight number|nil
local ComboBox = TextInput:extend()
ComboBox.styleName = "combobox"

local function optionText(opt)
    if type(opt) == "table" then return tostring(opt.text or opt.value or "") end
    return tostring(opt)
end

local function optionEnabled(opt)
    return not (type(opt) == "table" and opt.enabled == false)
end

function ComboBox:create(props)
    local p = {}
    for k, v in pairs(props or {}) do p[k] = v end
    p.scrollbars, p.password = false, nil
    local el = TextInput.create(self, p)
    el.options = el.options or {}
    return el
end

---------------------------------------------------------------------------
-- Opções
---------------------------------------------------------------------------

---@param options (string|table)[]|nil
function ComboBox:setOptions(options)
    self:close()
    self.options = options or {}
end

---Índice da primeira opção cujo texto é igual ao do campo, ou nil.
---@return integer|nil
function ComboBox:getSelected()
    local text = self.field:getText()
    for i, opt in ipairs(self.options) do
        if optionText(opt) == text then return i end
    end
    return nil
end

---Valor da opção igual ao texto (`value`, ou o texto); sem correspondência, o próprio texto digitado.
---@return any
function ComboBox:getValue()
    local opt = self.options[self:getSelected() or 0]
    if type(opt) == "table" and opt.value ~= nil then return opt.value end
    return self.field:getText()
end

---------------------------------------------------------------------------
-- Lista
---------------------------------------------------------------------------

---@return boolean
function ComboBox:isOpen()
    return self.menu ~= nil and self.menu.isOpen
end

function ComboBox:open()
    local ctx = self:getContext()
    if not ctx or self:isOpen() or not self:isEnabled() or self.readOnly or #self.options == 0 then return end
    local current = self:getSelected()
    local items = {}
    for i, opt in ipairs(self.options) do
        items[i] = {
            text = optionText(opt),
            icon = type(opt) == "table" and opt.icon or nil,
            enabled = optionEnabled(opt),
            checked = i == current,
            action = function() self:_pick(i) end,
        }
    end
    local gx, gy = self:getGlobalPosition()
    local menu = Menu.new({ items = items, minWidth = self.w, maxHeight = self.maxHeight })
    self.menu = menu
    menu:popup(ctx, gx, gy + self.h)
    if current then
        menu.highlight = current
        menu:_ensureVisible(current)
    end
    menu:on("close", function() if self.menu == menu then self.menu = nil end end)
end

function ComboBox:close()
    if self.menu then self.menu:close() end
end

-- Escolhe a opção `i`: troca o texto ("change" se mudou) e avisa com "select".
function ComboBox:_pick(i)
    local opt = self.options[i]
    if not opt then return end
    self:setText(optionText(opt))
    local value = optionText(opt)
    if type(opt) == "table" and opt.value ~= nil then value = opt.value end
    self:emit("select", { index = i, item = opt, value = value })
end

function ComboBox:onDestroy()
    TextInput.onDestroy(self)
    self:close()
end

---@param enabled boolean
function ComboBox:setEnabled(enabled)
    TextInput.setEnabled(self, enabled)
    if not self.enabled then self:close() end
end

---------------------------------------------------------------------------
-- Geometria e eventos
---------------------------------------------------------------------------

function ComboBox:_arrowWidth() return self:getStyle("arrowWidth", 20) end

function ComboBox:_rightInset() return self:_arrowWidth() end

function ComboBox:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 and ev.target == self
        and ev.lx >= self.w - self:_arrowWidth() then
        self:focus() -- antes de abrir: a lista aberta é quem fica com o foco
        self:open()
        ev:preventDefault()
        return
    elseif t == "keydown" and ev.target == self and ev.key == "down"
        and not RowView.isDown("lshift", "rshift", "lctrl", "rctrl") then
        self:open()
        ev:preventDefault()
        return
    end
    TextInput.handleEvent(self, ev)
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------

function ComboBox:drawSelf(r, x, y)
    TextInput.drawSelf(self, r, x, y)
    local aw = self:_arrowWidth()
    local bx = x + self.w - aw
    -- `arrowPaint` (do tema) ou `arrowSkin` (imagem): o botão com a seta, à direita
    if Style.paint(self, r, "arrowPaint", bx, y, aw, self.h) then return end
    if Style.drawIcon(self, r, "arrowSkin", bx - 2, y, aw, self.h) then return end

    local open = self:isOpen()
    local glyph = open and self:getStyle("arrowTextOpen") or self:getStyle("arrowText")
    if glyph then -- tema sem botão: só o símbolo (ex.: cs2d)
        r:printIn(glyph, bx, y, aw, self.h, "center", self:getStyle("fg"), Style.font(self, r))
        return
    end

    local bw = self:getStyle("borderWidth", 0)
    local by, bh = y + bw, self.h - 2 * bw
    r:rect(bx - bw, by, aw, bh, self:getStyle(open and "buttonActive" or "button"))
    if bw > 0 then r:border(bx - bw, by, aw, bh, self:getStyle("borderColor"), 1) end
    local arrow = self:getStyle("arrow") or self:getStyle("fg")
    Scrollbar.drawArrow(r, bx - bw, by, aw, bh, true, 1, arrow)
end

return ComboBox
