-- CodeEditor: code editor with syntax highlighting, on top of the multiline TextInput
-- (cursor, selection, history, clipboard and UTF-8 come from the InputField; see text_input.lua).
--
-- Props: those of TextInput (text, readOnly, maxLength, filter, scrollbars, rows...) plus
--   language          language name or alias ("lua", "js", "json", "xml", "html", "bbcode");
--                     nil = plain text. See syntax/init.lua.
--   lexer             custom lexer (takes precedence over `language`; contract in syntax/init.lua)
--   showLineNumbers   gutter with line numbers (default true)
--   tabSize           columns per indent (default 4); Tab inserts spaces, never "\t"
--   autoIndent        Enter repeats the line's indent (and goes one level in after `{`, `then`...) (default true)
--   highlightCurrentLine  highlights the cursor line (default true)
-- No automatic line wrapping (`wrap` is always false): one logical line = one visual line.
-- API: setLanguage(name), getLanguage(), toggleComment(), besides TextInput's.
-- Keys: Tab / Shift+Tab (indent/unindent the line(s)), Enter (automatic indent),
-- Ctrl+/ (comment/uncomment the line(s) if the language defines `comment`).
-- Style (`code`, inherits from `textarea`): fontPath/fontSize (monospaced), plus
--   syntaxKeyword, syntaxString, syntaxComment, syntaxNumber, syntaxConstant, syntaxBuiltin,
--   syntaxFunction, syntaxType, syntaxOperator, syntaxProperty, syntaxTag, syntaxAttr,
--   syntaxPunct, syntaxEscape, syntaxMeta  (colors; without them the built-in dark or light palette
--   applies, chosen by the luminance of `bg`), currentLine, gutterBg, gutterFg,
--   gutterActiveFg, gutterBorder.
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Syntax = require(base .. ".syntax")
local Keyboard = require(base .. ".accessibility.keyboard")
local utf8 = require("utf8")

---Properties of `GUI.CodeEditor.new`.
---@class GUI.CodeEditorProps : GUI.TextInputProps
---@field language? string
---@field lexer? GUI.Lexer
---@field showLineNumbers? boolean
---@field tabSize? integer
---@field autoIndent? boolean
---@field highlightCurrentLine? boolean

---Code editor with syntax highlighting. `"change"` events (`ev.text`).
---@class GUI.CodeEditor : GUI.TextInput
---@field new fun(props?: GUI.CodeEditorProps): GUI.CodeEditor
---@field language string|nil
---@field lexer GUI.Lexer|nil
---@field showLineNumbers boolean
---@field tabSize integer
---@field autoIndent boolean
---@field highlightCurrentLine boolean
local CodeEditor = TextInput:extend()
CodeEditor.styleName = "code"
CodeEditor.defaultW, CodeEditor.defaultH = 400, 240
CodeEditor.multiline = true
CodeEditor.rows = 12
CodeEditor.tabSize = 4
CodeEditor.showLineNumbers = true
CodeEditor.autoIndent = true
CodeEditor.highlightCurrentLine = true

local MAX_HIGHLIGHT = 1000 -- bytes; longer lines (e.g. minified JS) get no highlighting
local GUTTER_PAD = 8 -- px at both ends of the numbers
local MIN_DIGITS = 2
local EMPTY = {}

local PALETTES = {
    dark = {
        keyword = { 0.78, 0.47, 0.87 }, string = { 0.6, 0.77, 0.47 }, comment = { 0.42, 0.46, 0.52 },
        number = { 0.82, 0.6, 0.4 }, constant = { 0.82, 0.6, 0.4 }, builtin = { 0.9, 0.75, 0.45 },
        ["function"] = { 0.38, 0.69, 0.94 }, type = { 0.9, 0.75, 0.45 }, operator = { 0.55, 0.78, 0.8 },
        property = { 0.88, 0.42, 0.46 }, tag = { 0.88, 0.42, 0.46 }, attr = { 0.82, 0.6, 0.4 },
        punct = { 0.6, 0.62, 0.68 }, escape = { 0.34, 0.71, 0.76 }, meta = { 0.55, 0.5, 0.7 },
    },
    light = {
        keyword = { 0.63, 0.13, 0.58 }, string = { 0.16, 0.5, 0.2 }, comment = { 0.45, 0.5, 0.55 },
        number = { 0.72, 0.36, 0.0 }, constant = { 0.72, 0.36, 0.0 }, builtin = { 0.0, 0.4, 0.6 },
        ["function"] = { 0.1, 0.3, 0.75 }, type = { 0.0, 0.45, 0.5 }, operator = { 0.3, 0.35, 0.4 },
        property = { 0.7, 0.15, 0.2 }, tag = { 0.7, 0.15, 0.2 }, attr = { 0.72, 0.36, 0.0 },
        punct = { 0.4, 0.42, 0.48 }, escape = { 0.0, 0.5, 0.55 }, meta = { 0.45, 0.35, 0.65 },
    },
}

