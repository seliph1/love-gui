-- TextInput: campo de texto de uma linha sobre third-party/input.lua (InputField).
-- O InputField cuida de cursor, seleção, histórico (Ctrl+Z/Y), clipboard (Ctrl+C/X/V),
-- navegação por palavra/linha e UTF-8; este widget só o liga a eventos, estilo e clipping.
--
-- Props: text, placeholder, readOnly, password, maxLength (em caracteres), filter(texto)->texto.
-- Eventos (não sobem): "change" (`ev.text`, só quando o texto muda) e "submit" (Enter, uma linha).
-- API: getText, setText(text, silent), selectAll, getSelectedText, insert(text).
-- Estilo (`input`): bg, fg, borderColor, borderWidth, padding, fontSize, selection (cor de
-- seleção; recebe alfa 0.4), placeholder (cor do placeholder; padrão textDisabled).
-- Barras de rolagem: aparecem sozinhas quando o texto excede a área (horizontal em linha única e
-- sem quebra; vertical em multilinha). Prop `scrollbars = false` as desativa; `scrollbarButtons`
-- (padrão false) liga os botões de seta; estilo `scrollbarSize` (padrão 12).
-- O LÖVE só repete teclas com love.keyboard.setKeyRepeat(true) (ver README).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local InputField = require(base .. ".third-party.input")
local utf8 = require("utf8")

---Propriedades de `GUI.TextInput.new`.
---@class GUI.TextInputProps : GUI.ElementProps
---@field text? string
---@field placeholder? string
---@field readOnly? boolean
---@field password? boolean
---@field maxLength? integer            # em caracteres
---@field filter? fun(text: string): string
---@field scrollbars? boolean           # false desativa as barras
---@field scrollbarButtons? boolean
---@field wrap? boolean                 # TextArea: false = sem quebra

---Campo de texto sobre `third-party/input.lua`. Eventos `"change"` (`ev.text`) e `"submit"`.
---@class GUI.TextInput : GUI.Widget
---@field new fun(props?: GUI.TextInputProps): GUI.TextInput
---@field field table                   # InputField (third-party/input.lua)
---@field placeholder string|nil
---@field readOnly boolean|nil
---@field password boolean|nil
---@field maxLength integer|nil
---@field multiline boolean
---@field rows integer                  # linhas visíveis usadas como altura preferida
---@field hbar GUI.Scrollbar|nil
---@field vbar GUI.Scrollbar|nil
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
    if el.scrollbars ~= false then
        local function bar(vertical, set)
            local sb = Scrollbar.new({ vertical = vertical, buttons = el.scrollbarButtons and true or false })
            sb.visible = false
            sb:on("change", function(ev) set(el.field, ev.value) end)
            el:add(sb)
            return sb
        end
        el.hbar = bar(false, el.field.setScrollX)
        el.vbar = bar(true, el.field.setScrollY)
    end
    return el
end

---@return boolean
function TextInput:isMultiline()
    return self.field:isMultiline()
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

---@return string
function TextInput:getText() return self.field:getText() end

---@param text string
---@param silent? boolean  # true = sem evento "change"
function TextInput:setText(text, silent)
    self.field:setText(text)
    self.field:setSelection(self.field:getTextLength(), self.field:getTextLength())
    self:_notify(silent)
end

---Insere texto na posição do cursor (ignorado se desativado ou somente leitura).
---@param text string
function TextInput:insert(text)
    if not self:isEnabled() or self.readOnly then return end
    self.field:insert(text)
    self:_notify()
end

function TextInput:selectAll() self.field:selectAll() end
---@return string
function TextInput:getSelectedText() return self.field:getSelectedText() end

---@param on boolean
function TextInput:setReadOnly(on)
    self.readOnly = on and true or false
    self.field:setEditable(not self.readOnly)
end

---@param text string|nil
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

-- Largura (px) reservada à direita da área de edição por widgets derivados (ex.: SpinBox).
function TextInput:_rightInset() return 0 end

