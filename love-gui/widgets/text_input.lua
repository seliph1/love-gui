-- TextInput: campo de texto de uma linha sobre third-party/input.lua (InputField).
-- O InputField cuida de cursor, seleção, histórico (Ctrl+Z/Y), clipboard (Ctrl+C/X/V),
-- navegação por palavra/linha e UTF-8; este widget só o liga a eventos, estilo e clipping.
--
-- Props: text, placeholder, readOnly, password, maxLength (em caracteres), filter(texto)->texto.
-- Eventos (não sobem): "change" (`ev.text`, só quando o texto muda) e "submit" (Enter, uma linha).
-- API: getText, setText(text, silent), selectAll, getSelectedText, insert(text).
-- Estilo (`input`): bg, fg, borderColor, borderWidth, padding, fontSize, selection (cor de
-- seleção; recebe alfa 0.4), placeholder (cor do placeholder; padrão textDisabled).
-- O LÖVE só repete teclas com love.keyboard.setKeyRepeat(true) (ver README).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local InputField = require(base .. ".third-party.input")

local TextInput = Widget:extend()
TextInput.styleName = "input"
TextInput.multiline = false
TextInput.rows = 1 -- linhas visíveis usadas como altura preferida

local BLINK_PERIOD = 1.0
local selColor = { 0, 0, 0, 0.4 } -- reaproveitado a cada desenho

function TextInput:create(props)
    local el = Widget.create(self, props)
    local text = el.text
    el.text = nil -- o texto vive no InputField (getText/setText)
    local kind = "normal"
    if self.multiline then
        kind = el.wrap == false and "multinowrap" or "multiwrap"
    elseif el.password then
        kind = "password"
    end
    el.field = InputField(text or "", kind)
    el.field:setEditable(not el.readOnly)
    if el.maxLength then el.field:setCharacterLimit(el.maxLength) end
    if el.filter then el.field:setFilter(el.filter) end
    el.focusable = true
    if el.focusRing == nil then el.focusRing = false end -- o cursor já indica o foco
    el._lastText = el.field:getText()
    return el
end

function TextInput:isMultiline()
    return self.field:isMultiline()
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

function TextInput:getText() return self.field:getText() end

function TextInput:setText(text, silent)
    self.field:setText(text)
    self.field:setSelection(self.field:getTextLength(), self.field:getTextLength())
    self:_notify(silent)
end

function TextInput:insert(text)
    if not self:isEnabled() or self.readOnly then return end
    self.field:insert(text)
    self:_notify()
end

function TextInput:selectAll() self.field:selectAll() end
function TextInput:getSelectedText() return self.field:getSelectedText() end

function TextInput:setReadOnly(on)
    self.readOnly = on and true or false
    self.field:setEditable(not self.readOnly)
end

function TextInput:setPlaceholder(text) self.placeholder = text end

-- Dispara "change" se o texto mudou desde a última notificação.
function TextInput:_notify(silent)
    local text = self.field:getText()
    if text == self._lastText then return end
    self._lastText = text
    if not silent then self:emit("change", { text = text }) end
end

---------------------------------------------------------------------------
-- Geometria
---------------------------------------------------------------------------

function TextInput:_padding()
    return self:getStyle("padding", 6)
end

-- Sincroniza fonte e área de edição do InputField com o estilo e o tamanho atuais.
-- Retorna a fonte, o deslocamento do conteúdo (ox, oy) e sua largura/altura.
function TextInput:_sync()
    local font = self:getFont()
    if not font then return nil end
    local pad = self:_padding()
    local field = self.field
    field:setFont(font)
    local cw, ch = math.max(self.w - 2 * pad, 0), math.max(self.h - 2 * pad, 0)
    local oy = pad
    if not self:isMultiline() then
        oy = (self.h - font:getHeight()) / 2
        ch = font:getHeight()
    end
    field:setDimensions(cw, ch)
    return font, pad, oy, cw, ch
end