local STYLE_KEYS = {}
for _, kind in ipairs(Syntax.KINDS) do
    STYLE_KEYS[kind] = "syntax" .. kind:sub(1, 1):upper() .. kind:sub(2)
end

local function isDown(...) return Keyboard.isDown(...) end

function CodeEditor:create(props)
    local copy = {}
    for k, v in pairs(props or {}) do copy[k] = v end
    copy.wrap = false
    local el = TextInput.create(self, copy)
    el.lexer = el.lexer or Syntax.get(el.language)
    el._hl = { src = {}, inn = {}, out = {}, toks = {}, valid = 0 }
    el._pal = {}
    return el
end

---------------------------------------------------------------------------
-- Linguagem
---------------------------------------------------------------------------

---@param name string|nil  # name or alias; nil/"text" = plain text
function CodeEditor:setLanguage(name)
    self.language = name
    self.lexer = Syntax.get(name)
end

---@return string|nil
function CodeEditor:getLanguage()
    return self.lexer and self.lexer.name or nil
end

-- Tokens of logical line `index` (cached per line; only lexes up to the requested line). nil = no highlighting.
function CodeEditor:_tokens(index)
    local lexer = self.lexer
    if not lexer then return nil end
    local h, lines = self._hl, self.field.wrappedText
    if h.lexer ~= lexer then
        h.lexer, h.text, h.valid = lexer, nil, 0
        h.src, h.inn, h.out, h.toks = {}, {}, {}, {}
    end
    local text = self.field:getText()
    if h.text ~= text then
        -- only the lines from the first changed one need to be checked again
        h.text = text
        local k = 0
        while k < h.valid and h.src[k + 1] == lines[k + 1] do k = k + 1 end
        h.valid = k
    end
    while h.valid < index do
        local k = h.valid + 1
        local line = lines[k]
        if not line then return nil end
        local stateIn = k > 1 and h.out[k - 1] or nil
        if h.toks[k] and h.src[k] == line and h.inn[k] == stateIn then
            -- same line and entry state: the previous result still holds
        elseif #line > MAX_HIGHLIGHT then
            h.toks[k], h.out[k] = EMPTY, stateIn
        else
            h.toks[k], h.out[k] = lexer.tokenize(line, stateIn)
        end
        h.src[k], h.inn[k] = line, stateIn
        h.valid = k
    end
    return h.toks[index]
end

---------------------------------------------------------------------------
-- Geometry and drawing
---------------------------------------------------------------------------