-- Largura (px) reservada à esquerda da área de edição por widgets derivados (ex.: CodeEditor).
function TextInput:_leftInset() return 0 end

-- Sincroniza fonte e área de edição do InputField com o estilo e o tamanho atuais.
-- Retorna a fonte, o deslocamento do conteúdo (ox, oy) e sua largura/altura.
function TextInput:_sync()
    local font = self:getFont()
    if not font then return nil end
    local pad = self:_padding()
    local field = self.field
    field:setFont(font)
    local left = self:_leftInset()
    local baseCw = math.max(self.w - 2 * pad - left - self:_rightInset(), 0)
    local baseCh = math.max(self.h - 2 * pad, 0)
    local oy = pad
    local multi = self:isMultiline()
    if not multi then
        oy = (self.h - font:getHeight()) / 2
        baseCh = font:getHeight()
    end
    local cw, ch = baseCw, baseCh
    local hbar, vbar = self.hbar, self.vbar
    if not (hbar and vbar) then
        field:setDimensions(cw, ch)
        return font, pad + left, oy, cw, ch
    end

    -- Decide quais barras são necessárias (converge em até 3 passos). A vertical toma largura
    -- do conteúdo e a horizontal toma altura (em linha única fica sobreposta). Parte do estado
    -- do quadro anterior: mudar a largura obriga a refazer a quebra de linhas do texto inteiro,
    -- então recomeçar sempre sem barras custava duas quebras por quadro. Uma barra vertical
    -- que deixa de ser necessária na largura estreita também não é na larga (menos linhas).
    local size = self:getStyle("scrollbarSize", 12)
    local bw = Style.inset(self)
    local cut = math.max(size + bw - pad, 0) + 2
    local wraps = field.type == "multiwrap"
    local showV, showH = self._showV or false, self._showH or false
    local tw, th = 0, 0
    for _ = 1, 3 do
        cw = baseCw - (showV and cut or 0)
        ch = baseCh - (showH and multi and cut or 0)
        field:setDimensions(math.max(cw, 0), math.max(ch, 0))
        tw, th = field:getTextDimensions()
        local v = multi and th > ch
        local h = not wraps and tw > cw
        if v == showV and h == showH then break end
        showV, showH = v, h
    end
    self._showV, self._showH = showV, showH
    cw, ch = math.max(cw, 0), math.max(ch, 0)

    local w, h = self.w, self.h
    vbar.visible, hbar.visible = showV, showH
    if showV then
        -- dentro da moldura: as barras não cobrem a borda do campo
        vbar:_setBounds(w - size - bw, bw, size, math.max(0, h - 2 * bw - (showH and multi and size or 0)))
        vbar.step = font:getHeight() * 3
        vbar:setRange(th, ch)
        vbar:setValue(field:getScrollY(), true)
    end
    if showH then
        hbar:_setBounds(bw, h - size - bw, math.max(0, w - 2 * bw - (showV and size or 0)), size)
        hbar.step = font:getHeight() * 2
        hbar:setRange(tw, cw)
        hbar:setValue(field:getScrollX(), true)
    end
    return font, pad + left, oy, cw, ch
end

---@return number w
---@return number h
function TextInput:measureSelf()
    local pad = self:_padding()
    local _, h = self:measureText("Mg")
    return 0, h * self.rows + 2 * pad
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------

---@param enabled boolean
function TextInput:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then
        self.field:releaseMouse()
        self:releaseMouse()
    end
end

---@param dt number
function TextInput:updateSelf(dt)
    self.field:update(dt)
end

function TextInput:handleEvent(ev)
    local t, field = ev.type, self.field
    if ev.target ~= self and (t == "mousedown" or t == "mousemove" or t == "mouseup" or t == "wheel") then
        return -- eventos das barras de rolagem (elas cuidam dos seus)
    end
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
        -- rolou: o evento é do campo (sem isso o Container pai também rolaria); no limite, sobe
        if field:wheelmoved(ev.dx, ev.dy) then ev:preventDefault(); ev:stopPropagation() end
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