function TextInput:measureSelf()
    local pad = self:_padding()
    local _, h = self:measureText("Mg")
    return 0, h * self.rows + 2 * pad
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------

function TextInput:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then
        self.field:releaseMouse()
        self:releaseMouse()
    end
end

function TextInput:updateSelf(dt)
    self.field:update(dt)
end

function TextInput:handleEvent(ev)
    local t, field = ev.type, self.field
    if t == "mousedown" and ev.button == 1 then
        local _, ox, oy = self:_sync()
        self:captureMouse()
        if ox then field:mousepressed(ev.lx - ox, ev.ly - oy, 1, ev.presses) end
    elseif t == "mousemove" and field:isBusy() then
        local _, ox, oy = self:_sync()
        if ox then field:mousemoved(ev.lx - ox, ev.ly - oy) end
    elseif t == "mouseup" and ev.button == 1 then
        local _, ox, oy = self:_sync()
        if ox then field:mousereleased(ev.lx - ox, ev.ly - oy, 1) end
        self:releaseMouse()
    elseif t == "wheel" then
        if field:wheelmoved(ev.dx, ev.dy) then ev:preventDefault() end
    elseif t == "keydown" and ev.target == self then
        self:_sync()
        local handled = field:keypressed(ev.key, ev.isrepeat)
        if not self:isMultiline() and not ev.isrepeat and (ev.key == "return" or ev.key == "kpenter") then
            self:emit("submit", { text = field:getText() })
            handled = true
        end
        if handled then ev:preventDefault() end
        self:_notify()
    elseif t == "textinput" and ev.target == self then
        self:_sync()
        field:textinput(ev.text)
        ev:preventDefault()
        self:_notify()
    elseif t == "focus" then
        self:_setSystemTextInput(true)
    elseif t == "blur" then
        field:releaseMouse()
        self:_setSystemTextInput(false)
    end
end

-- O LÖVE só entrega love.textinput quando o texto está habilitado (em dispositivos móveis,
-- isso também abre o teclado virtual): liga ao receber foco e desliga ao perdê-lo. O retângulo
-- do campo informa ao SO onde posicionar a janela de candidatos do IME.
function TextInput:_setSystemTextInput(on)
    local kb = love and love.keyboard
    if not (kb and kb.setTextInput) then return end
    if on then
        local gx, gy = self:getGlobalPosition()
        kb.setTextInput(true, gx, gy, self.w, self.h)
    else
        kb.setTextInput(false)
    end
end

function TextInput:onDestroy()
    if self:getContext() and self:getContext().focus.focused == self then
        self:_setSystemTextInput(false)
    end
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------

function TextInput:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local font, ox, oy, cw, ch = self:_sync()
    if not font or cw <= 0 or ch <= 0 then return end
    local field = self.field
    local focused = self:getContext().focus.focused == self
    local fg = self:getStyle("fg")

    local cx, cy = x + ox, y + oy
    local visible = r:pushClip(cx, cy, cw, ch)
    if visible then
        if focused and self:isEnabled() then
            local sel = self:getStyle("selection") or self:getStyle("fg")
            selColor[1], selColor[2], selColor[3] = sel[1], sel[2], sel[3]
            for _, sx, sy, sw, sh in field:eachSelection() do
                r:rect(cx + sx, cy + sy, sw, sh, selColor)
            end
        end

        if field:getTextLength() == 0 then
            local ph = self.placeholder
            if ph and ph ~= "" then
                r:print(ph, cx, cy, self:getStyle("placeholder") or self:getStyle("fg"), font)
            end
        else
            for _, line, lx, ly in field:eachVisibleLine() do
                r:print(line, cx + lx, cy + ly, fg, font)
            end
        end

        if focused and self:isEnabled() and not self.readOnly
            and field:getBlinkPhase() % BLINK_PERIOD < BLINK_PERIOD / 2 then
            local kx, ky, kh = field:getCursorLayout()
            r:rect(cx + kx, cy + ky, 1, kh, fg)
        end
    end
    r:popClip()
end

return TextInput