-- The line-number gutter takes the space to the left of the editing area.
function CodeEditor:_leftInset()
    if not self.showLineNumbers then return 0 end
    local font = self:getFont()
    if not font then return 0 end
    local digits = math.max(#tostring(self.field:getVisibleLineCount()), MIN_DIGITS)
    if self._gutterDigits ~= digits or self._gutterFont ~= font then
        self._gutterDigits, self._gutterFont = digits, font
        self._gutterW = font:getWidth(("9"):rep(digits)) + 2 * GUTTER_PAD
    end
    return self._gutterW
end

local lineColor = { 0, 0, 0, 0 } -- reused on every draw
local gutterDim = { 0, 0, 0, 0 }
local gutterActive = { 0, 0, 0, 0 }

local function withAlpha(color, alpha)
    lineColor[1], lineColor[2], lineColor[3], lineColor[4] = color[1], color[2], color[3], alpha
    return lineColor
end

-- Updates the palette with the current style (explicit colors beat the built-in palette).
function CodeEditor:_refreshPalette()
    local bg = self:getStyle("bg")
    local dark = true
    if type(bg) == "table" then
        dark = (0.299 * bg[1] + 0.587 * bg[2] + 0.114 * bg[3]) < 0.5
    end
    local default = dark and PALETTES.dark or PALETTES.light
    local pal = self._pal
    for _, kind in ipairs(Syntax.KINDS) do
        pal[kind] = self:getStyle(STYLE_KEYS[kind]) or default[kind]
    end
end

function CodeEditor:_drawUnder(r, font, cx, cy, cw, ch)
    self:_refreshPalette()
    local field = self.field
    if self.highlightCurrentLine and self:getContext().focus.focused == self and self:isEnabled() then
        local from, to = field:getSelection()
        if from == to then
            local _, ky, kh = field:getCursorLayout()
            local color = self:getStyle("currentLine")
            if not color then color = withAlpha(self:getStyle("fg"), 0.07) end
            r:rect(cx, cy + ky, cw, kh, color)
        end
    end
end

function CodeEditor:_drawLine(r, font, index, line, lx, ly, cx, cy, cw, fg)
    local toks = #line <= MAX_HIGHLIGHT and self:_tokens(index)
    if not toks then
        return TextInput._drawLine(self, r, font, index, line, lx, ly, cx, cy, cw, fg)
    end
    local pal = self._pal
    local y, x, pos = cy + ly, cx + lx, 1
    local left, right = cx, cx + cw
    for k = 1, #toks, 3 do
        local s, e, kind = toks[k], toks[k + 1], toks[k + 2]
        if s > pos then -- span without a token: default color (spaces only advance x)
            local gap = line:sub(pos, s - 1)
            local w = font:getWidth(gap)
            if x + w > left and gap:find("%S") then r:print(gap, x, y, fg, font) end
            x = x + w
        end
        local text = line:sub(s, e)
        local w = font:getWidth(text)
        if x + w > left then r:print(text, x, y, pal[kind] or fg, font) end
        x, pos = x + w, e + 1
        if x >= right then return end
    end
    if pos <= #line then r:print(line:sub(pos), x, y, fg, font) end
end

function CodeEditor:_drawOver(r, font, x, y, cy, ch)
    if not self.showLineNumbers then return end
    local field = self.field
    local bw = Style.inset(self)
    local gx, gw = x + bw, self:_padding() + self:_leftInset() - bw
    local fg = self:getStyle("fg")
    local bgColor = self:getStyle("gutterBg") or withAlpha(fg, 0.05)
    r:rect(gx, y + bw, gw, self.h - 2 * bw, bgColor)
    r:rect(gx + gw - 1, y + bw, 1, self.h - 2 * bw, self:getStyle("gutterBorder") or withAlpha(fg, 0.12))

    local dim = self:getStyle("gutterFg")
    if not dim then
        gutterDim[1], gutterDim[2], gutterDim[3], gutterDim[4] = fg[1], fg[2], fg[3], 0.45
        dim = gutterDim
    end
    local active = self:getStyle("gutterActiveFg")
    if not active then
        gutterActive[1], gutterActive[2], gutterActive[3], gutterActive[4] = fg[1], fg[2], fg[3], 0.95
        active = gutterActive
    end
    local _, ky = field:getCursorLayout()
    local visible = r:pushClip(gx, cy, gw, ch)
    if visible then
        for i, _, _, ly in field:eachVisibleLine() do
            local label = tostring(i)
            r:print(label, gx + gw - GUTTER_PAD - font:getWidth(label), cy + ly,
                math.abs(ly - ky) < 1 and active or dim, font)
        end
    end
    r:popClip()
end

---------------------------------------------------------------------------
-- Editing
---------------------------------------------------------------------------

-- Rewrites the whole lines touched by the selection (or the cursor line) with
-- `fn(lines) -> lines`. Without a selection the cursor follows the shift; with a selection, the block
-- the resulting one stays selected.
function CodeEditor:_mapLines(fn)
    local field = self.field
    local text = field:getText()
    local a, b = field:getSelection()
    local byteA, byteB = utf8.offset(text, a + 1), utf8.offset(text, b + 1)
    local first = byteA
    while first > 1 and text:byte(first - 1) ~= 10 do first = first - 1 end
    -- a selection ending at the start of a line does not include that line
    local scanFrom = (b > a and byteB > 1 and text:byte(byteB - 1) == 10) and byteB - 1 or byteB
    local stop = text:find("\n", scanFrom, true) or (#text + 1)

    local lines = {}
    for line in (text:sub(first, stop - 1) .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    local block = text:sub(first, stop - 1)
    local out = table.concat(fn(lines), "\n")
    if out == block then return false end

    local startChar = utf8.len(text, 1, first - 1) or 0
    field:setSelection(startChar, startChar + utf8.len(block), "left")
    field:insert(out)
    local outLen = utf8.len(out)
    if a == b then
        local caret = math.max(startChar, math.min(a + outLen - utf8.len(block), startChar + outLen))
        field:setSelection(caret, caret)
    else
        field:setSelection(startChar, startChar + outLen)
    end
    self:_notify()
    return true
end

function CodeEditor:_unit()
    return (" "):rep(math.max(self.tabSize or 4, 1))
end

-- Tab: inserts spaces up to the next multiple of `tabSize` (or unindents the selected lines);
-- Shift+Tab: unindents.
function CodeEditor:_tab(shift)
    local field = self.field
    local unit = self:_unit()
    local size = #unit
    local a, b = field:getSelection()
    local text = field:getText()
    local multi = a ~= b and text:sub(utf8.offset(text, a + 1), utf8.offset(text, b + 1) - 1):find("\n", 1, true)
    if shift or multi then
        self:_mapLines(function(lines)
            for i, line in ipairs(lines) do
                if shift then
                    local spaces = #line:match("^ *")
                    if spaces > 0 then
                        lines[i] = line:sub(math.min(spaces, size) + 1)
                    elseif line:sub(1, 1) == "\t" then
                        lines[i] = line:sub(2)
                    end
                elseif line ~= "" then
                    lines[i] = unit .. line
                end
            end
            return lines
        end)
        return
    end
    local byteA = utf8.offset(text, a + 1)
    local ls = byteA
    while ls > 1 and text:byte(ls - 1) ~= 10 do ls = ls - 1 end
    local col = utf8.len(text, ls, byteA - 1) or 0
    field:insert((" "):rep(size - col % size))
    self:_notify()
end

-- Enter: breaks the line repeating the indent (and going one level in if the language asks for it).
function CodeEditor:_newline()
    local field = self.field
    local text = field:getText()
    local a = field:getSelection()
    local byteA = utf8.offset(text, a + 1)
    local ls = byteA
    while ls > 1 and text:byte(ls - 1) ~= 10 do ls = ls - 1 end
    local before = text:sub(ls, byteA - 1)
    local indent = before:match("^[ \t]*")
    local extra = ""
    local lexer = self.lexer
    if lexer and lexer.indentAfter and lexer.indentAfter(before:match("^%s*(.-)%s*$")) then
        extra = self:_unit()
    end
    field:insert("\n" .. indent .. extra)
    self:_notify()
end

-- Ctrl+/: comments the lines (or removes the comment if all the non-empty ones already have it).
function CodeEditor:toggleComment()
    local marker = self.lexer and self.lexer.comment
    if not marker or self.readOnly or not self:isEnabled() then return false end
    return self:_mapLines(function(lines)
        local allCommented, minIndent = true, math.huge
        for _, line in ipairs(lines) do
            if line:find("%S") then
                local indent = #line:match("^%s*")
                minIndent = math.min(minIndent, indent)
                if line:sub(indent + 1, indent + #marker) ~= marker then allCommented = false end
            end
        end
        for i, line in ipairs(lines) do
            if line:find("%S") then
                if allCommented then
                    local indent = #line:match("^%s*")
                    local from = indent + #marker + 1
                    if line:sub(from, from) == " " then from = from + 1 end
                    lines[i] = line:sub(1, indent) .. line:sub(from)
                else
                    lines[i] = line:sub(1, minIndent) .. marker .. " " .. line:sub(minIndent + 1)
                end
            end
        end
        return lines
    end)
end

function CodeEditor:handleEvent(ev)
    if ev.type == "keydown" and ev.target == self and self:isEnabled() and not self.readOnly then
        local k = ev.key
        local ctrl = isDown("lctrl", "rctrl", "lgui", "rgui")
        local alt = isDown("lalt", "ralt")
        if k == "tab" and not ctrl and not alt then
            self:_tab(isDown("lshift", "rshift"))
            ev:preventDefault()
            return
        elseif (k == "return" or k == "kpenter") and self.autoIndent and not ctrl and not alt then
            self:_newline()
            ev:preventDefault()
            return
        elseif k == "/" and ctrl and not alt then
            if self:toggleComment() then ev:preventDefault() return end
        end
    end
    TextInput.handleEvent(self, ev)
end

---@return GUI.MenuItem[]
function CodeEditor:getContextMenu()
    local items = TextInput.getContextMenu(self)
    if self.lexer and self.lexer.comment then
        items[#items + 1] = { separator = true }
        items[#items + 1] = {
            text = "Toggle Comment",
            shortcut = "Ctrl+/",
            enabled = self:isEnabled() and not self.readOnly,
            action = function() self:toggleComment() end,
        }
    end
    return items
end

return CodeEditor