local LONG_LINE = 256 -- bytes; linhas menores são impressas inteiras

-- Em linhas longas, imprimir a linha inteira gera os vértices de todos os glifos a cada quadro
-- mesmo que só uma faixa caiba no campo. Retorna o trecho que intersecta [0, cw] e o x dele.
-- A posição do trecho é medida sobre o prefixo (sem kerning entre o prefixo e o trecho, o que
-- pode deslocar o início por uma fração de pixel). `lx` é o x da linha relativo ao campo.
-- Último byte do caractere que contém o byte `i` (cortar em bytes quebraria o UTF-8).
local function charEnd(line, i)
    local nextByte = utf8.offset(line, 2, utf8.offset(line, 0, i))
    return nextByte and nextByte - 1 or #line
end

local function visibleSlice(font, line, lx, cw)
    local n = #line
    if n <= LONG_LINE then return line, lx end
    if lx >= cw then return "", lx end
    -- largura média por byte, pela amostra do começo, para estimar onde a faixa visível começa
    local sample = charEnd(line, 128)
    local avg = math.max(font:getWidth(line:sub(1, sample)) / sample, 0.5)
    local first = 1
    if lx < 0 then
        first = math.max(1, math.floor(-lx / avg) - 32)
        first = utf8.offset(line, 0, first) -- início do caractere que contém o byte
        -- recua enquanto o prefixo já passa do início da área visível
        while first > 1 and font:getWidth(line:sub(1, first - 1)) > -lx do
            first = utf8.offset(line, 0, math.max(first - 32, 1))
        end
    end
    local px = lx + (first > 1 and font:getWidth(line:sub(1, first - 1)) or 0)
    local want = cw - px
    local count = math.ceil(want / avg) + 64
    local last
    repeat
        last = charEnd(line, math.min(n, first + count))
        if last >= n or font:getWidth(line:sub(first, last)) >= want then break end
        count = count * 2
    until false
    return line:sub(first, last), px
end

-- Ganchos de desenho para widgets derivados. Coordenadas globais da área de edição (cx, cy, cw, ch).
-- `_drawUnder` roda dentro do clipping, antes da seleção; `_drawOver`, depois do clipping, com o
-- retângulo do widget; `_drawLine` imprime uma linha visível (`lx`/`ly` relativos à área de edição).
function TextInput:_drawUnder(r, font, cx, cy, cw, ch) end
function TextInput:_drawOver(r, font, x, y, cy, ch) end

function TextInput:_drawLine(r, font, index, line, lx, ly, cx, cy, cw, fg)
    local part, px = visibleSlice(font, line, lx, cw)
    if part ~= "" then r:print(part, cx + px, cy + ly, fg, font) end
end

function TextInput:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local font, ox, oy, cw, ch = self:_sync()
    if not (font and ox and oy and cw and ch) or cw <= 0 or ch <= 0 then return end
    local field = self.field
    local focused = self:getContext().focus.focused == self
    local fg = self:getStyle("fg")

    local cx, cy = x + ox, y + oy
    local visible = r:pushClip(cx, cy, cw, ch)
    if visible then
        self:_drawUnder(r, font, cx, cy, cw, ch)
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
            for i, line, lx, ly in field:eachVisibleLine() do
                self:_drawLine(r, font, i, line, lx, ly, cx, cy, cw, fg)
            end
        end

        if focused and self:isEnabled() and not self.readOnly
            and field:getBlinkPhase() % BLINK_PERIOD < BLINK_PERIOD / 2 then
            local kx, ky, kh = field:getCursorLayout()
            r:rect(cx + kx, cy + ky, 1, kh, fg)
        end
    end
    r:popClip()
    self:_drawOver(r, font, x, y, cy, ch)
end

return TextInput
